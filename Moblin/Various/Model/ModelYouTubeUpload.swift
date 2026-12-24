import AVFoundation
import Foundation

private let uploadSessionIdentifier = "\(Bundle.main.bundleIdentifier ?? "moblin").youtube-upload"
private let uploadRecordsKey = "youTubeUploadRecords"

enum YouTubeUploadProgress: Equatable {
    case incomplete(offset: UInt64)
    case done(Data)
    case expired
    case failed
}

func youTubeUploadProgress(status: Int, range: String?, data: Data, failed: Bool) -> YouTubeUploadProgress {
    guard !failed else {
        return .failed
    }
    switch status {
    case 200, 201:
        return .done(data)
    case 308:
        guard let end = range?.split(separator: "-").last.flatMap({ UInt64($0) }) else {
            return .incomplete(offset: 0)
        }
        return .incomplete(offset: end + 1)
    case 404, 410:
        return .expired
    default:
        return .failed
    }
}

func writeYouTubeUploadRemainder(of file: URL, from offset: UInt64, to destination: URL) throws {
    try? FileManager.default.removeItem(at: destination)
    guard FileManager.default.createFile(atPath: destination.path, contents: nil) else {
        throw CocoaError(.fileWriteUnknown)
    }
    let input = try FileHandle(forReadingFrom: file)
    defer {
        try? input.close()
    }
    let output = try FileHandle(forWritingTo: destination)
    defer {
        try? output.close()
    }
    try input.seek(toOffset: offset)
    while let chunk = try input.read(upToCount: 8 * 1024 * 1024), !chunk.isEmpty {
        try output.write(contentsOf: chunk)
    }
}

struct YouTubeUploadRecord: Codable, Equatable {
    var fileName: String
    var title: String
    var description: String
    var visibility: YouTubeApiLiveBroadcaseVisibility
    var recordingStart: Date
    var addThumbnail: Bool
    var wifiOnly: Bool
    var deleteWhenDone: Bool
    var uploadUrl: URL?
    var taskId: Int?
    var thumbnailFileName: String?
}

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
    let wifiOnly: Bool
    let deleteWhenDone: Bool
    var thumbnail: URL?
}

@MainActor
final class YouTubeUpload: ObservableObject, Identifiable {
    let id = UUID()
    let request: YouTubeUploadRequest
    @Published var state: YouTubeUploadState = .preparing
    var task: URLSessionTask?
    var taskId: Int?
    var uploadUrl: URL?
    var offset: UInt64 = 0
    var remainderFile: URL?
    var responseData = Data()

    init(request: YouTubeUploadRequest) {
        self.request = request
    }

    func record() -> YouTubeUploadRecord {
        YouTubeUploadRecord(fileName: request.file.lastPathComponent,
                            title: request.title,
                            description: request.description,
                            visibility: request.visibility,
                            recordingStart: request.recordingStart,
                            addThumbnail: request.addThumbnail,
                            wifiOnly: request.wifiOnly,
                            deleteWhenDone: request.deleteWhenDone,
                            uploadUrl: uploadUrl,
                            taskId: taskId,
                            thumbnailFileName: request.thumbnail?.lastPathComponent)
    }

    static func from(record: YouTubeUploadRecord, directory: URL) -> YouTubeUpload {
        let upload = YouTubeUpload(request: YouTubeUploadRequest(
            file: directory.appendingPathComponent(record.fileName),
            title: record.title,
            description: record.description,
            visibility: record.visibility,
            recordingStart: record.recordingStart,
            addThumbnail: record.addThumbnail,
            wifiOnly: record.wifiOnly,
            deleteWhenDone: record.deleteWhenDone,
            thumbnail: record.thumbnailFileName.map { youTubeUploadThumbnailsDirectory().appendingPathComponent($0) }
        ))
        upload.uploadUrl = record.uploadUrl
        upload.taskId = record.taskId
        return upload
    }

