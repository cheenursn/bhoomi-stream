import Foundation

#if DEBUG
extension Model {
    func showDebugLaunchPanel() {
        let panels: [String: ShowingPanel] = [
            "settings": .settings,
            "bitrate": .bitrate,
            "mic": .mic,
            "streamSwitcher": .streamSwitcher,
            "overlays": .overlays,
            "luts": .luts,
            "obs": .obs,
            "sceneWidgets": .sceneWidgets,
            "store": .store,
            "chat": .chat,
            "djiDevices": .djiDevices,
            "goPro": .goPro,
            "connectionPriorities": .connectionPriorities,
            "autoSceneSwitcher": .autoSceneSwitcher,
            "live": .live,
            "macros": .macros,
        ]
        guard let name = ProcessInfo.processInfo.environment["BHOOMI_SHOW_PANEL"], let panel = panels[name] else {
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            self.toggleShowingPanel(type: nil, panel: panel)
        }
    }
}
#endif
