import Foundation
import WatchConnectivity
import WatchKit

extension WatchModel {
    func handleState(_ data: Any) throws {
        guard let data = data as? Data else {
            return
        }
        let state = try JSONDecoder().decode(WatchProtocolState.self, from: data)
        if state != control.state {
            control.state = state
        }
        setPhoneReachable(true)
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
