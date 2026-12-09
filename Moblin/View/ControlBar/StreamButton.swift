import SwiftUI

private struct StreamButtonText: View {
    @ObservedObject var database: Database
    let text: String

    var body: some View {
        Text(text)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .foregroundStyle(.white)
            .frame(minWidth: 60)
            .padding(5)
            .background(RoundedRectangle(cornerRadius: 10).fill(database.streamButtonColorColor))
    }
}

private struct EndButtonView: View {
    @EnvironmentObject var model: Model
    @Binding var presentingGoLiveNotificationConfirm: Bool
    @State private var presentingStopConfirm = false

    var body: some View {
        StreamButtonText(database: model.database, text: String(localized: "End"))
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(.white)
            )
            .onTapGesture {
                presentingStopConfirm = true
            }
            .onLongPressGesture {
                model.toggleShowingPanel(type: nil, panel: .streamingButtonSettings)
            }
            .confirmationDialog("", isPresented: $presentingGoLiveNotificationConfirm) {
                Button("Send Go live notification") {
                    model.sendGoLiveNotification()
                }
            }
            .confirmationDialog("", isPresented: $presentingStopConfirm, titleVisibility: .hidden) {
                if model.stream.obsAutoStopStream, model.stream.obsAutoStopRecording {
                    Button("End but leave OBS streaming and recording") {
                        model.endStreamWithSummary(stopObsStreamIfEnabled: false, stopObsRecordingIfEnabled: false)
                    }
                } else if model.stream.obsAutoStopStream {
                    Button("End but leave OBS streaming") {
                        model.endStreamWithSummary(stopObsStreamIfEnabled: false)
                    }
                } else if model.stream.obsAutoStopRecording {
                    Button("End but leave OBS recording") {
                        model.endStreamWithSummary(stopObsRecordingIfEnabled: false)
                    }
                }
                if model.stream.youTubeBroadcast.enabled {
                    Button("End broadcast", role: .destructive) {
                        model.endYouTubeBroadcast()
                    }
                    Button("Disconnect, continue later") {
                        model.clearPause()
                        model.endStreamWithSummary()
                    }
                } else {
                    Button("End") {
                        model.clearPause()
                        model.endStreamWithSummary()
                    }
                }
            } message: {
                if model.stream.youTubeBroadcast.enabled {
                    Text("Disconnect keeps the YouTube broadcast open. Go live again on this stream to continue the same video.")
                }
            }
    }
}

private struct GoLiveButtonView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var database: Database
    @ObservedObject var createStreamWizard: CreateStreamWizard
    @State private var presentingStreams = false

    var body: some View {
        StreamButtonText(database: database,
                         text: database.streams.isEmpty ? String(localized: "Setup") : String(localized: "Go Live"))
            .onTapGesture {
                presentingStreams = true
            }
            .onLongPressGesture {
                model.toggleShowingPanel(type: nil, panel: .streamingButtonSettings)
            }
            .sheet(isPresented: $presentingStreams) {
                NavigationStack {
                    YouTubeStreamsView(database: database, createStreamWizard: createStreamWizard) {
                        presentingStreams = false
                    }
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        CloseToolbar(presenting: $presentingStreams)
                    }
                }
            }
    }
}

private struct StopRecordingButtonView: View {
    @EnvironmentObject var model: Model
    @State private var presentingConfirm = false

    var body: some View {
        Button {
            presentingConfirm = true
        } label: {
            Label("Stop recording", systemImage: "stop.circle")
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .foregroundStyle(.white)
                .frame(minWidth: 60)
                .padding(5)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color(white: 0.3)))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(.red))
        }
        .buttonStyle(.plain)
        .confirmationDialog("", isPresented: $presentingConfirm, titleVisibility: .hidden) {
            Button("Stop recording", role: .destructive) {
                model.stopRecording(toastTitle: String(localized: "Recording saved"),
                                    toastSubTitle: String(localized: "Upload it from Settings → Recordings."))
            }
        }
    }
}

private struct PauseButtonView: View {
    @EnvironmentObject var model: Model

    var body: some View {
        Button {
            if model.streamPaused {
                model.resumeStream()
            } else {
                model.pauseStream()
            }
        } label: {
            Text(model.streamPaused ? String(localized: "Resume") : String(localized: "Pause"))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .foregroundStyle(.white)
                .frame(minWidth: 60)
                .padding(5)
                .background(RoundedRectangle(cornerRadius: 10)
                    .fill(model.streamPaused ? Color.green.opacity(0.8) : Color(white: 0.3)))
        }
        .buttonStyle(.plain)
    }
}

struct StartBroadcastButtonView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var status: StatusTopLeft
    @State private var presentingConfirm = false

    var body: some View {
        let state = status.youTubeBroadcastState ?? ""
        if model.stream.youTubeBroadcast.testFirst, ["ready", "testStarting", "testing"].contains(state) {
            Button {
                presentingConfirm = true
            } label: {
                Text(state == "testing" ? String(localized: "Start broadcast") : String(localized: "Preparing test…"))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .foregroundStyle(.white)
                    .font(.subheadline.bold())
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Capsule()
                        .fill(state == "testing" ? Color.green.opacity(0.9) : Color(white: 0.3)))
            }
            .buttonStyle(.plain)
            .disabled(state != "testing")
            .confirmationDialog("Go live to viewers now?", isPresented: $presentingConfirm, titleVisibility: .visible) {
                Button("Start broadcast") {
                    model.startYouTubeBroadcastFromTest()
                }
            }
        }
    }
}

struct MakePublicButtonView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var status: StatusTopLeft
    @State private var presentingConfirm = false

    var body: some View {
        if let privacy = status.youTubeBroadcastPrivacy, privacy != "public" {
            Button {
                presentingConfirm = true
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "globe")
                    Text("Make public")
                }
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .foregroundStyle(.white)
                .font(.subheadline.bold())
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Capsule().fill(Color.blue.opacity(0.9)))
            }
            .buttonStyle(.plain)
            .confirmationDialog(String(localized: "Make this broadcast public? It's \(privacy) now. Everyone will be able to find and watch it."),
                                isPresented: $presentingConfirm,
                                titleVisibility: .visible)
            {
                Button("Make public") {
                    model.makeYouTubeBroadcastPublic()
                }
            }
        }
    }
}

struct StreamButton: View {
    @EnvironmentObject var model: Model
    @ObservedObject var show: Show
    @State private var presentingGoLiveNotificationConfirm = false

    var body: some View {
        if model.isLive {
            HStack(spacing: 6) {
                PauseButtonView()
                EndButtonView(presentingGoLiveNotificationConfirm: $presentingGoLiveNotificationConfirm)
            }
            .disabled(show.chatPhone)
            .opacity(show.chatPhone ? 0.5 : 1)
        } else {
            HStack(spacing: 6) {
                if model.isRecording {
                    StopRecordingButtonView()
                }
                GoLiveButtonView(database: model.database, createStreamWizard: model.createStreamWizard)
            }
            .disabled(show.chatPhone)
            .opacity(show.chatPhone ? 0.5 : 1)
        }
    }
}
