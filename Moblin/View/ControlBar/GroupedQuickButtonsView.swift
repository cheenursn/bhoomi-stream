import SwiftUI

enum QuickButtonGroup: Int, CaseIterable {
    case capture = 1
    case cameraAndSound
    case scenesAndOverlays
    case effects
    case chat
    case connectionAndDevices
    case screen

    init(type: SettingsQuickButtonType) {
        switch type {
        case .stream, .record, .snapshot, .photoShoot, .previewStream, .instantReplay, .replay,
             .streamMarker, .live:
            self = .capture
        case .mic, .mute, .torch, .gimbalTracking, .cameraMan, .cameraLevel, .grid, .fourThree,
             .portrait, .image:
            self = .cameraAndSound
        case .sceneEditor, .overlays, .widgets, .localOverlays, .browser, .interactiveBrowserWidgets,
             .reloadBrowserWidgets, .draw, .poll, .macros, .autoSceneSwitcher:
            self = .scenesAndOverlays
        case .luts, .beauty, .moblinInMouth, .twin, .triple, .sepia, .grayScale, .pixellate, .crt, .movie,
             .sparkle, .glasses, .blurText, .blurFaces, .whirlpool, .pinch, .privacy:
            self = .effects
        case .chat, .interactiveChat, .predefinedMessages, .moderation, .pauseTts, .skipCurrentTts:
            self = .chat
        case .blackScreen, .lockScreen:
            self = .screen
        default:
            self = .connectionAndDevices
        }
    }

    func title() -> String {
        switch self {
        case .capture:
            String(localized: "Capture")
        case .cameraAndSound:
            String(localized: "Camera and sound")
        case .scenesAndOverlays:
            String(localized: "Scenes and overlays")
        case .effects:
            String(localized: "Effects")
        case .chat:
            String(localized: "Chat")
        case .connectionAndDevices:
            String(localized: "Connection and devices")
        case .screen:
            String(localized: "Screen")
        }
    }

    func image() -> String {
        switch self {
        case .capture:
            "camera.aperture"
        case .cameraAndSound:
            "video"
        case .scenesAndOverlays:
            "square.3.layers.3d"
        case .effects:
            "sparkles"
        case .chat:
            "message"
        case .connectionAndDevices:
            "antenna.radiowaves.left.and.right"
        case .screen:
            "iphone"
        }
    }

    static let left: [QuickButtonGroup] = [.capture]
    static let right: [QuickButtonGroup] = [.cameraAndSound, .scenesAndOverlays, .effects]
    static let more: [QuickButtonGroup] = [.chat, .connectionAndDevices, .screen]
}

@MainActor
private func allQuickButtons(_ quickButtons: QuickButtons) -> [SettingsQuickButton] {
    quickButtons.pairs.flatMap { page in
        page.reversed().flatMap { pair in
            [pair.first] + (pair.second.map { [$0] } ?? [])
        }
    }
}

@MainActor
private func buttons(_ quickButtons: QuickButtons, in group: QuickButtonGroup) -> [SettingsQuickButton] {
    allQuickButtons(quickButtons).filter { QuickButtonGroup(type: $0.type) == group }
}

private struct QuickButtonsGridView: View {
    let model: Model
    @ObservedObject var quickButtons: QuickButtons
    @ObservedObject var quickButtonsSettings: SettingsQuickButtons
    let buttons: [SettingsQuickButton]
    let columns: Int

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.fixed(controlBarButtonSize + 6), spacing: 6),
                                 count: columns),
                  alignment: .leading,
                  spacing: 6)
        {
            ForEach(buttons) { button in
                QuickButtonsInnerView(
                    model: model,
                    quickButtons: quickButtons,
                    quickButtonsSettings: quickButtonsSettings,
                    orientation: model.orientation,
                    button: button,
                    size: controlBarButtonSize,
                    nameSize: controlBarQuickButtonNameSize,
                    nameWidth: controlBarButtonSize
                )
            }
        }
    }
}

private struct GroupSeparatorView: View {
    var body: some View {
        Rectangle()
            .fill(workspaceSurfaceColor)
            .frame(height: 1)
            .padding(.vertical, 8)
    }
}

private struct QuickButtonGroupsView: View {
    let model: Model
    @ObservedObject var quickButtons: QuickButtons
    @ObservedObject var quickButtonsSettings: SettingsQuickButtons
    let groups: [QuickButtonGroup]
    let columns: Int

