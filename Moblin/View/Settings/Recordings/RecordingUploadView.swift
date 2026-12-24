import PhotosUI
import SwiftUI

private func formatDuration(_ seconds: Double) -> String {
    Duration.seconds(seconds.rounded()).formatted(.units(allowed: [.hours, .minutes, .seconds], width: .abbreviated))
}

struct YouTubeUploadStatusView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var upload: YouTubeUpload

    private func uploadingText(progress: Double) -> String {
        if upload.request.wifiOnly {
            String(localized: "Uploaded \(Int(progress * 100))%. Waits for Wi-Fi and keeps going in the background.")
        } else {
            String(localized: "Uploaded \(Int(progress * 100))%. Keeps going in the background.")
        }
    }

    var body: some View {
        switch upload.state {
        case .preparing:
            HStack(spacing: 12) {
                ProgressView()
                Text("Starting the upload…")
            }
        case let .uploading(progress):
            VStack(alignment: .leading, spacing: 6) {
                ProgressView(value: progress)
                Text(uploadingText(progress: progress))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Button("Stop the upload", role: .destructive) {
                model.youTubeUploads.cancel(upload)
            }
        case .finishing:
            HStack(spacing: 12) {
                ProgressView()
                Text("Finishing…")
            }
        case let .done(videoId, privacy):
            Label(privacy == "private" ? String(localized: "Uploaded as private") : String(localized: "Uploaded"),
                  systemImage: "checkmark.circle.fill")
                .foregroundStyle(.green)
            if let url = URL(string: "https://youtu.be/\(videoId)") {
                ShareLink(item: url) {
                    Label("Share the video", systemImage: "square.and.arrow.up")
                }
            }
        case let .failed(message):
            Label(message, systemImage: "xmark.octagon.fill")
                .foregroundStyle(.red)
            Button(upload.uploadUrl == nil ? String(localized: "Try again") : String(localized: "Continue")) {
                model.continueYouTubeUpload(upload)
            }
        }
    }
}

private enum RecordingThumbnail: CaseIterable {
    case details
    case frame
    case photo
    case none

    func toString() -> String {
        switch self {
        case .details:
            String(localized: "Day's details")
        case .frame:
            String(localized: "Frame from the video")
        case .photo:
            String(localized: "Photo")
        case .none:
            String(localized: "None")
        }
    }
}

private struct UploadsSectionView: View {
    @ObservedObject var uploads: YouTubeUploads
    let file: URL

    var body: some View {
        if let upload = uploads.upload(file: trimmedRecordingUrl(file: file)) ?? uploads.upload(file: file) {
            Section {
                YouTubeUploadStatusView(upload: upload)
            } header: {
                Text("Upload")
            }
        }
    }
}

struct RecordingUploadView: View {
    @EnvironmentObject var model: Model
    let file: URL
    @State private var draft: YouTubeUploadDraft?
    @State private var loading = true
    @State private var title = ""
    @State private var description = ""
    @State private var visibility: YouTubeApiLiveBroadcaseVisibility = .unlisted
    @State private var thumbnail: RecordingThumbnail = .details
    @State private var thumbnailImage: UIImage?
    @State private var photoItem: PhotosPickerItem?
    @State private var trimStart = 0.0
    @State private var trimEnd = 0.0
    @State private var cuts: [RecordingCut] = []
    @State private var generatedDescription = ""
    @State private var trimming = false
    @State private var trimFailed = false
    @State private var wifiOnly = true
    @State private var deleteWhenDone = false

    private func isTrimmed(_ draft: YouTubeUploadDraft) -> Bool {
        isRecordingTrimmed(start: trimStart, end: trimEnd, duration: draft.duration, cuts: cuts)
    }

    private func kept() -> [ClosedRange<Double>] {
        recordingKeptRanges(start: trimStart, end: trimEnd, cuts: cuts)
    }

    private func trimText(_ draft: YouTubeUploadDraft) -> String {
        guard isTrimmed(draft) else {
            return String(localized: "Whole recording")
        }
        if cuts.isEmpty {
            return "\(formatRecordingPosition(trimStart)) – \(formatRecordingPosition(trimEnd))"
        }
        return String(localized: "\(formatRecordingPosition(recordingKeptDuration(kept()))) kept")
    }

