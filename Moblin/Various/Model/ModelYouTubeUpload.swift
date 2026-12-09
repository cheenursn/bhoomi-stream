import AVFoundation
import Foundation

private let uploadSessionIdentifier = "\(Bundle.main.bundleIdentifier ?? "moblin").youtube-upload"

enum YouTubeUploadState: Equatable {
    case preparing
    case uploading(progress: Double)
    case finishing
    case done(videoId: String, privacy: String)
    case failed(String)

    func isActive() -> Bool {
        switch self {
        case .preparing, .uploading, .finishing:
            true
        case .done, .failed:
            false
        }
    }
}

struct YouTubeUploadRequest {
    let file: URL
    let title: String
    let description: String
    let visibility: YouTubeApiLiveBroadcaseVisibility
    let recordingStart: Date
    let addThumbnail: Bool
}

@MainActor
final class YouTubeUpload: ObservableObject, Identifiable {
    let id = UUID()
    let request: YouTubeUploadRequest
    @Published var state: YouTubeUploadState = .preparing
    var task: URLSessionUploadTask?
    var responseData = Data()

    init(request: YouTubeUploadRequest) {
        self.request = request
    }
}

private final class YouTubeUploadDelegate: NSObject, URLSessionDataDelegate {
    let uploads: YouTubeUploads

    init(uploads: YouTubeUploads) {
        self.uploads = uploads
    }

    func urlSession(_: URLSession,
                    task: URLSessionTask,
                    didSendBodyData _: Int64,
                    totalBytesSent: Int64,
                    totalBytesExpectedToSend: Int64)
    {
        let taskId = task.taskIdentifier
        let progress = totalBytesExpectedToSend > 0 ? Double(totalBytesSent) / Double(totalBytesExpectedToSend) : 0
        DispatchQueue.main.async {
            self.uploads.progress(taskId: taskId, progress: progress)
        }
    }

    func urlSession(_: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        let taskId = dataTask.taskIdentifier
        DispatchQueue.main.async {
            self.uploads.received(taskId: taskId, data: data)
        }
    }

    func urlSession(_: URLSession, task: URLSessionTask, didCompleteWithError error: (any Error)?) {
        let taskId = task.taskIdentifier
        let status = (task.response as? HTTPURLResponse)?.statusCode ?? 0
        let message = error?.localizedDescription
        DispatchQueue.main.async {
            self.uploads.completed(taskId: taskId, status: status, error: message)
        }
    }

    func urlSessionDidFinishEvents(forBackgroundURLSession _: URLSession) {
        DispatchQueue.main.async {
            self.uploads.finishBackgroundEvents()
        }
    }
}

private struct YouTubeUploadResponseStatus: Decodable {
    let privacyStatus: String?
}

private struct YouTubeUploadResponse: Decodable {
    let id: String
    let status: YouTubeUploadResponseStatus?
}

@MainActor
final class YouTubeUploads: ObservableObject {
    @Published var uploads: [YouTubeUpload] = []
    var onFinished: ((YouTubeUpload) -> Void)?
    var onUnknownFinished: ((String) -> Void)?
    private var backgroundCompletion: (() -> Void)?
    private var urlSession: URLSession?

    func session() -> URLSession {
        if let urlSession {
            return urlSession
        }
        let configuration = URLSessionConfiguration.background(withIdentifier: uploadSessionIdentifier)
        configuration.sessionSendsLaunchEvents = true
        configuration.isDiscretionary = false
        configuration.timeoutIntervalForResource = 7 * 24 * 3600
        let session = URLSession(configuration: configuration,
                                 delegate: YouTubeUploadDelegate(uploads: self),
                                 delegateQueue: nil)
        urlSession = session
        return session
    }

    func handleBackgroundEvents(completion: @escaping () -> Void) {
        backgroundCompletion = completion
        _ = session()
    }

    func finishBackgroundEvents() {
        backgroundCompletion?()
        backgroundCompletion = nil
    }

