import AVFoundation

final class AudioLimiter {
    private var envelope: Float = 1.0

    func process(sampleBuffer: CMSampleBuffer, gain: Float, channelGains: [Float]) -> CMSampleBuffer? {
        guard let format = sampleBuffer.formatDescription?.audioStreamBasicDescription else {
            return sampleBuffer.withGain(gain)
        }
        let channels = max(Int(format.mChannelsPerFrame), 1)
        let gains = (0 ..< channels).map { channels == 2 ? gain * channelGains[$0] : gain }
        guard gains.contains(where: { $0 != 1.0 }) else {
            envelope = 1.0
            return sampleBuffer
        }
        let interleaved = format.mFormatFlags & kAudioFormatFlagIsNonInterleaved == 0
        let release = Float(1 - exp(-1 / (0.2 * max(format.mSampleRate, 1))))
        var envelope = envelope
        defer {
            self.envelope = envelope
        }
        return sampleBuffer.foreachAudioSample(float32: { samples, count in
            let frames = count / channels
            for frame in 0 ..< frames {
                var peak: Float = 0.0
                for channel in 0 ..< channels {
                    let index = interleaved ? frame * channels + channel : channel * frames + frame
                    samples[index] *= gains[channel]
                    peak = max(peak, abs(samples[index]))
                }
                envelope = nextAudioLimiterEnvelope(envelope: envelope,
                                                    peak: peak,
                                                    threshold: 0.89,
                                                    release: release)
                for channel in 0 ..< channels {
                    let index = interleaved ? frame * channels + channel : channel * frames + frame
                    samples[index] *= envelope
                }
            }
        }, int16: { samples, count in
            let frames = count / channels
            for frame in 0 ..< frames {
                var peak: Float = 0.0
                for channel in 0 ..< channels {
                    let index = interleaved ? frame * channels + channel : channel * frames + frame
                    peak = max(peak, abs(Float(samples[index]) * gains[channel]))
                }
                envelope = nextAudioLimiterEnvelope(envelope: envelope,
                                                    peak: peak,
                                                    threshold: 29163,
                                                    release: release)
                for channel in 0 ..< channels {
                    let index = interleaved ? frame * channels + channel : channel * frames + frame
                    samples[index] = Int16(clamping: Int32(Float(samples[index]) * gains[channel] * envelope))
                }
            }
        })
    }
}

func nextAudioLimiterEnvelope(envelope: Float, peak: Float, threshold: Float, release: Float) -> Float {
    if peak * envelope > threshold {
        return threshold / peak
    }
    return envelope + (1 - envelope) * release
}
