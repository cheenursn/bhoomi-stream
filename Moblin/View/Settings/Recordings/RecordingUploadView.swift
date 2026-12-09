import SwiftUI

private func formatDuration(_ seconds: Double) -> String {
    Duration.seconds(seconds.rounded()).formatted(.units(allowed: [.hours, .minutes, .seconds], width: .abbreviated))
}

struct YouTubeUploadStatusView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var upload: YouTubeUpload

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
                Text("Uploading \(Int(progress * 100))%. Keep Bhoomi Stream open on Wi-Fi for the fastest upload.")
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
            Button("Try again") {
                model.uploadRecordingToYouTube(upload.request)
            }
        }
    }
}

private struct UploadsSectionView: View {
    @ObservedObject var uploads: YouTubeUploads
    let file: URL

    var body: some View {
        if let upload = uploads.upload(file: file) {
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
    @State private var addThumbnail = true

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
                    Picker("Visibility", selection: $visibility) {
                        ForEach(YouTubeApiLiveBroadcaseVisibility.allCases, id: \.self) {
                            Text($0.toString())
                        }
                    }
                    Toggle("Thumbnail with the day's details", isOn: $addThumbnail)
                } footer: {
                    Text("Uses the thumbnail settings of \(model.stream.name). Category and tags come from it too.")
                }
                UploadsSectionView(uploads: model.youTubeUploads, file: file)
                Section {
                    Button {
                        model.uploadRecordingToYouTube(YouTubeUploadRequest(file: file,
                                                                            title: title.trim(),
                                                                            description: description,
                                                                            visibility: visibility,
                                                                            recordingStart: draft.start,
                                                                            addThumbnail: addThumbnail))
                    } label: {
                        HCenter {
                            Text("Upload to YouTube")
                        }
                    }
                    .disabled(title.trim().isEmpty || title.utf16.count > youTubeTitleMaximumLength || model.isLive)
                } footer: {
                    if model.isLive {
                        Text("Upload after the stream ends.")
                    } else {
                        Text("Continues in the background. Large recordings can take a long time on mobile data.")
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
