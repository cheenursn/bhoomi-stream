import Foundation

let recordingReservedBytes: UInt64 = 1_000_000_000
private let lowSpaceBytes: UInt64 = 2_000_000_000
private let lowSpaceMinutes = [30, 10]
private let minimumMeasureSeconds = 30.0
private let stalledChecks = 2
private let maximumRestarts = 3
private let minimumAutoBitrate: UInt32 = 10_000_000

enum RecordingGrowth: Equatable {
    case ok
    case restart
    case giveUp
}

enum RecordingSpace: Equatable {
    case ok
    case low(minutes: Int?)
    case full
}

struct RecordingHealth {
    private var lastSize: UInt64?
    private var unchangedChecks = 0
    private var restarts = 0
    private var warnedMinutes = Int.max

    mutating func fileChanged() {
        lastSize = nil
        unchangedChecks = 0
    }

    mutating func updateGrowth(size: UInt64) -> RecordingGrowth {
        defer {
            lastSize = size
        }
        guard let lastSize else {
            return .ok
        }
        guard size == lastSize else {
            unchangedChecks = 0
            restarts = 0
            return .ok
        }
        unchangedChecks += 1
        guard unchangedChecks == stalledChecks else {
            return .ok
        }
        restarts += 1
        return restarts > maximumRestarts ? .giveUp : .restart
    }

    mutating func updateSpace(available: UInt64, size: UInt64, seconds: Double) -> RecordingSpace {
        guard available >= recordingReservedBytes else {
            return .full
        }
        let minutes = recordingMinutesLeft(available: available, size: size, seconds: seconds)
        let threshold: Int? = if let minutes {
            lowSpaceMinutes.last { minutes < $0 }
        } else {
            available < lowSpaceBytes ? lowSpaceMinutes.first : nil
        }
        guard let threshold, threshold < warnedMinutes else {
            return .ok
        }
        warnedMinutes = threshold
        return .low(minutes: minutes)
    }
}

func recordingMinutesLeft(available: UInt64, size: UInt64, seconds: Double) -> Int? {
    guard seconds >= minimumMeasureSeconds, size > 0 else {
        return nil
    }
    let usable = Double(available) - Double(recordingReservedBytes)
    return Int(max(usable, 0) / (Double(size) / seconds) / 60)
}

func estimatedRecordingBitrate(recording: SettingsStreamRecording, streamBitrate: UInt32) -> UInt32 {
    let videoBitrate = recording.videoBitrate != 0
        ? recording.videoBitrate
        : max(streamBitrate * 2, minimumAutoBitrate)
    return videoBitrate + recording.audioBitrate
}

extension Model {
    func startBackupRecordingIfNeeded() {
        guard stream.recording.autoStartRecording, !isRecording else {
            return
        }
        startRecording()
    }

    func continueRecordingInNewFileIfNeeded() {
        guard isRecording, currentRecording != nil else {
            return
        }
        currentRecording = recordingsStorage.createRecording(recording: stream.recording.clone())
        recordingHealth.fileChanged()
        streamSession?.recordingStarted(url: currentRecording?.url())
        if currentRecording == nil {
            setIsRecording(value: false)
            makeErrorToast(title: String(localized: "Recording stopped"),
                           subTitle: String(localized: "Is the disk connected?"))
        }
    }

    func updateRecordingHealth() {
        guard isRecording, let currentRecording, let url = currentRecording.url() else {
            return
        }
        let size = url.fileSize
        if let available = getAvailableDiskSpace(url: url.deletingLastPathComponent()) {
            let seconds = Date().timeIntervalSince(currentRecording.startTime)
            switch recordingHealth.updateSpace(available: available, size: size, seconds: seconds) {
            case .ok:
                break
            case let .low(minutes):
                makeLowSpaceToast(minutes: minutes)
            case .full:
                stopRecording(toastTitle: String(localized: "‼️ Low on disk. Stopping recording. ‼️"),
                              toastSubTitle: String(localized: "Please delete recordings and other big files"))
                return
            }
        }
        switch recordingHealth.updateGrowth(size: size) {
        case .ok:
            break
        case .restart:
            logger.info("recording: Nothing written lately, restarting in a new file")
            restartRecorder(oldUrl: url, oldSize: size)
        case .giveUp:
            logger.info("recording: Nothing written after restarts")
            makeErrorToast(title: String(localized: "Recording isn't being saved"),
                           subTitle: String(localized: "The live stream is not affected."))
        }
    }

    private func makeLowSpaceToast(minutes: Int?) {
        let title = if let minutes {
            String(localized: "⚠️ About \(minutes) minutes of recording left ⚠️")
        } else {
            String(localized: "⚠️ Low on disk ⚠️")
        }
        makeToast(title: title, subTitle: String(localized: "Please delete recordings and other big files"))
    }

    private func restartRecorder(oldUrl: URL, oldSize: UInt64) {
        stopRecorderIfNeeded(forceStop: true)
        continueRecordingInNewFileIfNeeded()
        startRecorderIfNeeded()
        if oldSize == 0 {
            oldUrl.remove()
        }
        if isRecording {
            makeToast(title: String(localized: "Recording restarted in a new file"))
        }
    }
}
