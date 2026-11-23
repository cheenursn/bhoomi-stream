import SwiftUI

struct YouTubeBroadcastActionsView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var status: StatusTopLeft

    var body: some View {
        if model.isLive {
            HStack(spacing: 10) {
                MakePublicButtonView(status: status)
                StartBroadcastButtonView(status: status)
            }
        }
    }
}
