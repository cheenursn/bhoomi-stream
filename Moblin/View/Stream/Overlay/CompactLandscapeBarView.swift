import SwiftUI

@MainActor
func isCompactLandscape(orientation: Orientation) -> Bool {
    isPhone() && orientation.unfoldedPosture == nil && !orientation.isPortrait
}

private struct CompactSceneChipView: View {
    let model: Model
    @ObservedObject var scene: SettingsScene
    let selected: Bool

    private func isGold() -> Bool {
        scene.backgroundColor == defaultSegmentedPickerSelectedColor
    }

    private func fill() -> Color {
        if !selected {
            workspaceBackgroundColor.opacity(0.75)
        } else if isGold() {
            workspaceAccentColor
        } else {
            scene.backgroundColor.color()
        }
    }

    var body: some View {
        Text(scene.name)
            .font(.subheadline.weight(.medium))
            .lineLimit(1)
            .foregroundStyle(selected && isGold() ? workspaceOnAccentColor : .white)
            .padding(.horizontal, 14)
            .frame(height: segmentHeight)
            .background(Capsule().fill(fill()))
            .overlay(Capsule().stroke(pickerBorderColor))
            .contentShape(Capsule())
            .onTapGesture {
                model.selectScene(id: scene.id)
            }
            .onLongPressGesture {
                model.showSceneSettings(scene: scene)
            }
    }
}

private struct CompactScenesView: View {
    let model: Model
    @ObservedObject var sceneSelector: SceneSelector

    private func scrollToSelected(proxy: ScrollViewProxy) {
        let scenes = model.enabledScenes
        if sceneSelector.sceneIndex < scenes.count {
            proxy.scrollTo(scenes[sceneSelector.sceneIndex].id, anchor: .center)
        }
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: 6) {
                    ForEach(Array(model.enabledScenes.enumerated()), id: \.element.id) { index, scene in
                        CompactSceneChipView(model: model,
                                             scene: scene,
                                             selected: index == sceneSelector.sceneIndex)
                            .id(scene.id)
                    }
                }
                .padding(.horizontal, 1)
            }
            .scrollIndicators(.hidden)
            .onAppear {
                scrollToSelected(proxy: proxy)
            }
            .onChange(of: sceneSelector.sceneIndex) { _ in
                withAnimation {
                    scrollToSelected(proxy: proxy)
                }
            }
        }
    }
}

struct CompactLandscapeBarView: View {
    let model: Model
    @ObservedObject var database: Database
    @ObservedObject var show: SettingsShow
    @ObservedObject var zoom: Zoom

    var body: some View {
        if !model.showDrawOnStream, database.appMode == .streaming {
            HStack(spacing: 8) {
                if show.zoomPresets, zoom.hasZoom {
                    StreamOverlayRightZoomPresetSelctorView(model: model, zoom: zoom, width: 220)
                        .fixedSize()
                }
                CompactScenesView(model: model, sceneSelector: model.sceneSelector)
                    .padding(.bottom, 5)
            }
            .padding(.horizontal, 10)
        }
    }
}