    var body: some View {
        let nonEmpty = groups.filter { !buttons(quickButtons, in: $0).isEmpty }
        ForEach(Array(nonEmpty.enumerated()), id: \.element) { index, group in
            if index > 0 {
                GroupSeparatorView()
            }
            QuickButtonsGridView(model: model,
                                 quickButtons: quickButtons,
                                 quickButtonsSettings: quickButtonsSettings,
                                 buttons: buttons(quickButtons, in: group),
                                 columns: columns)
        }
    }
}

struct LeftCaptureButtonsView: View {
    let model: Model
    @ObservedObject var quickButtons: QuickButtons

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            QuickButtonGroupsView(model: model,
                                  quickButtons: quickButtons,
                                  quickButtonsSettings: model.database.quickButtonsGeneral,
                                  groups: QuickButtonGroup.left,
                                  columns: 3)
        }
    }
}

private struct MoreButtonView: View {
    @Binding var showingMore: Bool

    var body: some View {
        Button {
            showingMore.toggle()
        } label: {
            VStack(spacing: 2) {
                Image(systemName: showingMore ? "chevron.up" : "ellipsis")
                    .frame(width: controlBarButtonSize, height: controlBarButtonSize)
                    .background(RoundedRectangle(cornerRadius: controlBarButtonSize * 0.3).fill(workspaceSurfaceColor))
                    .foregroundStyle(.white)
                Text(showingMore ? "Less" : "More")
                    .font(.system(size: controlBarQuickButtonNameSize))
                    .foregroundStyle(.white)
            }
        }
        .buttonStyle(.plain)
    }
}

struct RightGroupedQuickButtonsView: View {
    let model: Model
    @ObservedObject var quickButtons: QuickButtons
    @ObservedObject var quickButtonsSettings: SettingsQuickButtons
    let columns: Int
    var groups: [QuickButtonGroup] = QuickButtonGroup.right
    @State private var showingMore = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            QuickButtonGroupsView(model: model,
                                  quickButtons: quickButtons,
                                  quickButtonsSettings: quickButtonsSettings,
                                  groups: groups,
                                  columns: columns)
            GroupSeparatorView()
            MoreButtonView(showingMore: $showingMore)
            if showingMore {
                GroupSeparatorView()
                QuickButtonGroupsView(model: model,
                                      quickButtons: quickButtons,
                                      quickButtonsSettings: quickButtonsSettings,
                                      groups: QuickButtonGroup.more,
                                      columns: columns)
            }
        }
    }
}

struct TiledQuickButtonGroupsView: View {
    let model: Model
    @ObservedObject var quickButtons: QuickButtons
    @ObservedObject var quickButtonsSettings: SettingsQuickButtons
    @Binding var selected: QuickButtonGroup

    private func groupTile(_ group: QuickButtonGroup, isSelected: Bool) -> some View {
        Button {
            selected = group
        } label: {
            VStack(spacing: 4) {
                Image(systemName: group.image())
                    .font(.system(size: 17))
                Text(group.title())
                    .font(.system(size: 11, weight: .medium))
                    .multilineTextAlignment(.center)
                    .lineLimit(2, reservesSpace: true)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 4)
            .padding(.vertical, 8)
            .foregroundStyle(isSelected ? workspaceOnAccentColor : .white)
            .background(RoundedRectangle(cornerRadius: 14)
                .fill(isSelected ? workspaceAccentColor : workspaceSurfaceColor))
        }
        .buttonStyle(.plain)
    }

    var body: some View {
        let groups = QuickButtonGroup.allCases.filter { !buttons(quickButtons, in: $0).isEmpty }
        let shown = groups.contains(selected) ? selected : groups.first
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 6) {
                ForEach(groups, id: \.self) { group in
                    groupTile(group, isSelected: group == shown)
                }
            }
            if let shown {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 72), spacing: 8, alignment: .top)],
                          alignment: .leading,
                          spacing: 10)
                {
                    ForEach(buttons(quickButtons, in: shown)) { button in
                        QuickButtonsInnerView(
                            model: model,
                            quickButtons: quickButtons,
                            quickButtonsSettings: quickButtonsSettings,
                            orientation: model.orientation,
                            button: button,
                            size: 56,
                            nameSize: 12,
                            nameWidth: 72
                        )
                    }
                }
            }
        }
        .environment(\.quickButtonTile, true)
    }
}
