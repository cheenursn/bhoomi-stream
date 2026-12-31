import SwiftUI

private let startRadiusFraction = 0.45
private let endRadiusFraction = 0.5

struct ChatInfo: View {
    let message: String

    var body: some View {
        VStack {
            Spacer()
            HStack {
                HStack {
                    Text(message)
                        .bold()
                        .foregroundStyle(.white)
                }
                .padding(.vertical, 5)
                .padding(.horizontal, 10)
                .background(.black.opacity(0.8))
                .cornerRadius(10)
                Spacer()
            }
        }
        .allowsHitTesting(false)
    }
}

struct ChatOverlayView: View {
    let model: Model
    @ObservedObject var chatSettings: SettingsChat
    let chat: ChatProvider
    let chatActivityFeed: ChatProvider
    @ObservedObject var orientation: Orientation
    @ObservedObject var quickButtons: SettingsQuickButtons
    @ObservedObject var show: Show
    let fullSize: Bool

    var body: some View {
        if orientation.isPortrait {
            VStack {
                StreamOverlayChatView(
                    model: model,
                    database: model.database,
                    chatSettings: chatSettings,
                    chat: chat,
                    chatActivityFeed: chatActivityFeed,
                    fullSize: fullSize
                )
                if !fullSize {
                    if !show.chatPhone {
                        Rectangle()
                            .foregroundStyle(.clear)
                            .frame(height: 85)
                            .allowsHitTesting(false)
                    }
                } else {
                    Divider()
                        .background(.gray)
                        .allowsHitTesting(false)
                    Rectangle()
                        .foregroundStyle(.clear)
                        .frame(height: controlBarWidthDefault)
                        .allowsHitTesting(false)
                }
            }
        } else {
            HStack(spacing: 0) {
                VStack {
                    HStack(spacing: 0) {
                        GeometryReader { metrics in
                            StreamOverlayChatView(
                                model: model,
                                database: model.database,
                                chatSettings: chatSettings,
                                chat: chat,
                                chatActivityFeed: chatActivityFeed,
                                fullSize: fullSize
                            )
                            .frame(width: metrics.size.width * 0.95)
                        }
                    }
                    if !fullSize, !show.chatPhone {
                        Rectangle()
                            .foregroundStyle(.clear)
                            .frame(height: chatSettings.bottomPoints)
                            .allowsHitTesting(false)
                    }
                }
                if fullSize {
                    Divider()
                        .background(.gray)
                        .allowsHitTesting(false)
                    Rectangle()
                        .foregroundStyle(.clear)
                        .frame(width: controlBarWidth(quickButtons: quickButtons))
                        .allowsHitTesting(false)
                }
            }
        }
    }
}

private struct FrontTorchView: View {
    @ObservedObject var orientation: Orientation

