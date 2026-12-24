import SwiftUI

private struct StatusPillStateView: View {
    let isLive: Bool
    let isRecording: Bool

    var body: some View {
        Text(isLive ? String(localized: "Live") : isRecording ? String(localized: "Rec") : String(localized: "Ready"))
            .font(.footnote.weight(.semibold))
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 9)
            .padding(.vertical, 3)
            .background(Capsule().fill(isLive || isRecording ? Color.red : Color.white.opacity(0.18)))
    }
}

struct TallStatusPillView: View {
    @ObservedObject var model: Model
    @ObservedObject var streamOverlay: StreamOverlay
    @ObservedObject var uptime: StreamUptimeProvider
    @ObservedObject var bitrate: Bitrate
    @ObservedObject var status: StatusTopLeft
    @ObservedObject var stream: SettingsStream

    private func toggle() {
        streamOverlay.showingStatusDetails.toggle()
        if streamOverlay.showingStatusDetails, !model.database.verboseStatuses {
            model.toggleVerboseStatuses()
        }
    }

    var body: some View {
        Button {
            toggle()
        } label: {
            HStack(spacing: 10) {
                StatusPillStateView(isLive: model.isLive, isRecording: model.isRecording)
                if model.isLive {
                    if !uptime.uptime.isEmpty {
                        Text(uptime.uptime)
                            .monospacedDigit()
                    }
                    if !bitrate.speedMbpsOneDecimal.isEmpty {
                        Text("\(bitrate.speedMbpsOneDecimal) Mbps")
                            .monospacedDigit()
                            .foregroundStyle(bitrate.statusColor)
                    }
                    if !status.numberOfViewersCompact.isEmpty {
                        Label(status.numberOfViewersCompact, systemImage: "eye")
                            .labelStyle(.titleAndIcon)
                    }
                } else {
                    Text(status.youTubeVideoTitle ?? stream.name)
                        .lineLimit(1)
                }
                Image(systemName: streamOverlay.showingStatusDetails ? "chevron.up" : "chevron.down")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.secondary)
            }
            .font(.subheadline)
            .lineLimit(1)
            .foregroundStyle(.white)
            .padding(.leading, 6)
            .padding(.trailing, 12)
            .padding(.vertical, 6)
            .background(Capsule().fill(workspaceSurfaceColor))
            .frame(maxWidth: 420, alignment: .leading)
        }
        .buttonStyle(.plain)
        .environment(\.colorScheme, .dark)
    }
}
