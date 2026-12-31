import SwiftUI

private struct BitratePresetView: View {
    @ObservedObject var preset: SettingsBitratePreset
    let selected: Bool
    let onSelected: () -> Void

    var body: some View {
        Button {
            onSelected()
        } label: {
            Text(formatBytesPerSecond(speed: Int64(preset.bitrate)))
                .font(.subheadline.weight(.medium))
                .monospacedDigit()
                .lineLimit(1)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .foregroundStyle(selected ? workspaceOnAccentColor : .white)
                .background(RoundedRectangle(cornerRadius: 12)
                    .fill(selected ? workspaceAccentColor : workspaceSurfaceColor))
        }
        .buttonStyle(.plain)
    }
}

struct QuickButtonBitrateView: View {
    let model: Model
    @ObservedObject var database: Database
    @ObservedObject var stream: SettingsStream

    var body: some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 12) {
                if stream !== fallbackStream {
                    WorkspaceCardView(title: String(localized: "Bitrate")) {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 8)], spacing: 8) {
                            ForEach(database.bitratePresets) { preset in
                                BitratePresetView(preset: preset, selected: preset.bitrate == stream.bitrate) {
                                    stream.bitrate = preset.bitrate
                                    model.setBitrate(bitrate: preset.bitrate)
                                }
                            }
                        }
                    }
                } else {
                    Text("Set up a stream to choose its bitrate.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                NavigationLink {
                    BitratePresetsSettingsView(database: model.database)
                        .workspaceBack(parent: String(localized: "Bitrate"), title: String(localized: "Bitrate presets"))
                } label: {
                    WorkspacePillLabelView(title: String(localized: "Bitrate presets"),
                                           image: "slider.horizontal.3",
                                           fullWidth: false)
                }
                .buttonStyle(.plain)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
        }
        .scrollIndicators(.hidden)
        .workspacePanel()
        .navigationTitle("Bitrate")
    }
}