    func isActive() -> Bool {
        uploads.contains { $0.state.isActive() }
    }

    func upload(file: URL) -> YouTubeUpload? {
        uploads.last { $0.request.file == file }
    }

    private func find(taskId: Int) -> YouTubeUpload? {
        uploads.first { $0.task?.taskIdentifier == taskId }
    }

    func progress(taskId: Int, progress: Double) {
        guard let upload = find(taskId: taskId), upload.state.isActive() else {
            return
        }
        upload.state = progress >= 1 ? .finishing : .uploading(progress: progress)
    }

    func received(taskId: Int, data: Data) {
        find(taskId: taskId)?.responseData.append(data)
    }

    func completed(taskId: Int, status: Int, error: String?) {
        guard let upload = find(taskId: taskId) else {
            logger.info("youtube-upload: Unknown task \(taskId) completed with \(status)")
            if (200 ..< 300).contains(status) {
                onUnknownFinished?("")
            }
            return
        }
        upload.task = nil
        guard error == nil, (200 ..< 300).contains(status),
              let response = try? JSONDecoder().decode(YouTubeUploadResponse.self, from: upload.responseData)
        else {
            let body = String(bytes: upload.responseData, encoding: .utf8) ?? ""
            logger.info("youtube-upload: Failed with \(status) \(error ?? "") \(body)")
            if upload.state.isActive() {
                upload.state = .failed(uploadFailureMessage(status: status, error: error))
            }
            return
        }
        logger.info("youtube-upload: Uploaded \(response.id)")
        upload.state = .done(videoId: response.id, privacy: response.status?.privacyStatus ?? "")
        onFinished?(upload)
    }

    func cancel(_ upload: YouTubeUpload) {
        upload.task?.cancel()
        upload.task = nil
        uploads.removeAll { $0 === upload }
    }
}

private func uploadFailureMessage(status: Int, error: String?) -> String {
    switch status {
    case 401:
        String(localized: "YouTube asked to sign in again. Sign in under YouTube streams → YouTube account.")
    case 403:
        String(localized: "YouTube refused the upload. You may have reached today's upload limit.")
    case 0:
        error ?? String(localized: "The connection was lost.")
    default:
        String(localized: "YouTube answered with error \(status).")
    }
}

func recordingStartDate(url: URL) -> Date {
    let attributes = try? FileManager.default.attributesOfItem(atPath: url.path)
    return (attributes?[.creationDate] as? Date) ?? (attributes?[.modificationDate] as? Date) ?? Date()
}

func momentsInRecording(_ moments: [SettingsStreamMoment], start: Date, duration: Double) -> [MomentOffset] {
    moments.compactMap { moment in
        let offset = moment.time.timeIntervalSince(start)
        guard offset >= 0, offset <= duration else {
            return nil
        }
        return MomentOffset(offset: offset, title: moment.title)
    }
}

struct YouTubeUploadDraft {
    let title: String
    let description: String
    let start: Date
    let duration: Double
}

extension Model {
    func recordingFiles() -> [URL] {
        let directory = recordingsStorage.defaultStorageDirectory()
        let files = (try? FileManager.default.contentsOfDirectory(at: directory,
                                                                  includingPropertiesForKeys: [.creationDateKey],
                                                                  options: [.skipsHiddenFiles])) ?? []
        return files
            .filter { $0.pathExtension.lowercased() == "mp4" && $0.fileSize > 0 && $0 != currentRecording?.url() }
            .sorted { recordingStartDate(url: $0) > recordingStartDate(url: $1) }
    }

