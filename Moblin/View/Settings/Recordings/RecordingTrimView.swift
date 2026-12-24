import AVKit
import SwiftUI

func formatRecordingPosition(_ seconds: Double) -> String {
    Duration.seconds(seconds.rounded()).formatted(.time(pattern: .hourMinuteSecond))
}

private final class RecordingPlayer: ObservableObject {
    let player: AVPlayer
    var end: Double = .infinity
    var cuts: [RecordingCut] = []
    private var observer: Any?

    init(file: URL) {
        player = AVPlayer(url: file)
        observer = player.addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.1, preferredTimescale: 600),
                                                  queue: .main)
        { [weak self] time in
            guard let self, player.rate != 0 else {
                return
            }
            if time.seconds >= end {
                player.pause()
            } else if let cut = cuts.first(where: { time.seconds >= $0.from && time.seconds < $0.to - 0.2 }) {
                player.seek(to: CMTime(seconds: min(cut.to, end), preferredTimescale: 600),
                            toleranceBefore: .zero,
                            toleranceAfter: .zero)
            }
        }
    }

    deinit {
        if let observer {
            player.removeTimeObserver(observer)
        }
    }

    func position() -> Double {
        let seconds = player.currentTime().seconds
        return seconds.isFinite ? seconds : 0
    }

    func seek(_ seconds: Double) {
        player.pause()
        player.seek(to: CMTime(seconds: seconds, preferredTimescale: 600),
                    toleranceBefore: .zero,
                    toleranceAfter: .zero)
    }

    func play(from seconds: Double) {
        player.seek(to: CMTime(seconds: seconds, preferredTimescale: 600),
                    toleranceBefore: .zero,
                    toleranceAfter: .zero)
        { _ in
            self.player.play()
        }
    }
}

private struct RecordingPlayerView: View {
    let player: AVPlayer

    var body: some View {
        VideoPlayer(player: player)
            .aspectRatio(16 / 9, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .listRowInsets(EdgeInsets())
    }
}

private struct RecordingCutView: View {
    @Binding var cut: RecordingCut
    let range: ClosedRange<Double>
    let position: () -> Double
    let onChanged: (Double) -> Void
    let onRemove: () -> Void

    var body: some View {
        Section {
            HStack {
                Text("Cut out")
                Spacer()
                Text("\(formatRecordingPosition(cut.from)) – \(formatRecordingPosition(cut.to))")
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            Button("Cut starts here") {
                cut.from = min(max(position(), range.lowerBound), cut.to - 1)
                onChanged(cut.from)
            }
            Button("Cut ends here") {
                cut.to = max(min(position(), range.upperBound), cut.from + 1)
                onChanged(cut.to)
            }
            Button("Remove this cut", role: .destructive) {
                onRemove()
            }
        }
    }
}

struct RecordingTrimView: View {
    let duration: Double
    @Binding var start: Double
    @Binding var end: Double
    @Binding var cuts: [RecordingCut]
    @StateObject private var recordingPlayer: RecordingPlayer

    init(file: URL,
         duration: Double,
         start: Binding<Double>,
         end: Binding<Double>,
         cuts: Binding<[RecordingCut]>)
    {
        self.duration = duration
        _start = start
        _end = end
        _cuts = cuts
        _recordingPlayer = StateObject(wrappedValue: RecordingPlayer(file: file))
    }

    private func setStart(_ value: Double) {
        start = min(max(value, 0), end - 1)
        recordingPlayer.seek(start)
    }

    private func setEnd(_ value: Double) {
        end = max(min(value, duration), start + 1)
        recordingPlayer.end = end
        recordingPlayer.seek(end)
    }