    func removeRemainderFile() {
        if let remainderFile {
            try? FileManager.default.removeItem(at: remainderFile)
        }
        remainderFile = nil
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
                    totalBytesExpectedToSend _: Int64)
    {
        let taskId = task.taskIdentifier
        DispatchQueue.main.async {
            self.uploads.progress(taskId: taskId, sent: UInt64(max(totalBytesSent, 0)))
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

private func decodeUploadResponse(_ data: Data) -> YouTubeUploadResponse? {
    try? JSONDecoder().decode(YouTubeUploadResponse.self, from: data)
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
        uploads.last { $0.request.file.lastPathComponent == file.lastPathComponent }
    }

    private func find(taskId: Int) -> YouTubeUpload? {
        uploads.first { $0.taskId == taskId }
    }

    func save() {
        let records = uploads.filter { !$0.isDone() }.map { $0.record() }
        UserDefaults.standard.set(try? JSONEncoder().encode(records), forKey: uploadRecordsKey)
    }

    func restore(directory: URL, onRestored: @escaping @MainActor ([YouTubeUpload]) -> Void) {
        guard let data = UserDefaults.standard.data(forKey: uploadRecordsKey),
              let records = try? JSONDecoder().decode([YouTubeUploadRecord].self, from: data)
        else {
            onRestored([])
            return
        }
        let restored = records
            .map { YouTubeUpload.from(record: $0, directory: directory) }
            .filter { $0.request.file.fileSize > 0 }
        uploads.append(contentsOf: restored)
        save()
        session().getAllTasks { tasks in
            let running = tasks
                .filter { $0.state == .running || $0.state == .suspended }
                .map { ($0.taskIdentifier, $0.countOfBytesSent) }
            DispatchQueue.main.async {
                var pending: [YouTubeUpload] = []
                for upload in restored {
                    if let (_, sent) = running.first(where: { $0.0 == upload.taskId }) {
                        upload.state = .uploading(progress: upload.progress(sent: UInt64(max(sent, 0))))
                    } else {
                        upload.taskId = nil
                        pending.append(upload)
                    }
                }
                self.save()
                onRestored(pending)
            }
        }
    }

    func progress(taskId: Int, sent: UInt64) {
        guard let upload = find(taskId: taskId), upload.state.isActive() else {
            return
        }
        let progress = upload.progress(sent: sent)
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
        upload.taskId = nil
        upload.removeRemainderFile()
        guard error == nil, (200 ..< 300).contains(status), let response = decodeUploadResponse(upload.responseData)
        else {
            let body = String(bytes: upload.responseData, encoding: .utf8) ?? ""
            logger.info("youtube-upload: Failed with \(status) \(error ?? "") \(body)")
            if upload.state.isActive() {
                upload.state = .failed(uploadFailureMessage(status: status, error: error))
            }
            save()
            return
        }
        finish(upload, response: response)
    }

    func finish(_ upload: YouTubeUpload, data: Data) {
        guard let response = decodeUploadResponse(data) else {
            upload.state = .failed(String(localized: "YouTube didn't say how the upload went. Check YouTube Studio."))
            save()
            return
        }
        finish(upload, response: response)
    }

    private func finish(_ upload: YouTubeUpload, response: YouTubeUploadResponse) {
        logger.info("youtube-upload: Uploaded \(response.id)")
        upload.state = .done(videoId: response.id, privacy: response.status?.privacyStatus ?? "")
        save()
        onFinished?(upload)
    }

    func cancel(_ upload: YouTubeUpload) {
        upload.task?.cancel()
        upload.task = nil
        upload.taskId = nil
        upload.removeRemainderFile()
        if let thumbnail = upload.request.thumbnail {
            try? FileManager.default.removeItem(at: thumbnail)
        }
        uploads.removeAll { $0 === upload }
        save()
    }
}

extension YouTubeUpload {
    func isDone() -> Bool {
        if case .done = state {
            return true
        }
        return false
    }

    func progress(sent: UInt64) -> Double {
        let size = request.file.fileSize
        guard size > 0 else {
            return 0
        }
        return min(Double(offset + sent) / Double(size), 1)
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

    func makeYouTubeUploadDraft(file: URL,
                                kept: [ClosedRange<Double>]? = nil,
                                onCompleted: @escaping @MainActor (YouTubeUploadDraft?) -> Void)
    {
        let start = recordingStartDate(url: file)
        Task {
            let recording = await checkRecording(url: file)
            guard case let .saved(duration) = recording.state else {
                onCompleted(nil)
                return
            }
            let kept = kept ?? [0 ... duration]
            let uploadedDuration = recordingKeptDuration(kept)
            let moments = momentsInRecording(database.streams.flatMap(\.moments), start: start, duration: duration)
                .compactMap { moment in
                    recordingKeptOffset(moment.offset, kept: kept).map {
                        MomentOffset(offset: $0, title: moment.title)
                    }
                }
            makeYouTubeBroadcastText(details: stream.youTubeBroadcast, date: start) { text in
                var description = text.description
                if !moments.isEmpty {
                    let chapters = makeYouTubeChapters(moments: moments,
                                                       duration: uploadedDuration,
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

    func restoreYouTubeUploads() {
        setupYouTubeUploadCallbacks()
        youTubeUploads.restore(directory: recordingsStorage.defaultStorageDirectory()) { pending in
            for upload in pending {
                if upload.uploadUrl == nil || self.isLive {
                    upload.state = .failed(String(localized: "The upload stopped when the app closed. Tap Continue."))
                } else {
                    self.continueYouTubeUpload(upload)
                }
            }
        }
    }

    private func setupYouTubeUploadCallbacks() {
        youTubeUploads.onFinished = { [weak self] upload in
            self?.youTubeUploadFinished(upload)
        }
        youTubeUploads.onUnknownFinished = { [weak self] _ in
            self?.makeToast(title: String(localized: "A YouTube upload finished"),
                            subTitle: String(localized: "Find it in YouTube Studio."))
        }
    }

    private func refuseUploadWhileLive() -> Bool {
        guard isLive else {
            return false
        }
        makeErrorToast(title: String(localized: "Upload after the stream ends"),
                       subTitle: String(localized: "Uploading while live would slow down the stream."))
        return true
    }

    private func isUploadCurrent(_ upload: YouTubeUpload) -> Bool {
        upload.state == .preparing && youTubeUploads.uploads.contains { $0 === upload }
    }

    func uploadRecordingToYouTube(_ request: YouTubeUploadRequest) {
        guard !refuseUploadWhileLive() else {
            return
        }
        if let previous = youTubeUploads.upload(file: request.file), !previous.state.isActive() {
            youTubeUploads.cancel(previous)
        }
        guard youTubeUploads.upload(file: request.file) == nil else {
            return
        }
        let upload = YouTubeUpload(request: request)
        youTubeUploads.uploads.append(upload)
        setupYouTubeUploadCallbacks()
        logger.info("youtube-upload: Starting \(request.file.lastPathComponent)")
        startYouTubeUpload(upload)
    }

    private func startYouTubeUpload(_ upload: YouTubeUpload) {
        let request = upload.request
        upload.state = .preparing
        upload.uploadUrl = nil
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
                guard self.isUploadCurrent(upload) else {
                    return
                }
                guard case let .success(uploadUrl) = response else {
                    upload.state = .failed(String(localized: "YouTube didn't accept the upload."))
                    return
                }
                upload.uploadUrl = uploadUrl
                self.sendYouTubeUpload(upload, youTubeApi: youTubeApi, offset: 0)
            }
        }
    }

    func continueYouTubeUpload(_ upload: YouTubeUpload) {
        guard !refuseUploadWhileLive() else {
            return
        }
        setupYouTubeUploadCallbacks()
        guard let uploadUrl = upload.uploadUrl else {
            startYouTubeUpload(upload)
            return
        }
        logger.info("youtube-upload: Continuing \(upload.request.file.lastPathComponent)")
        upload.state = .preparing
        getYouTubeApi(stream: youTubeAccount) { youTubeApi in
            guard let youTubeApi else {
                upload.state = .failed(String(localized: "Sign in under YouTube streams → YouTube account first."))
                return
            }
            youTubeApi.queryVideoUpload(url: uploadUrl, size: upload.request.file.fileSize) { progress in
                guard self.isUploadCurrent(upload) else {
                    return
                }
                switch progress {
                case let .incomplete(offset):
                    self.sendYouTubeUpload(upload, youTubeApi: youTubeApi, offset: offset)
                case let .done(data):
                    self.youTubeUploads.finish(upload, data: data)
                case .expired:
                    self.startYouTubeUpload(upload)
                case .failed:
                    upload.state = .failed(String(localized: "Couldn't reach YouTube. Try again later."))
                }
            }
        }
    }

    private func sendYouTubeUpload(_ upload: YouTubeUpload, youTubeApi: YouTubeApi, offset: UInt64) {
        guard let uploadUrl = upload.uploadUrl else {
            return
        }
        let file = upload.request.file
        let size = file.fileSize
        let remainder = FileManager.default.temporaryDirectory
            .appendingPathComponent("youtube-upload-\(upload.id.uuidString).mp4")
        Task {
            let source: URL? = if offset == 0 {
                file
            } else {
                await Task.detached {
                    (try? writeYouTubeUploadRemainder(of: file, from: offset, to: remainder)) == nil ? nil : remainder
                }.value
            }
            guard self.isUploadCurrent(upload) else {
                return
            }
            guard let source else {
                upload.state = .failed(String(localized: "Couldn't read the recording to continue the upload."))
                return
            }
            if offset > 0 {
                upload.remainderFile = remainder
            }
            let task = self.youTubeUploads.session().uploadTask(
                with: youTubeApi.makeVideoUploadRequest(url: uploadUrl,
                                                        offset: offset,
                                                        size: size,
                                                        wifiOnly: upload.request.wifiOnly),
                fromFile: source
            )
            upload.offset = offset
            upload.responseData = Data()
            upload.task = task
            upload.taskId = task.taskIdentifier
            upload.state = .uploading(progress: upload.progress(sent: 0))
            self.youTubeUploads.save()
            task.resume()
        }
    }

    private func youTubeUploadFinished(_ upload: YouTubeUpload) {
        guard case let .done(videoId, privacy) = upload.state else {
            return
        }
        if upload.request.deleteWhenDone {
            deleteUploadedRecording(upload.request.file)
        } else if privacy != upload.request.visibility.rawValue, privacy == "private" {
            makeToast(title: String(localized: "Uploaded to YouTube as private"),
                      subTitle: String(localized: "YouTube kept it private. Change it in YouTube Studio."))
        } else {
            makeToast(title: String(localized: "Uploaded to YouTube"),
                      subTitle: String(localized: "YouTube is processing it now."))
        }
        if let thumbnail = upload.request.thumbnail {
            let jpeg = try? Data(contentsOf: thumbnail)
            try? FileManager.default.removeItem(at: thumbnail)
            guard let jpeg else {
                return
            }
            getYouTubeApi(stream: youTubeAccount) { youTubeApi in
                youTubeApi?.setThumbnail(videoId: videoId, jpeg: jpeg) { ok in
                    logger.info("youtube-upload: Thumbnail for \(videoId): \(ok)")
                }
            }
            return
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

    private func deleteUploadedRecording(_ file: URL) {
        guard file.lastPathComponent != currentRecording?.url()?.lastPathComponent else {
            return
        }
        do {
            try FileManager.default.removeItem(at: file)
            logger.info("youtube-upload: Deleted \(file.lastPathComponent)")
            makeToast(title: String(localized: "Uploaded to YouTube"),
                      subTitle: String(localized: "The recording was removed from this phone."))
        } catch {
            makeErrorToast(title: String(localized: "Uploaded to YouTube"),
                           subTitle: String(localized: "Couldn't remove the recording from this phone."))
        }
    }
}
