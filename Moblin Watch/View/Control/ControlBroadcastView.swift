import SwiftUI

struct NetworkWarningView: View {
    @ObservedObject var control: Control

    var body: some View {
        switch control.state.network {
        case .weak:
            Label("Weak network", systemImage: "wifi.exclamationmark")
                .font(.caption.bold())
                .foregroundStyle(.black)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Capsule().fill(.yellow))
        case .reconnecting:
            Label("Reconnecting", systemImage: "arrow.triangle.2.circlepath")
                .font(.caption.bold())
                .foregroundStyle(.white)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Capsule().fill(.red))
        case nil:
            EmptyView()
        }
    }
}

private struct DeviceWarningView: View {
    let warning: WatchProtocolDeviceWarning

    var body: some View {
        switch warning {
        case .lowBattery:
            capsule("Phone battery low", "battery.25percent", .orange)
        case .hot:
            capsule("Phone hot", "flame.fill", .red)
        case .lowStorage:
            capsule("Phone storage low", "externaldrive.badge.exclamationmark", .orange)
        }
    }

    private func capsule(_ title: LocalizedStringKey, _ image: String, _ color: Color) -> some View {
        Label(title, systemImage: image)
            .font(.caption.bold())
            .foregroundStyle(.black)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Capsule().fill(color))
    }
}

struct PhoneWarningsView: View {
    @ObservedObject var control: Control

    var body: some View {
        VStack(spacing: 4) {
            NetworkWarningView(control: control)
            ForEach(control.state.device ?? [], id: \.self) {
                DeviceWarningView(warning: $0)
            }
        }
    }
}

struct PhoneUnreachableView: View {
    @ObservedObject var control: Control

    var body: some View {
        if !control.phoneReachable {
            Label("Phone not connected", systemImage: "iphone.slash")
                .font(.caption)
                .foregroundStyle(.orange)
        } else {
            PhoneWarningsView(control: control)
        }
    }
}

private struct GoLiveView: View {
    let model: WatchModel
    let state: WatchProtocolState
    @State private var presentingConfirm = false

    private func confirmTitle() -> String {
        if let title = state.scheduledTitle {
            String(localized: "Start the scheduled broadcast “\(title)”?")
        } else {
            String(localized: "Go live on \(state.streamName)?")
        }
    }

    var body: some View {
        if state.goingLive {
            ProgressView("Going live…")
        } else if !state.phoneAppOpen {
            Text("Open Bhoomi Stream on your phone to go live.")
                .font(.caption)
                .foregroundStyle(.secondary)
        } else {
            Button {
                presentingConfirm = true
            } label: {
                Text("Go live")
            }
            .tint(.red)
            .buttonStyle(.borderedProminent)
            .confirmationDialog(confirmTitle(), isPresented: $presentingConfirm, titleVisibility: .visible) {
                if let scheduledId = state.scheduledId {
                    Button("Start scheduled") {
                        model.sendAction(.goLive(scheduledId: scheduledId))
                    }
                    Button("New broadcast") {
                        model.sendAction(.goLive(scheduledId: nil))
                    }
                } else {
                    Button("Go live") {
                        model.sendAction(.goLive(scheduledId: nil))
                    }
                }
                Button("Cancel", role: .cancel) {}
            }
        }
    }
}

private struct StartBroadcastView: View {
    let model: WatchModel
    @State private var presentingConfirm = false

    var body: some View {
        Button {
            presentingConfirm = true
        } label: {
            Text("Start broadcast")
        }
        .tint(.green)
        .buttonStyle(.borderedProminent)
        .confirmationDialog("Go live to viewers now?", isPresented: $presentingConfirm, titleVisibility: .visible) {
            Button("Start broadcast") {
                model.sendAction(.startBroadcast)
            }
            Button("Cancel", role: .cancel) {}
        }
    }
}

private struct EndView: View {
    let model: WatchModel
    let state: WatchProtocolState
    @State private var presentingConfirm = false

    var body: some View {
        Button {
            presentingConfirm = true
        } label: {
            Text("End")
        }
        .tint(.red)
        .confirmationDialog("End the stream?", isPresented: $presentingConfirm, titleVisibility: .visible) {
            if state.youTubeBroadcast {
                Button("End broadcast", role: .destructive) {
                    model.sendAction(.endBroadcast)
                }
                Button("Disconnect, continue later") {
                    model.sendAction(.disconnect)
                }
            } else {
                Button("End", role: .destructive) {
                    model.sendAction(.disconnect)
                }
            }
            Button("Cancel", role: .cancel) {}
        }
    }
}

private struct ControlCreateStreamMarkersView: View {
    @EnvironmentObject var model: WatchModel
    @ObservedObject var control: Control

    var body: some View {
        Button {
            model.createStreamMarker()
        } label: {
            Text(control.state.moments > 0 ? "Mark moment (\(control.state.moments))" : "Mark moment")
        }
    }
}

struct ControlBroadcastView: View {
    let model: WatchModel
    @ObservedObject var control: Control

    var body: some View {
        let state = control.state
        if control.isLive {
            if state.canStartBroadcast {
                StartBroadcastView(model: model)
            }
            ControlCreateStreamMarkersView(control: control)
            Button {
                model.sendAction(.setPaused(!state.paused))
            } label: {
                Text(state.paused ? "Resume" : "Pause")
            }
            .tint(state.paused ? .green : nil)
            EndView(model: model, state: state)
        } else {
            GoLiveView(model: model, state: state)
        }
    }
}

struct ControlCameraView: View {
    let model: WatchModel
    @ObservedObject var control: Control

    var body: some View {
        Toggle(isOn: Binding(get: {
            control.state.torch
        }, set: { value in
            model.sendAction(.setTorch(value))
        })) {
            Text("Light")
        }
        Button {
            model.sendAction(.snapshot)
        } label: {
            Text("Snapshot")
        }
    }
}

struct ControlImageStepsView: View {
    let model: WatchModel
    @ObservedObject var control: Control

    var body: some View {
        let state = control.state
        if state.imageStepCount > 0 {
            Button {
                model.sendAction(state.nextImageStepAction())
            } label: {
                if let imageStep = state.imageStep {
                    Text("Next image (\(imageStep + 1) of \(state.imageStepCount))")
                } else {
                    Text("Show image")
                }
            }
            if state.imageStep != nil {
                Button {
                    model.sendAction(.hideImageSteps)
                } label: {
                    Text("Hide image")
                }
            }
        }
    }
}
