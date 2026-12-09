import Foundation

extension Model {
    func recordOnly(stream: SettingsStream, occasion: SettingsOccasion?) {
        guard !isLive, !isRecording else {
            return
        }
        if let occasion {
            applyOccasion(occasion)
        }
        guard switchToStream(stream) else {
            return
        }
        logger.info("record-only: Start on \(stream.name)")
        startRecording()
        if isRecording {
            makeToast(title: String(localized: "Recording without going live"),
                      subTitle: String(localized: "Stop it with the record button. Upload it later from Settings → Recordings."))
        }
    }
}
