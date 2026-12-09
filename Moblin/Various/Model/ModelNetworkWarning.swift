import Foundation

private let weakSeconds = 10.0

struct NetworkWarningTracker {
    private var weakSince: Date?

    mutating func update(connected: Bool,
                         everConnected: Bool,
                         speed: Int64,
                         targetBitrate: UInt32,
                         now: Date) -> WatchProtocolNetwork?
    {
        guard connected else {
            weakSince = nil
            return everConnected ? .reconnecting : nil
        }
        guard speed < Int64(targetBitrate / 5) else {
            weakSince = nil
            return nil
        }
        if weakSince == nil {
            weakSince = now
        }
        return now.timeIntervalSince(weakSince ?? now) >= weakSeconds ? .weak : nil
    }

    mutating func reset() {
        weakSince = nil
    }
}

extension Model {
    func updateNetworkWarning(speed: Int64) {
        let warning = networkWarningTracker.update(connected: streamState == .connected,
                                                   everConnected: streamSession?.everConnected ?? false,
                                                   speed: speed,
                                                   targetBitrate: stream.bitrate,
                                                   now: Date())
        setNetworkWarning(warning)
    }

    func clearNetworkWarning() {
        networkWarningTracker.reset()
        setNetworkWarning(nil)
    }

    private func setNetworkWarning(_ warning: WatchProtocolNetwork?) {
        guard warning != networkWarning else {
            return
        }
        logger.info("network-warning: \(warning?.rawValue ?? "cleared")")
        networkWarning = warning
        sendStateToWatch(force: true)
    }
}