    private func updateChapters(_ draft: YouTubeUploadDraft) {
        guard description == generatedDescription else {
            return
        }
        model.makeYouTubeUploadDraft(file: file, kept: isTrimmed(draft) ? kept() : nil) { draft in
            guard let draft, description == generatedDescription else {
                return
            }
            description = draft.description
            generatedDescription = draft.description
        }
    }

    private func needsThumbnailImage() -> Bool {
        (thumbnail == .frame || thumbnail == .photo) && thumbnailImage == nil
    }

    private func start(_ draft: YouTubeUploadDraft, file: URL) {
        var request = YouTubeUploadRequest(file: file,
                                           title: title.trim(),
                                           description: description,
                                           visibility: visibility,
                                           recordingStart: draft.start,
                                           addThumbnail: thumbnail == .details,
                                           wifiOnly: wifiOnly,
                                           deleteWhenDone: deleteWhenDone)
        if thumbnail == .frame || thumbnail == .photo, let thumbnailImage {
            request.thumbnail = storeYouTubeUploadThumbnail(image: thumbnailImage)
        }
        model.uploadRecordingToYouTube(request)
    }

    private func upload(_ draft: YouTubeUploadDraft) {
        guard isTrimmed(draft) else {
            start(draft, file: file)
            return
        }
        trimming = true
        trimFailed = false
        let destination = trimmedRecordingUrl(file: file)
        Task { @MainActor in
            let ok = await trimRecording(file: file, kept: kept(), destination: destination)
            trimming = false
            if ok {
                start(draft, file: destination)
            } else {
                trimFailed = true
            }
        }
    }

