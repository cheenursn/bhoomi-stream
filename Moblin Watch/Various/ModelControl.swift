import Foundation
import WatchConnectivity
import WatchKit

extension WatchModel {
    func handleState(_ data: Any) throws {
        guard let data = data as? Data else {
            return
        }
        let state = try JSONDecoder().decode(WatchProtocolState.self, from: data)
        playNetworkHaptic(old: control.state.network, new: state.network)
        playDeviceHaptic(old: control.state.device ?? [], new: state.device ?? [])
        if state != control.state {
            control.state = state
        }
        setPhoneReachable(true)
    }

    private func playNetworkHaptic(old: WatchProtocolNetwork?, new: WatchProtocolNetwork?) {
        guard old != new else {
            return
        }
        if new == nil {
            WKInterfaceDevice.current().play(.success)
        } else {
            WKInterfaceDevice.current().play(.retry)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                WKInterfaceDevice.current().play(.retry)
            }
        }
    }

    private func playDeviceHaptic(old: [WatchProtocolDeviceWarning], new: [WatchProtocolDeviceWarning]) {
        guard new.contains(where: { !old.contains($0) }) else {
            return
        }
        WKInterfaceDevice.current().play(.notification)
    }

    func setPhoneReachable(_ reachable: Bool) {
        if control.phoneReachable != reachable {
            control.phoneReachable = reachable
        }
    }

    func sendAction(_ action: WatchProtocolAction) {
        guard let data = try? JSONEncoder().encode(action) else {
            return
        }
        WKInterfaceDevice.current().play(.click)
        let message = WatchMessageFromWatch.pack(type: .action, data: data)
        WCSession.default.sendMessage(message, replyHandler: nil) { @Sendable _ in
            DispatchQueue.main.async {
                WKInterfaceDevice.current().play(.failure)
                self.setPhoneReachable(false)
            }
        }
    }
}