    var body: some View {
        Form {
            Section {
                RecordingPlayerView(player: recordingPlayer.player)
            } footer: {
                Text("Play or drag to a point in the video, then tap Start here or End here.")
            }
            Section {
                HStack {
                    Text("Start")
                    Spacer()
                    Text(formatRecordingPosition(start))
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
                Slider(value: Binding(get: { start }, set: { setStart($0) }), in: 0 ... duration)
                Button("Start here") {
                    setStart(recordingPlayer.position())
                }
            }
            Section {
                HStack {
                    Text("End")
                    Spacer()
                    Text(formatRecordingPosition(end))
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
                Slider(value: Binding(get: { end }, set: { setEnd($0) }), in: 0 ... duration)
                Button("End here") {
                    setEnd(recordingPlayer.position())
                }
            }
            ForEach($cuts) { $cut in
                RecordingCutView(cut: $cut, range: start ... end) {
                    recordingPlayer.position()
                } onChanged: { position in
                    recordingPlayer.cuts = cuts
                    recordingPlayer.seek(position)
                } onRemove: {
                    cuts.removeAll { $0.id == cut.id }
                    recordingPlayer.cuts = cuts
                }
            }
            Section {
                Button("Cut out a part from here") {
                    let from = min(max(recordingPlayer.position(), start), end - 1)
                    cuts.append(RecordingCut(from: from, to: min(from + 10, end)))
                    recordingPlayer.cuts = cuts
                }
            } footer: {
                Text("""
                Removes a part from the middle. Go to where the unwanted part begins and tap the button, \
                then go to where it ends and tap Cut ends here.
                """)
            }
            Section {
                HStack {
                    Text("Length after trimming")
                    Spacer()
                    Text(formatRecordingPosition(recordingKeptDuration(recordingKeptRanges(start: start,
                                                                                           end: end,
                                                                                           cuts: cuts))))
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
                Button("Play the trimmed part") {
                    recordingPlayer.play(from: start)
                }
                Button("Keep the whole recording") {
                    start = 0
                    end = duration
                    cuts = []
                    recordingPlayer.cuts = []
                    recordingPlayer.end = duration
                    recordingPlayer.seek(0)
                }
                .disabled(!isRecordingTrimmed(start: start, end: end, duration: duration, cuts: cuts))
            } footer: {
                Text("The recording on this phone is not changed. A trimmed copy is made when you upload.")
            }
        }
        .navigationTitle("Trim")
        .onAppear {
            recordingPlayer.end = end
            recordingPlayer.cuts = cuts
            recordingPlayer.seek(start)
        }
        .onDisappear {
            recordingPlayer.player.pause()
        }
    }
}

struct RecordingFramePickerView: View {
    let file: URL
    let range: ClosedRange<Double>
    let onPicked: (UIImage) -> Void
    @Environment(\.dismiss) var dismiss
    @StateObject private var recordingPlayer: RecordingPlayer
    @State private var position: Double
    @State private var picking = false

    init(file: URL, range: ClosedRange<Double>, onPicked: @escaping (UIImage) -> Void) {
        self.file = file
        self.range = range
        self.onPicked = onPicked
        _recordingPlayer = StateObject(wrappedValue: RecordingPlayer(file: file))
        _position = State(initialValue: range.lowerBound)
    }

    private func pick() {
        picking = true
        let seconds = recordingPlayer.position()
        recordingPlayer.player.pause()
        Task { @MainActor in
            if let image = await recordingFrame(file: file, at: seconds) {
                onPicked(image)
                dismiss()
            }
            picking = false
        }
    }

    var body: some View {
        Form {
            Section {
                RecordingPlayerView(player: recordingPlayer.player)
                Slider(value: $position, in: range)
                    .onChange(of: position) { position in
                        recordingPlayer.seek(position)
                    }
            } footer: {
                Text("Drag or play to the moment you want, then tap Use this frame.")
            }
            Section {
                Button {
                    pick()
                } label: {
                    HCenter {
                        if picking {
                            ProgressView()
                        } else {
                            Text("Use this frame")
                        }
                    }
                }
                .disabled(picking)
            }
        }
        .navigationTitle("Thumbnail frame")
        .onAppear {
            recordingPlayer.end = range.upperBound
            recordingPlayer.seek(range.lowerBound)
        }
        .onDisappear {
            recordingPlayer.player.pause()
        }
    }
}
