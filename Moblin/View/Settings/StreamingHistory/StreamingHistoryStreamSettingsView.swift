import SwiftUI

private struct StreamingHistoryStreamSettingsGeneralView: View {
    let stream: StreamingHistoryStream

    var body: some View {
        Section {
            TextValueView(name: "Start time", value: stream.startTime.formatted())
            TextValueView(name: "Duration", value: stream.duration().formatWithSeconds())
            TextValueView(name: "Total sent", value: stream.totalBytes.formatBytes())
            TextValueView(name: "Average bitrate", value: stream.averageBitrateString())
            TextValueView(name: "Highest bitrate", value: stream.highestBitrateString())
        } header: {
            Text("General")
        }
    }
}

private func formatOffset(_ seconds: Double) -> String {
    let total = Int(seconds.rounded())
    let hours = total / 3600
    let minutes = (total % 3600) / 60
    let rest = total % 60
    return hours > 0 ? String(format: "%d:%02d:%02d", hours, minutes, rest) : String(format: "%d:%02d", minutes, rest)
}

private struct StreamingHistoryStreamSettingsReportView: View {
    let stream: StreamingHistoryStream

    private func dropsText(_ drops: Int) -> String {
        guard drops > 0 else {
            return String(localized: "None")
        }
        let offline = Duration.seconds((stream.offlineSeconds ?? 0).rounded())
            .formatted(.units(allowed: [.hours, .minutes, .seconds], width: .abbreviated))
        return String(localized: "\(drops), offline \(offline)")
    }

    var body: some View {
        if stream.drops != nil {
            Section {
                TextValueView(name: "Peak viewers",
                              value: stream.peakViewers.map { String($0) } ?? String(localized: "Not known"))
                TextValueView(name: "Connection drops", value: dropsText(stream.drops ?? 0))
                if let videoId = stream.videoId, let url = URL(string: "https://youtu.be/\(videoId)") {
                    Link(destination: url) {
                        Label("Open on YouTube", systemImage: "play.rectangle")
                    }
                }
            } header: {
                Text("Broadcast")
            }
            if let moments = stream.moments, !moments.isEmpty {
                Section {
                    ForEach(moments.indices, id: \.self) { index in
                        HStack {
                            Text(formatOffset(moments[index].offset))
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                            Text(moments[index].title)
                        }
                    }
                } header: {
                    Text("Moments")
                }
            }
        }
    }
}

private struct StreamingHistoryStreamSettingsDeviceHealthView: View {
    let stream: StreamingHistoryStream

    var body: some View {
        Section {
            HStack {
                Text("Highest thermal state")
                Spacer()
                Image(systemName: "flame")
                    .padding(.horizontal, 4)
                    .padding(.vertical, 2)
                    .foregroundStyle(stream.highestThermalState!.toProcessInfo().color())
                    .background(.black)
                    .cornerRadius(3)
                    .overlay(
                        RoundedRectangle(cornerRadius: 3)
                            .stroke(.secondary)
                    )
            }
            TextValueView(
                name: "Lowest battery percentage",
                value: stream.lowestBatteryPercentageString()
            )
        } header: {
            Text("Device health")
        }
    }
}

private struct StreamingHistoryStreamSettingsSettingsView: View {
    let stream: StreamingHistoryStream

    var body: some View {
        Section {
            TextValueView(name: "Name", value: stream.settings.name)
            TextValueView(name: "Resolution", value: stream.settings.resolutionString())
            TextValueView(name: "FPS", value: "\(stream.settings.fps)")
            TextValueView(name: "Protocol", value: stream.settings.protocolString())
            TextValueView(name: "Codec", value: stream.settings.codecString())
            TextValueView(name: "Bitrate", value: stream.settings.bitrateString())
            TextValueView(name: "Audio codec", value: stream.settings.audioCodecString())
            TextValueView(name: "Audio bitrate", value: stream.settings.audioBitrateString())
        } header: {
            Text("Settings")
        }
    }
}

struct StreamingHistoryStreamSettingsView: View {
    let stream: StreamingHistoryStream

    var body: some View {
        Form {
            StreamingHistoryStreamSettingsGeneralView(stream: stream)
            StreamingHistoryStreamSettingsReportView(stream: stream)
            StreamingHistoryStreamSettingsDeviceHealthView(stream: stream)
            StreamingHistoryStreamSettingsSettingsView(stream: stream)
        }
        .navigationTitle("Stream summary")
    }
}
