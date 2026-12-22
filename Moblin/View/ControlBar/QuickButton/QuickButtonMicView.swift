import Foundation
import SwiftUI

private struct QuickButtonMicMicView: View {
    let model: Model
    @ObservedObject var mic: SettingsMicsMic
    @ObservedObject var modelMic: Mic

    var body: some View {
        HStack {
            DraggableItemPrefixView()
            Image(systemName: mic.connected ? "cable.connector" : "cable.connector.slash")
            Text(mic.name)
                .lineLimit(1)
            Spacer()
            Image(systemName: "checkmark")
                .foregroundStyle(mic == modelMic.current ? .blue : .clear)
                .bold()
        }
        .contentShape(Rectangle())
        .onTapGesture {
            if mic.connected {
                model.manualSelectMicById(id: mic.id)
            }
        }
    }
}

private struct QuickButtonMicOrderView: View {
    let model: Model
    @ObservedObject var mics: SettingsMics
    @ObservedObject var modelMic: Mic

    var body: some View {
        Form {
            Section {
                List {
                    ForEach(mics.mics) { mic in
                        QuickButtonMicMicView(model: model, mic: mic, modelMic: modelMic)
                            .deleteDisabled(mic == modelMic.current)
                            .contextMenuDeleteButton(disabled: mic == modelMic.current) {
                                mics.mics.removeAll { $0.id == mic.id }
                            }
                    }
                    .onDelete { offsets in
                        mics.mics.remove(atOffsets: offsets)
                    }
                    .onMove { froms, to in
                        mics.mics.move(fromOffsets: froms, toOffset: to)
                    }
                }
            } footer: {
                VStack(alignment: .leading) {
                    Text("Highest priority mic at the top of the list.")
                    Text("")
                    SwipeLeftToDeleteHelpView(kind: String(localized: "a mic"))
                }
            }
        }
        .navigationTitle("Mic order")
    }
}

private struct QuickButtonMicCardRowView: View {
    let model: Model
    @ObservedObject var mic: SettingsMicsMic
    @ObservedObject var modelMic: Mic

    var body: some View {
        let selected = mic == modelMic.current
        Button {
            if mic.connected {
                model.manualSelectMicById(id: mic.id)
            }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: mic.connected ? "microphone" : "microphone.slash")
                    .frame(width: 24)
                Text(mic.name)
                    .font(.subheadline.weight(selected ? .semibold : .regular))
                    .lineLimit(1)
                Spacer(minLength: 0)
                if selected {
                    Image(systemName: "checkmark")
                        .font(.subheadline.weight(.bold))
                } else if !mic.connected {
                    Text("Not connected")
                        .font(.caption)
                }
            }
            .foregroundStyle(selected ? workspaceOnAccentColor : mic.connected ? .white : .secondary)
            .padding(.horizontal, 12)
            .padding(.vertical, 11)
            .background(RoundedRectangle(cornerRadius: 12)
                .fill(selected ? workspaceAccentColor : workspaceSurfaceLowColor))
        }
        .buttonStyle(.plain)
    }
}

private struct QuickButtonMicGainRowView: View {
    let model: Model
    let title: String
    @Binding var gainDb: Float
    let range: ClosedRange<Float>

    var body: some View {
        HStack(spacing: 10) {
            Text(title)
                .font(.subheadline)
                .frame(width: 80, alignment: .leading)
            Slider(value: $gainDb, in: range, step: 1.0) { editing in
                if !editing {
                    model.storeSettings()
                }
            }
            .onChange(of: gainDb) { _ in
                model.updateAudioGain()
            }
            Text("\(formatOneDecimal(gainDb)) dB")
                .font(.subheadline.monospacedDigit())
                .frame(width: 66, alignment: .trailing)
        }
        .foregroundStyle(.white)
    }
}

private struct QuickButtonMicVolumeView: View {
    let model: Model
    @ObservedObject var audio: SettingsAudio
    @ObservedObject var provider: AudioProvider

    var body: some View {
        WorkspaceCardView(title: String(localized: "Volume boost")) {
            if provider.numberOfChannels == 2 {
                QuickButtonMicGainRowView(model: model,
                                          title: String(localized: "Both"),
                                          gainDb: $audio.gainDb,
                                          range: 0.0 ... 24.0)
                QuickButtonMicGainRowView(model: model,
                                          title: String(localized: "Channel 1"),
                                          gainDb: $audio.channel1GainDb,
                                          range: -12.0 ... 12.0)
                QuickButtonMicGainRowView(model: model,
                                          title: String(localized: "Channel 2"),
                                          gainDb: $audio.channel2GainDb,
                                          range: -12.0 ... 12.0)
            } else {
                QuickButtonMicGainRowView(model: model,
                                          title: String(localized: "Boost"),
                                          gainDb: $audio.gainDb,
                                          range: 0.0 ... 24.0)
            }
            HStack(spacing: 10) {
                Text("Level")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(width: 80, alignment: .leading)
                AudioLevelView(model: model, big: true)
                Spacer(minLength: 0)
            }
            Text("Raises the recording and the stream. Loud moments are held just below the top.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }
}

struct QuickButtonMicView: View {
    let model: Model
    @ObservedObject var mics: SettingsMics
    @ObservedObject var modelMic: Mic

    var body: some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 12) {
                QuickButtonMicVolumeView(model: model, audio: model.database.audio, provider: model.audio)
                WorkspaceCardView(title: String(localized: "Microphone")) {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 260), spacing: 8)], spacing: 8) {
                        ForEach(mics.mics) { mic in
                            QuickButtonMicCardRowView(model: model, mic: mic, modelMic: modelMic)
                        }
                    }
                }
                NavigationLink {
                    QuickButtonMicOrderView(model: model, mics: mics, modelMic: modelMic)
                        .workspaceBack(parent: String(localized: "Mic"), title: String(localized: "Mic order"))
                } label: {
                    WorkspacePillLabelView(title: String(localized: "Reorder or remove mics"),
                                           image: "arrow.up.arrow.down",
                                           fullWidth: false)
                }
                .buttonStyle(.plain)
            }
            .padding(12)
        }
        .scrollIndicators(.hidden)
        .workspacePanel()
        .navigationTitle("Mic")
    }
}
