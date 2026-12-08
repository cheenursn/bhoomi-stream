import SwiftUI

private enum WatchPage: String {
    case preview
    case control
    case sloka
    case chat
    case scoreboard
}

struct WatchMainView: View {
    @EnvironmentObject var model: WatchModel
    @AppStorage("page") private var page: WatchPage = .preview

    var body: some View {
        TabView(selection: $page) {
            PreviewView(preview: model.preview)
                .tag(WatchPage.preview)
            ControlView()
                .tag(WatchPage.control)
            if !model.viaRemoteControl {
                SlokaView(control: model.control)
                    .tag(WatchPage.sloka)
                ChatView(chatSettings: model.settings.chat, chat: model.chat)
                    .tag(WatchPage.chat)
            }
            if model.scoreboardType != nil, !model.viaRemoteControl {
                ScoreboardView()
                    .tag(WatchPage.scoreboard)
            }
        }
        .onAppear {
            model.setup()
        }
    }
}
