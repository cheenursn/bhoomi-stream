import SwiftUI

private let barWidthPerDb: Float = 1.0
private let barHeight: CGFloat = 5
private let bigBarScale: CGFloat = 2.5

private struct AudioLevelBarView: View {
    let level: Float
    let scale: CGFloat
    let height: CGFloat

    private func clippingBar() -> CGFloat? {
        guard level > clippingThresholdDb else {
            return nil
        }
        let db = -zeroThresholdDb
        return CGFloat(db * barWidthPerDb) * scale
    }

    private func redBar() -> CGFloat? {
        guard level > redThresholdDb else {
            return nil
        }
        let db = level - redThresholdDb
        return CGFloat(db * barWidthPerDb) * scale
    }

    private func yellowBar() -> CGFloat? {
        guard level > yellowThresholdDb else {
            return nil
        }
        let db = min(level - yellowThresholdDb, redThresholdDb - yellowThresholdDb)
        return CGFloat(db * barWidthPerDb) * scale
    }

    private func greenBar() -> CGFloat? {
        guard level > zeroThresholdDb else {
            return nil
        }
        let db = min(level - zeroThresholdDb, yellowThresholdDb - zeroThresholdDb)
        return CGFloat(db * barWidthPerDb) * scale
    }

    var body: some View {
        HStack(spacing: 0) {
            if let width = clippingBar() {
                Rectangle()
                    .frame(width: width, height: height)
                    .foregroundStyle(.red)
            } else {
                if let width = redBar() {
                    Rectangle()
                        .frame(width: width, height: height)
                        .foregroundStyle(.red)
                }
                if let width = yellowBar() {
                    Rectangle()
                        .frame(width: width, height: height)
                        .foregroundStyle(.yellow)
                }
                if let width = greenBar() {
                    Rectangle()
                        .frame(width: width, height: height)
                        .foregroundStyle(.green)
                }
            }
        }
        .frame(width: CGFloat(-zeroThresholdDb * barWidthPerDb) * scale,
               height: height,
               alignment: .trailing)
        .overlay(Rectangle().stroke(Color.white.opacity(0.8), lineWidth: 1))
    }
}

private struct AudioBarView: View {
    @ObservedObject var audio: AudioProvider
    @ObservedObject var level: AudioLevel
    var big: Bool = false

    var body: some View {
        let scale = big ? bigBarScale : 1.0
        if audio.muted {
            Text("Muted")
                .foregroundStyle(.white)
        } else if level.channelLevels.count == 2 {
            VStack(spacing: 1) {
                AudioLevelBarView(level: level.channelLevels[0], scale: scale, height: 4 * scale)
                AudioLevelBarView(level: level.channelLevels[1], scale: scale, height: 4 * scale)
            }
            .padding(1)
        } else {
            AudioLevelBarView(level: level.level, scale: scale, height: barHeight * scale)
                .padding(.vertical, 3)
                .padding(.horizontal, 1)
        }
    }
}

private struct ChannelsView: View {
    @ObservedObject var audio: AudioProvider

    var body: some View {
        if audio.numberOfChannels != 1 {
            Text(formatAudioLevelChannels(channels: audio.numberOfChannels))
                .foregroundStyle(.white)
        }
    }
}

private struct SampleRateView: View {
    @ObservedObject var audio: AudioProvider

    var body: some View {
        if audio.sampleRate != 48000 {
            Text(formatAudioLevelSampleRate(sampleRate: audio.sampleRate))
                .foregroundStyle(.white)
        }
    }
}

struct AudioLevelView: View {
    let model: Model
    var big: Bool = false

    var body: some View {
        HStack(spacing: 1) {
            HStack(spacing: 1) {
                AudioBarView(audio: model.audio, level: model.audio.level, big: big)
                ChannelsView(audio: model.audio)
                SampleRateView(audio: model.audio)
            }
            .padding(.horizontal, 2)
            .background(backgroundColor)
            .cornerRadius(5)
            .font(smallFont)
            Image(systemName: "waveform")
                .frame(width: 17, height: 17)
                .font(smallFont)
                .padding(.horizontal, 2)
                .foregroundStyle(.white)
                .background(backgroundColor)
                .cornerRadius(5)
        }
        .padding(0)
    }
}

struct CompactAudioBarView: View {
    @ObservedObject var audio: AudioProvider
    @ObservedObject var level: AudioLevel

    var body: some View {
        if audio.muted {
            CompactAudioLevelIconView(
                name: "microphone.slash",
                foregroundColor: .white,
                backgroundColor: backgroundColor
            )
        } else {
            let (foregroundColor, backgroundColor) = compactAudioLevelColors(level: level.level)
            CompactAudioLevelIconView(
                name: "waveform",
                foregroundColor: foregroundColor,
                backgroundColor: backgroundColor
            )
        }
    }
}
