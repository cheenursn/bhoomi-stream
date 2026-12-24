import Foundation

private let lowBatteryLevel = 0.2
private let lowStorageBytes: Int64 = 2_000_000_000

func makeDeviceWarnings(active: Bool,
                        batteryLevel: Double,
                        charging: Bool,
                        thermalState: ProcessInfo.ThermalState,
                        recording: Bool,
                        freeBytes: Int64?) -> [WatchProtocolDeviceWarning]
{
    guard active else {
        return []
    }
    var warnings: [WatchProtocolDeviceWarning] = []
    if batteryLevel >= 0, batteryLevel <= lowBatteryLevel, !charging {
        warnings.append(.lowBattery)
    }
    if thermalState == .serious || thermalState == .critical {
        warnings.append(.hot)
    }
    if recording, let freeBytes, freeBytes < lowStorageBytes {
        warnings.append(.lowStorage)
    }
    return warnings
}

func freeStorageBytes() -> Int64? {
    let values = try? URL(fileURLWithPath: NSHomeDirectory())
        .resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
    return values?.volumeAvailableCapacityForImportantUsage
}

extension Model {
    func updateDeviceWarnings() {
        let warnings = makeDeviceWarnings(active: isLive || isRecording,
                                          batteryLevel: battery.level,
                                          charging: isBatteryCharging(),
                                          thermalState: statusOther.thermalState,
                                          recording: isRecording,
                                          freeBytes: isRecording ? freeStorageBytes() : nil)
        guard warnings != deviceWarnings else {
            return
        }
        logger.info("device-warning: \(warnings.map(\.rawValue))")
        deviceWarnings = warnings
        sendStateToWatch(force: true)
    }
}