    var body: some View {
        Form {
            if loading {
                HStack(spacing: 12) {
                    ProgressView()
                    Text("Reading the recording…")
                }
            } else if let draft {
                Section {
                    HStack {
                        Text("Recorded")
                        Spacer()
                        Text(draft.start.formatted(date: .abbreviated, time: .shortened))
                            .foregroundStyle(.secondary)
                    }
                    HStack {
                        Text("Length")
                        Spacer()
                        Text("\(formatDuration(draft.duration)), \(file.fileSize.formatBytes())")
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text(file.lastPathComponent)
                }
                Section {
                    TextField("Title", text: $title, axis: .vertical)
                    Text("\(title.utf16.count) of \(youTubeTitleMaximumLength) characters")
                        .font(.caption)
                        .foregroundStyle(title.utf16.count > youTubeTitleMaximumLength ? .red : .secondary)
                } header: {
                    Text("Title")
                }
                Section {
                    TextField("Description", text: $description, axis: .vertical)
                        .lineLimit(3 ... 12)
                } header: {
                    Text("Description")
                } footer: {
                    Text("Moments you marked while recording are added as chapters.")
                }
                Section {
                    NavigationLink {
                        RecordingTrimView(file: file,
                                          duration: draft.duration,
                                          start: $trimStart,
                                          end: $trimEnd,
                                          cuts: $cuts)
                            .onDisappear {
                                updateChapters(draft)
                            }
                    } label: {
                        HStack {
                            Text("Trim")
                            Spacer()
                            Text(trimText(draft))
                                .foregroundStyle(.secondary)
                        }
                    }
                } footer: {
                    if isTrimmed(draft) {
                        Text("""
                        Uploads \(formatDuration(recordingKeptDuration(kept()))) as a trimmed copy. \
                        The recording itself stays as it is.
                        """)
                    } else {
                        Text("Cut off the beginning or the end, or cut parts out of the middle, before uploading.")
                    }
                }
                Section {
                    Picker("Visibility", selection: $visibility) {
                        ForEach(YouTubeApiLiveBroadcaseVisibility.allCases, id: \.self) {
                            Text($0.toString())
                        }
                    }
                } footer: {
                    Text("Category and tags come from \(model.stream.name).")
                }
                Section {
                    Picker("Thumbnail", selection: $thumbnail) {
                        ForEach(RecordingThumbnail.allCases, id: \.self) {
                            Text($0.toString())
                        }
                    }
                    .onChange(of: thumbnail) { _ in
                        thumbnailImage = nil
                        photoItem = nil
                    }
                    if thumbnail == .frame || thumbnail == .photo, let thumbnailImage {
                        Image(uiImage: thumbnailImage)
                            .resizable()
                            .aspectRatio(16 / 9, contentMode: .fill)
                            .frame(maxWidth: .infinity)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                    if thumbnail == .frame {
                        NavigationLink {
                            RecordingFramePickerView(file: file, range: trimStart ... trimEnd) {
                                thumbnailImage = $0
                            }
                        } label: {
                            Text(thumbnailImage == nil ? String(localized: "Pick a frame") :
                                String(localized: "Pick another frame"))
                        }
                    }
                    if thumbnail == .photo {
                        PhotosPicker(selection: $photoItem, matching: .images) {
                            Text(thumbnailImage == nil ? String(localized: "Pick a photo") :
                                String(localized: "Pick another photo"))
                        }
                        .onChange(of: photoItem) { item in
                            Task { @MainActor in
                                if let data = try? await item?.loadTransferable(type: Data.self) {
                                    thumbnailImage = UIImage(data: data)
                                }
                            }
                        }
                    }
                } footer: {
                    switch thumbnail {
                    case .details:
                        Text("Uses the thumbnail settings of \(model.stream.name).")
                    case .frame:
                        Text("A still from this recording becomes the thumbnail.")
                    case .photo:
                        Text("A photo from your library becomes the thumbnail.")
                    case .none:
                        Text("YouTube picks a frame by itself.")
                    }
                }
                Section {
                    Toggle("Wait for Wi-Fi", isOn: $wifiOnly)
                    Toggle("Delete from this phone after upload", isOn: $deleteWhenDone)
                } footer: {
                    if deleteWhenDone, isTrimmed(draft) {
                        Text("Only the trimmed copy is removed after upload. The full recording stays on this phone.")
                    } else if deleteWhenDone {
                        Text("The recording is removed only after YouTube confirms it got the whole video.")
                    } else {
                        Text("Without Wi-Fi, the upload waits and starts by itself when the phone joins Wi-Fi.")
                    }
                }
                UploadsSectionView(uploads: model.youTubeUploads, file: file)
                Section {
                    Button {
                        upload(draft)
                    } label: {
                        HCenter {
                            if trimming {
                                HStack(spacing: 12) {
                                    ProgressView()
                                    Text("Trimming…")
                                }
                            } else {
                                Text("Upload to YouTube")
                            }
                        }
                    }
                    .disabled(title.trim().isEmpty || title.utf16.count > youTubeTitleMaximumLength || model
                        .isLive || trimming || needsThumbnailImage())
                } footer: {
                    if trimFailed {
                        Text("Couldn't trim the recording. Try again, or upload the whole recording.")
                            .foregroundStyle(.red)
                    } else if needsThumbnailImage() {
                        Text("Pick the thumbnail first, or choose another thumbnail option.")
                    } else if model.isLive {
                        Text("Upload after the stream ends.")
                    } else {
                        Text("Keeps going in the background, and carries on from where it stopped if the app is closed.")
                    }
                }
            } else {
                Label("This recording can't be read. It may be damaged or still being written.",
                      systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.yellow)
            }
        }
        .navigationTitle("Upload to YouTube")
        .onAppear {
            guard loading else {
                return
            }
            model.makeYouTubeUploadDraft(file: file) { draft in
                self.draft = draft
                title = draft?.title ?? ""
                description = draft?.description ?? ""
                generatedDescription = description
                trimEnd = draft?.duration ?? 0
                loading = false
            }
        }
    }
}

struct RecordingsUploadListView: View {
    @EnvironmentObject var model: Model
    @State private var files: [URL] = []

    var body: some View {
        Form {
            Section {
                if files.isEmpty {
                    Text("No recordings on this phone yet.")
                        .foregroundStyle(.secondary)
                }
                ForEach(files, id: \.self) { file in
                    NavigationLink {
                        RecordingUploadView(file: file)
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(recordingStartDate(url: file).formatted(date: .abbreviated, time: .shortened))
                            Text("\(file.lastPathComponent), \(file.fileSize.formatBytes())")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            } footer: {
                Text("Recordings in the default recordings directory. The one being recorded now is not shown.")
            }
        }
        .navigationTitle("Upload to YouTube")
        .onAppear {
            files = model.recordingFiles()
        }
    }
}