    func makeYouTubeUploadDraft(file: URL, onCompleted: @escaping @MainActor (YouTubeUploadDraft?) -> Void) {
        let start = recordingStartDate(url: file)
        Task {
            let recording = await checkRecording(url: file)
            guard case let .saved(duration) = recording.state else {
                onCompleted(nil)
                return
            }
            let moments = momentsInRecording(database.streams.flatMap(\.moments), start: start, duration: duration)
            makeYouTubeBroadcastText(details: stream.youTubeBroadcast, date: start) { text in
                var description = text.description
                if !moments.isEmpty {
                    let chapters = makeYouTubeChapters(moments: moments,
                                                       duration: duration,
                                                       startTitle: String(localized: "Start"))
                    description = descriptionWithChapters(description: description,
                                                          chapters: formatYouTubeChapters(chapters))
                }
                onCompleted(YouTubeUploadDraft(title: text.title,
                                               description: description,
                                               start: start,
                                               duration: duration))
            }
        }
    }

    func uploadRecordingToYouTube(_ request: YouTubeUploadRequest) {
        guard !isLive else {
            makeErrorToast(title: String(localized: "Upload after the stream ends"),
                           subTitle: String(localized: "Uploading while live would slow down the stream."))
            return
        }
        if let previous = youTubeUploads.upload(file: request.file), !previous.state.isActive() {
            youTubeUploads.uploads.removeAll { $0 === previous }
        }
        guard youTubeUploads.upload(file: request.file) == nil else {
            return
        }
        let upload = YouTubeUpload(request: request)
        youTubeUploads.uploads.append(upload)
        youTubeUploads.onFinished = { [weak self] upload in
            self?.youTubeUploadFinished(upload)
        }
        youTubeUploads.onUnknownFinished = { [weak self] _ in
            self?.makeToast(title: String(localized: "A YouTube upload finished"),
                            subTitle: String(localized: "Find it in YouTube Studio."))
        }
        logger.info("youtube-upload: Starting \(request.file.lastPathComponent)")
        getYouTubeApi(stream: youTubeAccount) { youTubeApi in
            guard let youTubeApi else {
                upload.state = .failed(String(localized: "Sign in under YouTube streams → YouTube account first."))
                return
            }
            let details = self.stream.youTubeBroadcast
            youTubeApi.startVideoUpload(title: request.title,
                                        description: request.description,
                                        categoryId: details.category.rawValue,
                                        tags: details.tagList(),
                                        visibility: request.visibility,
                                        madeForKids: details.madeForKids,
                                        size: request.file.fileSize)
            { response in
                guard upload.state == .preparing, self.youTubeUploads.uploads.contains(where: { $0 === upload }) else {
                    return
                }
                guard case let .success(uploadUrl) = response else {
                    upload.state = .failed(String(localized: "YouTube didn't accept the upload."))
                    return
                }
                let task = self.youTubeUploads.session().uploadTask(
                    with: youTubeApi.makeVideoUploadRequest(url: uploadUrl),
                    fromFile: request.file
                )
                upload.task = task
                upload.state = .uploading(progress: 0)
                task.resume()
            }
        }
    }

    private func youTubeUploadFinished(_ upload: YouTubeUpload) {
        guard case let .done(videoId, privacy) = upload.state else {
            return
        }
        if privacy != upload.request.visibility.rawValue, privacy == "private" {
            makeToast(title: String(localized: "Uploaded to YouTube as private"),
                      subTitle: String(localized: "YouTube kept it private. Change it in YouTube Studio."))
        } else {
            makeToast(title: String(localized: "Uploaded to YouTube"),
                      subTitle: String(localized: "YouTube is processing it now."))
        }
        guard upload.request.addThumbnail else {
            return
        }
        makeYouTubeThumbnail(details: stream.youTubeBroadcast, date: upload.request.recordingStart) { thumbnail in
            guard let jpeg = thumbnail.flatMap(youTubeThumbnailJpeg) else {
                return
            }
            self.getYouTubeApi(stream: self.youTubeAccount) { youTubeApi in
                youTubeApi?.setThumbnail(videoId: videoId, jpeg: jpeg) { ok in
                    logger.info("youtube-upload: Thumbnail for \(videoId): \(ok)")
                }
            }
        }
    }
}
