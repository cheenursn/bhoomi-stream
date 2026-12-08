import SwiftUI

private struct SlokaPickerView: View {
    let model: WatchModel
    @ObservedObject var control: Control
    @Environment(\.dismiss) var dismiss

    var body: some View {
        List(control.state.slokas) { sloka in
            Button {
                model.sendAction(.selectSloka(slokaId: sloka.id))
                dismiss()
            } label: {
                HStack {
                    Text(sloka.name)
                    Spacer()
                    if sloka.id == control.state.sloka?.id {
                        Image(systemName: "checkmark")
                    }
                }
            }
        }
    }
}

private struct SlokaControlsView: View {
    let model: WatchModel
    let sloka: WatchProtocolSloka

    private func button(_ image: String, _ label: LocalizedStringKey, action: WatchProtocolAction) -> some View {
        Button {
            model.sendAction(action)
        } label: {
            Image(systemName: image)
                .font(.title3)
                .frame(maxWidth: .infinity, minHeight: 34)
        }
        .accessibilityLabel(label)
    }

    var body: some View {
        HStack(spacing: 4) {
            if sloka.shown {
                button("chevron.left", "Previous", action: sloka.previousAction())
                    .disabled(sloka.verse == 0)
                button("eye.slash", "Hide", action: .hideSloka)
                button(sloka.isLastVerse() ? "checkmark" : "chevron.right",
                       sloka.isLastVerse() ? "Finish" : "Next",
                       action: sloka.nextAction())
                    .tint(.orange)
            } else {
                Button {
                    model.sendAction(.showSlokaVerse(slokaId: sloka.id, verse: sloka.verse))
                } label: {
                    Label("Show", systemImage: "eye")
                }
                .tint(.orange)
            }
        }
        .buttonStyle(.borderedProminent)
    }
}

struct SlokaView: View {
    @EnvironmentObject var model: WatchModel
    @ObservedObject var control: Control
    @State private var presentingPicker = false

    private func header(_ sloka: WatchProtocolSloka) -> some View {
        Button {
            presentingPicker = true
        } label: {
            HStack {
                Text(sloka.name)
                    .lineLimit(1)
                Spacer()
                Text("\(sloka.verse + 1) of \(sloka.count)")
                    .monospacedDigit()
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .buttonStyle(.plain)
    }

    var body: some View {
        VStack(spacing: 4) {
            PhoneUnreachableView(control: control)
            if let sloka = control.state.sloka {
                header(sloka)
                ScrollView {
                    Text(sloka.text)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .foregroundStyle(sloka.shown ? .primary : .secondary)
                }
                .id(sloka.verse)
                SlokaControlsView(model: model, sloka: sloka)
            } else {
                Text("Add a sloka on your phone, in Overlays.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 6)
        .sheet(isPresented: $presentingPicker) {
            SlokaPickerView(model: model, control: control)
        }
    }
}
