import SwiftUI

private struct PreflightStatusIconView: View {
    let status: PreflightStatus

    var body: some View {
        switch status {
        case .checking:
            ProgressView()
                .frame(width: 22)
        case .ok:
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(.green)
                .frame(width: 22)
        case .skipped:
            Image(systemName: "minus.circle")
                .foregroundStyle(.secondary)
                .frame(width: 22)
        case .warning:
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.yellow)
                .frame(width: 22)
        case .failed:
            Image(systemName: "xmark.octagon.fill")
                .foregroundStyle(.red)
                .frame(width: 22)
        }
    }
}

private struct PreflightRowView: View {
    let kind: PreflightCheckKind
    let result: PreflightResult

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            PreflightStatusIconView(status: result.status)
            VStack(alignment: .leading, spacing: 2) {
                Text(kind.title())
                if !result.detail.isEmpty {
                    Text(result.detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}

private struct PreflightBackupView: View {
    @ObservedObject var recording: SettingsStreamRecording
    let onChange: () -> Void

    var body: some View {
        Section {
            Toggle("Backup recording", isOn: Binding(get: {
                recording.autoStartRecording
            }, set: { value in
                recording.autoStartRecording = value
                recording.autoStopRecording = value
                onChange()
            }))
        } footer: {
            Text("Records while you are live, even if the network drops. Find the files in Settings → Recordings.")
        }
    }
}

private struct PreflightScheduledView: View {
    @ObservedObject var stream: SettingsStream
    @Binding var scheduledId: String?

    var body: some View {
        Section {
            Picker("Broadcast", selection: $scheduledId) {
                Text("New broadcast").tag(String?.none)
                ForEach(stream.youTubeScheduledBroadcasts) { broadcast in
                    VStack(alignment: .leading) {
                        Text(broadcast.title)
                        Text(broadcast.startTime.formatted(date: .abbreviated, time: .shortened))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .tag(String?.some(broadcast.id))
                }
            }
            .pickerStyle(.inline)
            .labelsHidden()
        } header: {
            Text("Broadcast")
        } footer: {
            if scheduledId == nil {
                Text("Your scheduled broadcasts are left as they are.")
            } else {
                Text("Starts the scheduled broadcast now, on the link you shared. A broadcast you left open on this stream is ended.")
            }
        }
    }
}

struct PreflightView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var stream: SettingsStream
    @StateObject private var preflight = Preflight()
    @State private var scheduledId: String?
    let onGoLive: () -> Void

    private func scheduled() -> SettingsYouTubeScheduledBroadcast? {
        stream.youTubeScheduledBroadcasts.first { $0.id == scheduledId }
    }

    private func goLiveText(_ overall: PreflightStatus) -> String {
        switch overall {
        case .warning, .failed:
            String(localized: "Go live anyway")
        default:
            String(localized: "Go live")
        }
    }

    var body: some View {
        let overall = preflight.overall()
        Form {
            Section {
                ForEach(PreflightCheckKind.allCases) { kind in
                    PreflightRowView(kind: kind, result: preflight.result(kind))
                }
            } footer: {
                switch overall {
                case .checking:
                    Text("Checking. You can go live now without waiting.")
                case .failed:
                    Text("Something needs attention before going live.")
                case .warning:
                    Text("Some checks need a look.")
                default:
                    Text("All set.")
                }
            }
            if stream.youTubeBroadcast.enabled, !stream.youTubeScheduledBroadcasts.isEmpty {
                PreflightScheduledView(stream: stream, scheduledId: $scheduledId)
            }
            if stream.youTubeBroadcast.enabled, scheduled() == nil {
                Section {
                    YouTubeTitlePreviewView(details: stream.youTubeBroadcast) {
                        Date()
                    }
                } header: {
                    Text("YouTube title")
                } footer: {
                    Text("A broadcast that is still open keeps its current title.")
                }
            }
            PreflightBackupView(recording: stream.recording) {
                model.updatePreflightStorage(preflight, stream: stream)
            }
            .disabled(model.isLive)
            if isOuterScreenSupported() {
                Section {
                    OuterScreenToggleView(database: model.database)
                } footer: {
                    Text("The people you film see what viewers see. Uses more battery. Change it during a stream in Settings → Display.")
                }
            }
            Section {
                Button {
                    preflight.cancel()
                    model.goLive(stream: stream, scheduled: scheduled())
                    onGoLive()
                } label: {
                    Text(goLiveText(overall))
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(Capsule().fill(.red))
                }
                .buttonStyle(.plain)
                .listRowBackground(Color.clear)
                .disabled(model.isLive)
                Button {
                    model.runPreflight(preflight, stream: stream)
                } label: {
                    HCenter {
                        Text("Check again")
                    }
                }
                .disabled(overall == .checking)
            }
        }
        .navigationTitle(stream.name)
        .onAppear {
            scheduledId = dueScheduledBroadcast(stream.youTubeScheduledBroadcasts, now: Date())?.id
            model.refreshScheduledYouTubeBroadcasts(stream: stream)
            model.runPreflight(preflight, stream: stream)
        }
        .onDisappear {
            preflight.cancel()
        }
    }
}
