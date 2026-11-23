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
]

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
        Label(title, systemImage: image)
            .font(.subheadline.weight(.medium))
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .foregroundStyle(selected ? .black : .white)
            .background(Capsule().fill(selected ? Color.white : Color.white.opacity(0.12)))
    }

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(workspaceTabs) { tab in
                    Button {
                        select(tab.panel)
                    } label: {
                        chip(title: tab.title, image: tab.image, selected: tab.panel == showingPanel)
                    }
                    .buttonStyle(.plain)
                }
                if !workspaceTabs.contains(where: { $0.panel == showingPanel }) {
                    chip(title: showingPanel == .settings ? String(localized: "Settings") : String(localized: "More"),
                         image: showingPanel == .settings ? "gearshape" : "ellipsis",
                         selected: true)
                }
            }
            .padding(.horizontal, 12)
        }
        .scrollIndicators(.hidden)
    }
}

private struct WorkspaceScenesView: View {
    let model: Model
    @ObservedObject var sceneSelector: SceneSelector

    var body: some View {
        let scenes = model.enabledScenes
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(Array(scenes.enumerated()), id: \.element.id) { index, scene in
                    let selected = index == sceneSelector.sceneIndex
                    Button {
                        model.selectScene(id: scene.id)
                    } label: {
                        Text(scene.name)
                            .font(.subheadline.weight(selected ? .semibold : .regular))
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                            .foregroundStyle(.white)
                            .frame(width: 104, height: 52, alignment: .bottomLeading)
                            .padding(8)
                            .background(RoundedRectangle(cornerRadius: 14)
                                .fill(Color.white.opacity(selected ? 0.22 : 0.1)))
                            .overlay(RoundedRectangle(cornerRadius: 14)
                                .stroke(.white, lineWidth: selected ? 2 : 0))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 2)
        }
        .scrollIndicators(.hidden)
    }
}

private struct WorkspaceControlsView: View {
    let model: Model

    var body: some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 8) {
                WorkspaceScenesView(model: model, sceneSelector: model.sceneSelector)
                TiledQuickButtonGroupsView(model: model,
                                           quickButtons: model.quickButtons,
                                           quickButtonsSettings: model.database.quickButtonsGeneral)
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
                .background(Circle().fill(Color.white.opacity(0.12)))
        }
        .buttonStyle(.plain)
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
                StreamOverlayRightZoomPresetSelctorView(model: model, zoom: zoom, width: 160)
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

    var body: some View {
        VStack(spacing: 8) {
            WorkspaceTabsView(model: model, showingPanel: model.showingPanel)
                .padding(.top, 10)
            if model.showingPanel == .none {
                WorkspaceControlsView(model: model)
            } else {
                MenuView()
                    .clipShape(RoundedRectangle(cornerRadius: 18))
                    .padding(.horizontal, 8)
            }
            WorkspaceDockView(model: model,
                              audio: model.audio,
                              show: model.database.show,
                              zoom: model.zoom)
        }
        .background(.black)
        .environment(\.colorScheme, .dark)
        .controlBarFilter(model: model)
    }
}