    var body: some View {
        if orientation.isPortrait {
            VStack(spacing: 0) {
                Rectangle()
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                Rectangle()
                    .fill(
                        EllipticalGradient(
                            gradient: .init(colors: [.clear, .white]),
                            startRadiusFraction: startRadiusFraction,
                            endRadiusFraction: endRadiusFraction
                        )
                    )
                    .aspectRatio(1, contentMode: .fill)
                Rectangle()
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .ignoresSafeArea()
        } else {
            HStack(spacing: 0) {
                Rectangle()
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                Rectangle()
                    .fill(
                        EllipticalGradient(
                            gradient: .init(colors: [.clear, .white]),
                            startRadiusFraction: startRadiusFraction,
                            endRadiusFraction: endRadiusFraction
                        )
                    )
                    .aspectRatio(1, contentMode: .fill)
                Rectangle()
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .ignoresSafeArea()
        }
    }
}

struct StreamOverlayView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var streamOverlay: StreamOverlay
    @ObservedObject var chatSettings: SettingsChat
    @ObservedObject var orientation: Orientation
    let width: CGFloat

    private func compact() -> Bool {
        isCompactLandscape(orientation: orientation)
    }

    private func narrow() -> Bool {
        compact() && width < 300
    }

    private func leadingPadding() -> CGFloat {
        if UIDevice.current.userInterfaceIdiom == .pad || orientation.isPortrait {
            15
        } else {
            0
        }
    }

    var body: some View {
        ZStack {
            if streamOverlay.isTorchOn, streamOverlay.isFrontCameraSelected {
                FrontTorchView(orientation: orientation)
            }
            ZStack {
                if model.showingPanel != .chat {
                    ChatOverlayView(model: model,
                                    chatSettings: chatSettings,
                                    chat: model.chat,
                                    chatActivityFeed: model.chatActivityFeed,
                                    orientation: orientation,
                                    quickButtons: model.database.quickButtonsGeneral,
                                    show: model.show,
                                    fullSize: false)
                        .opacity(chatSettings.enabled ? 1 : 0)
                        .allowsHitTesting(chatSettings.enabled)
                    BannersView(model: model, banners: model.banners)
                        .frame(maxWidth: orientation.isPortrait ? .infinity : 400)
                }
                if orientation.unfoldedPosture != .tallCameraTop, !narrow() {
                    HStack {
                        if orientation.unfoldedPosture?.fillsHeightAlignedLeft != true {
                            Spacer()
                        }
                        VStack(alignment: .leading, spacing: 10) {
                            if orientation.unfoldedPosture?.fillsHeightAlignedLeft == true {
                                Spacer()
                                LeftCaptureButtonsView(model: model, quickButtons: model.quickButtons)
                            }
                            RightOverlayBottomView(database: model.database,
                                                   show: model.database.show,
                                                   streamOverlay: model.streamOverlay,
                                                   zoom: model.zoom,
                                                   width: width,
                                                   compact: compact())
                                .padding(.bottom, compact() ? 50 : 0)
                        }
                            .fixedSize(horizontal: orientation.unfoldedPosture?.fillsHeightAlignedLeft == true,
                                       vertical: false)
                            .padding(orientation.unfoldedPosture?.fillsHeightAlignedLeft == true ? .leading : .trailing)
                        if orientation.unfoldedPosture?.fillsHeightAlignedLeft == true {
                            Spacer()
                        }
                    }
                }
                if orientation.unfoldedPosture != .tallCameraTop {
                    VStack {
                        Spacer()
                        YouTubeBroadcastActionsView(status: model.statusTopLeft)
                            .padding(.bottom, compact() ? 58 : 12)
                    }
                    .frame(maxWidth: .infinity)
                }
                if compact(), !narrow() {
                    VStack {
                        Spacer()
                        CompactLandscapeBarView(model: model,
                                                database: model.database,
                                                show: model.database.show,
                                                zoom: model.zoom)
                    }
                }
                if orientation.unfoldedPosture == .tallCameraTop {
                    TallVideoControlsView(model: model,
                                          database: model.database,
                                          show: model.database.show,
                                          streamOverlay: streamOverlay,
                                          zoom: model.zoom)
                }
                if !compact() || width >= 450 {
                    HStack {
                        if orientation.unfoldedPosture == .tallCameraTop {
                            Spacer()
                        }
                        VerticalZoomSliderView(model: model, zoom: model.zoom)
                            .padding(.horizontal, 12)
                        if orientation.unfoldedPosture != .tallCameraTop {
                            Spacer()
                        }
                    }
                    .frame(maxHeight: .infinity)
                }
                if compact() {
                    HStack {
                        VStack(alignment: .leading, spacing: 6) {
                            TallStatusPillView(model: model,
                                               streamOverlay: streamOverlay,
                                               uptime: model.streamUptime,
                                               bitrate: model.bitrate,
                                               status: model.statusTopLeft,
                                               stream: model.stream)
                            if streamOverlay.showingStatusDetails {
                                LeftOverlayView(model: model, database: model.database)
                            } else {
                                Spacer()
                            }
                        }
                        .padding(.leading, 8)
                        Spacer(minLength: 8)
                        if !narrow() {
                            RightOverlayTopView(model: model, database: model.database)
                                .padding(.trailing)
                                .layoutPriority(1)
                        }
                    }
                } else if orientation.unfoldedPosture != .tallCameraTop || streamOverlay.showingStatusDetails {
                    HStack {
                        LeftOverlayView(model: model, database: model.database)
                            .padding(.leading, leadingPadding())
                        Spacer()
                    }
                }
                if !compact() {
                    HStack {
                        Spacer()
                        RightOverlayTopView(model: model, database: model.database)
                            .padding(.trailing)
                    }
                }
                HStack {
                    StreamOverlayDebugView(debugOverlay: model.debugOverlay)
                        .padding(.leading, leadingPadding())
                    Spacer()
                }
                .allowsHitTesting(false)
            }
            .padding(.top)
        }
    }
}
