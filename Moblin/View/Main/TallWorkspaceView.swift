import SwiftUI

private struct WorkspaceTab: Identifiable {
    let panel: ShowingPanel
    let title: String
    let image: String

    var id: String {
        title
    }
}

private let workspaceTabs: [WorkspaceTab] = [
    .init(panel: .none, title: String(localized: "Controls"), image: "square.grid.2x2"),
    .init(panel: .overlays, title: String(localized: "Overlays"), image: "square.3.layers.3d"),
    .init(panel: .chat, title: String(localized: "Chat"), image: "message"),
    .init(panel: .mic, title: String(localized: "Mic"), image: "music.mic"),
    .init(panel: .streamSwitcher, title: String(localized: "Streams"), image: "dot.radiowaves.left.and.right"),
    .init(panel: .bitrate, title: String(localized: "Bitrate"), image: "speedometer"),
    .init(panel: .settings, title: String(localized: "Settings"), image: "gearshape"),
]

private func isWorkspaceTab(_ panel: ShowingPanel) -> Bool {
    workspaceTabs.contains { $0.panel == panel }
}

private struct WorkspaceTabsView: View {
    let model: Model
    let showingPanel: ShowingPanel

    private func select(_ panel: ShowingPanel) {
        guard panel != showingPanel else {
            return
        }
        model.toggleShowingPanel(type: nil, panel: panel)
        model.updateLutsButtonState()
        model.updateAutoSceneSwitcherButtonState()
    }

    private func chip(title: String, image: String, selected: Bool) -> some View {
        VStack(spacing: 3) {
            Image(systemName: image)
                .font(.system(size: 17))
                .frame(height: 20)
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 2)
        .padding(.vertical, 6)
        .foregroundStyle(selected ? workspaceOnAccentColor : .white.opacity(0.75))
        .background(RoundedRectangle(cornerRadius: 13).fill(selected ? workspaceAccentColor : Color.clear))
        .contentShape(Rectangle())
    }

    var body: some View {
        HStack(spacing: 2) {
            ForEach(workspaceTabs) { tab in
                Button {
                    select(tab.panel)
                } label: {
                    chip(title: tab.title,
                         image: tab.image,
                         selected: tab.panel == (isWorkspaceTab(showingPanel) ? showingPanel : .none))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(RoundedRectangle(cornerRadius: 17).fill(workspaceSurfaceColor))
        .padding(.horizontal, 12)
    }
}

private struct WorkspaceControlsView: View {
    let model: Model
    @Binding var group: QuickButtonGroup

    var body: some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 8) {
                TiledQuickButtonGroupsView(model: model,
                                           quickButtons: model.quickButtons,
                                           quickButtonsSettings: model.database.quickButtonsGeneral,
                                           selected: $group)
                    .padding(.horizontal, 12)
            }
            .padding(.vertical, 4)
            .controlBarDoubleTapArea(model: model)
        }
        .scrollIndicators(.hidden)
    }
}

private struct WorkspaceDockButtonView: View {
    let image: String
    var tint: Color = .white
    let action: () -> Void

    var body: some View {
        Button {
            action()
        } label: {
            Image(systemName: image)
                .font(.system(size: 19))
                .foregroundStyle(tint)
                .frame(width: 46, height: 46)
                .background(Circle().fill(workspaceSurfaceColor))
        }
        .buttonStyle(.plain)
    }
}

private struct WorkspaceZoomPresetView: View {
    @ObservedObject var preset: SettingsZoomPreset
    let selected: Bool

    var body: some View {
        Text(preset.name)
            .font(.subheadline.weight(.medium))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .frame(width: 48, height: 38)
            .foregroundStyle(selected ? workspaceOnAccentColor : .white)
            .background(RoundedRectangle(cornerRadius: 19).fill(selected ? workspaceAccentColor : Color.clear))
            .contentShape(Rectangle())
    }
}

private struct WorkspaceZoomPresetsView: View {
    let model: Model
    @ObservedObject var zoom: Zoom

    var body: some View {
        let front = model.cameraPosition == .front
        let presets = front ? zoom.frontZoomPresets : zoom.backZoomPresets
        let selectedId = front ? zoom.frontPresetId : zoom.backPresetId
        HStack(spacing: 2) {
            ForEach(presets) { preset in
                Button {
                    model.setZoomPreset(id: preset.id)
                } label: {
                    WorkspaceZoomPresetView(preset: preset, selected: preset.id == selectedId)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(Capsule().fill(workspaceSurfaceColor))
    }
}

private struct WorkspaceDockView: View {
    let model: Model
    @ObservedObject var audio: AudioProvider
    @ObservedObject var show: SettingsShow
    @ObservedObject var zoom: Zoom

    var body: some View {
        HStack(spacing: 10) {
            WorkspaceDockButtonView(image: audio.muted ? "microphone.slash" : "microphone",
                                    tint: audio.muted ? .red : .white)
            {
                let muted = !audio.muted
                model.toggleMute()
                model.setQuickButton(type: .mute, isOn: muted)
            }
            WorkspaceDockButtonView(image: "gearshape") {
                model.toggleShowingPanel(type: nil, panel: .settings)
            }
            if show.zoomPresets, zoom.hasZoom {
                WorkspaceZoomPresetsView(model: model, zoom: zoom)
            }
            Spacer(minLength: 0)
            StreamButton(show: model.show)
                .scaleEffect(1.15)
                .padding(.trailing, 8)
        }
        .padding(.horizontal, 14)
        .padding(.top, 8)
        .padding(.bottom, 6)
    }
}

struct TallWorkspaceView: View {
    @ObservedObject var model: Model
    @State private var group: QuickButtonGroup = .capture

    var body: some View {
        VStack(spacing: 8) {
            WorkspaceTabsView(model: model, showingPanel: model.showingPanel)
                .padding(.top, 10)
            if model.showingPanel == .none {
                WorkspaceControlsView(model: model, group: $group)
            } else {
                if !isWorkspaceTab(model.showingPanel) {
                    WorkspaceBackBarView(parent: group.title()) {
                        model.toggleShowingPanel(type: nil, panel: .none)
                        model.updateLutsButtonState()
                        model.updateAutoSceneSwitcherButtonState()
                    }
                }
                MenuView()
                    .overlay {
                        if !isWorkspaceTab(model.showingPanel) {
                            workspaceBackgroundColor
                                .blendMode(.plusLighter)
                                .allowsHitTesting(false)
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 18))
                    .padding(.horizontal, 8)
            }
            WorkspaceDockView(model: model,
                              audio: model.audio,
                              show: model.database.show,
                              zoom: model.zoom)
        }
        .background(workspaceBackgroundColor)
        .environment(\.colorScheme, .dark)
        .tint(workspaceAccentColor)
        .controlBarFilter(model: model)
    }
}
