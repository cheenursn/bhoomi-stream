import SwiftUI

private struct OuterScreenPreviewView: UIViewRepresentable {
    let model: Model

    func makeUIView(context _: Context) -> SharedUiViewContainerView {
        SharedUiViewContainerView(sharedView: model.outerScreenPreviewView)
    }

    func updateUIView(_ uiView: SharedUiViewContainerView, context _: Context) {
        uiView.attachSharedView()
    }
}

private struct OuterScreenView: View {
    @ObservedObject var model: Model

    var body: some View {
        OuterScreenPreviewView(model: model)
            .ignoresSafeArea()
            .overlay(alignment: .top) {
                if model.isLive {
                    Text("LIVE")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(.red))
                        .padding()
                }
            }
            .background(.black)
            .persistentSystemOverlays(.hidden)
            .onAppear {
                model.setOuterScreenVisible(true)
            }
            .onDisappear {
                model.setOuterScreenVisible(false)
            }
    }
}

struct OuterScreenModifier: ViewModifier {
    let model: Model
    @ObservedObject var database: Database

    func body(content: Content) -> some View {
        #if targetEnvironment(macCatalyst)
        content
        #else
        if #available(iOS 27.1, *) {
            content.sceneAccessory {
                CameraCaptureAccessory(isEnabled: $database.outerScreenPreview) {
                    OuterScreenView(model: model)
                }
                .onAvailabilityChange { available in
                    logger.info("outer-screen: Available \(available)")
                }
            }
        } else {
            content
        }
        #endif
    }
}
