import SwiftUI

private func formatSeconds(_ seconds: Double) -> String {
    Duration.seconds(seconds.rounded()).formatted(.units(allowed: [.hours, .minutes, .seconds], width: .abbreviated))
}

private struct SummaryRowView: View {
    let image: String
    let color: Color
    let title: String
    var detail: String = ""

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: image)
                .foregroundStyle(color)
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                if !detail.isEmpty {
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}

private struct SummaryValueView: View {
    let name: LocalizedStringKey
    let value: String

    var body: some View {
        HStack {
            Text(name)
            Spacer()
            Text(value)
                .foregroundStyle(.secondary)
        }
    }
}

private struct SummaryConnectionView: View {
    @ObservedObject var summary: StreamSummaryProvider

    var body: some View {
        if !summary.everConnected {
            SummaryRowView(image: "xmark.octagon.fill",
                           color: .red,
                           title: String(localized: "Never connected"),
                           detail: String(localized: "Nothing reached the streaming server."))
        } else if summary.drops == 0 {
            SummaryRowView(image: "checkmark.circle.fill",
                           color: .green,
                           title: String(localized: "No connection drops"))
        } else {
            SummaryRowView(image: "exclamationmark.triangle.fill",
                           color: .yellow,
                           title: String(localized: "Connection drops: \(summary.drops)"),
                           detail: String(localized: "Offline for \(formatSeconds(summary.offlineSeconds)) in total"))
        }
    }
}

private struct SummaryRecordingView: View {
    let recording: StreamSummaryRecording

    var body: some View {
        let name = recording.url.lastPathComponent
        switch recording.state {
        case .checking:
            HStack(spacing: 12) {
                ProgressView()
                    .frame(width: 22)
                Text("Checking the recording…")
            }
        case .recording:
            SummaryRowView(image: "record.circle",
                           color: .red,
                           title: String(localized: "Still recording"),
                           detail: name)
        case let .saved(seconds):
            SummaryRowView(image: "checkmark.circle.fill",
                           color: .green,
                           title: String(localized: "Saved: \(formatSeconds(seconds)), \(recording.size.formatBytes())"),
                           detail: name)
            NavigationLink {
                RecordingUploadView(file: recording.url)
            } label: {
                Label("Upload to YouTube", systemImage: "icloud.and.arrow.up")
            }
        case .damaged:
            SummaryRowView(image: "exclamationmark.triangle.fill",
                           color: .yellow,
                           title: String(localized: "Saved, but it may not play"),
                           detail: "\(name), \(recording.size.formatBytes())")
        case .missing:
            SummaryRowView(image: "xmark.octagon.fill",
                           color: .red,
                           title: String(localized: "Not saved"),
                           detail: name)
        }
    }
}

private struct SummaryYouTubeView: View {
    @ObservedObject var summary: StreamSummaryProvider
    let videoUrl: URL

    var body: some View {
        Section {
            switch summary.broadcast {
            case .none:
                EmptyView()
            case .leftOpen:
                SummaryRowView(image: "pause.circle",
                               color: .yellow,
                               title: String(localized: "Broadcast left open"),
                               detail: String(localized: "Go live again on this stream to continue it."))
            case .ending:
                HStack(spacing: 12) {
                    ProgressView()
                        .frame(width: 22)
                    Text("Ending the broadcast…")
                }
            case .ended:
                SummaryRowView(image: "checkmark.circle.fill",
                               color: .green,
                               title: String(localized: "Broadcast ended"))
            case .failed:
                SummaryRowView(image: "xmark.octagon.fill",
                               color: .red,
                               title: String(localized: "Broadcast not ended"),
                               detail: String(localized: "End it in YouTube Studio."))
            }
            switch summary.chapters {
            case .none:
                EmptyView()
            case .adding:
                HStack(spacing: 12) {
                    ProgressView()
                        .frame(width: 22)
                    Text("Adding chapters…")
                }
            case .added:
                SummaryRowView(image: "checkmark.circle.fill",
                               color: .green,
                               title: String(localized: "Chapters added to the description"))
            case .failed:
                SummaryRowView(image: "exclamationmark.triangle.fill",
                               color: .yellow,
                               title: String(localized: "Chapters not added"),
                               detail: String(localized: "Try again from the stream's Moments."))
            }
            ShareLink(item: videoUrl) {
                Label("Share the video", systemImage: "square.and.arrow.up")
            }
        } header: {
            Text("YouTube")
        }
    }
}

struct StreamSummaryView: View {
    @ObservedObject var summary: StreamSummaryProvider
    @Binding var presenting: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    SummaryValueView(name: "Duration", value: formatSeconds(summary.duration))
                    SummaryConnectionView(summary: summary)
                    SummaryValueView(name: "Moments marked", value: String(summary.moments))
                } header: {
                    Text(summary.name)
                }
                Section {
                    if summary.recordings.isEmpty {
                        SummaryRowView(image: "minus.circle",
                                       color: .secondary,
                                       title: String(localized: "Not recorded"))
                    }
                    ForEach(summary.recordings) { recording in
                        SummaryRecordingView(recording: recording)
                    }
                } header: {
                    Text("Recording")
                }
                if let videoUrl = summary.videoUrl {
                    SummaryYouTubeView(summary: summary, videoUrl: videoUrl)
                }
                Section {
                    SummaryValueView(name: "Average bitrate", value: summary.averageBitrate)
                    SummaryValueView(name: "Data sent", value: summary.totalBytes.formatBytes())
                    SummaryValueView(name: "Lowest battery", value: summary.lowestBattery)
                } header: {
                    Text("Details")
                }
            }
            .navigationTitle("Stream summary")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                CloseToolbar(presenting: $presenting)
            }
        }
    }
}
