import SwiftUI

@MainActor
final class OuterScreen {
    var visible = false
}

@MainActor
func isOuterScreenSession(_ session: UISceneSession) -> Bool {
    #if targetEnvironment(macCatalyst)
    false
    #else
    if #available(iOS 27.1, *) {
        session.role == .windowCameraCaptureAccessory
    } else {
        false
    }
    #endif
}

@MainActor
func isOuterScreenSupported() -> Bool {
    #if targetEnvironment(macCatalyst)
    false
    #else
    if #available(iOS 27.1, *) {
        isUnfoldedInnerDisplay()
    } else {
        false
    }
    #endif
}

extension Model {
    func outerScreenDrawable() -> PreviewView? {
        outerScreen.visible ? outerScreenPreviewView : nil
    }

    func setOuterScreenVisible(_ visible: Bool) {
        logger.info("outer-screen: Visible \(visible), device orientation \(UIDevice.current.orientation.rawValue)")
        outerScreen.visible = visible
        if visible {
            updateUnfoldedPosture()
        } else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                self.updateUnfoldedPosture()
            }
        }
        guard let processor = media?.getProcessor() else {
            return
        }
        let drawable = outerScreenDrawable()
        processorControlQueue.async {
            processor.setOuterScreenDrawable(drawable: drawable)
        }
    }
}
