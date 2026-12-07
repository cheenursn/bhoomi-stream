import Foundation
@testable import Moblin
import Testing

struct RecordingGrowthCase: CustomTestStringConvertible {
    let testDescription: String
    let sizes: [UInt64]
    let expected: [RecordingGrowth]
}

struct RecordingSpaceCase: CustomTestStringConvertible {
    let testDescription: String
    let available: [UInt64]
    let seconds: Double
    let expected: [RecordingSpace]
}

struct RecordingBitrateCase: CustomTestStringConvertible {
    let videoBitrate: UInt32
    let streamBitrate: UInt32
    let expected: UInt32

    var testDescription: String {
        "\(videoBitrate) for stream \(streamBitrate)"
    }
}

private func makeRecording(videoBitrate: UInt32) -> SettingsStreamRecording {
    let recording = SettingsStreamRecording()
    recording.videoBitrate = videoBitrate
    recording.audioBitrate = 128_000
    return recording
}

struct ModelBackupRecordingSuite {
    @Test(arguments: [
        RecordingGrowthCase(testDescription: "growing", sizes: [0, 10, 20, 30], expected: [.ok, .ok, .ok, .ok]),
        RecordingGrowthCase(testDescription: "one missed check", sizes: [10, 10, 20], expected: [.ok, .ok, .ok]),
        RecordingGrowthCase(testDescription: "stalled", sizes: [10, 10, 10, 10], expected: [.ok, .ok, .restart, .ok]),
    ])
    func growth(_ testCase: RecordingGrowthCase) {
        var health = RecordingHealth()
        #expect(testCase.sizes.map { health.updateGrowth(size: $0) } == testCase.expected)
    }

    @Test
    func givesUpAfterThreeRestarts() {
        var health = RecordingHealth()
        let results = (0 ..< 4).map { _ in
            health.fileChanged()
            return (0 ..< 3).map { _ in health.updateGrowth(size: 0) }.last
        }
        #expect(results == [.restart, .restart, .restart, .giveUp])
    }

    @Test(arguments: [
        RecordingSpaceCase(testDescription: "plenty", available: [50_000_000_000], seconds: 100, expected: [.ok]),
        RecordingSpaceCase(testDescription: "warns once per level",
                           available: [2_200_000_000, 2_190_000_000, 1_300_000_000, 1_290_000_000],
                           seconds: 100,
                           expected: [.low(minutes: 20), .ok, .low(minutes: 5), .ok]),
        RecordingSpaceCase(testDescription: "full", available: [999_999_999], seconds: 100, expected: [.full]),
        RecordingSpaceCase(testDescription: "low before rate is known",
                           available: [1_900_000_000],
                           seconds: 10,
                           expected: [.low(minutes: nil)]),
    ])
    func space(_ testCase: RecordingSpaceCase) {
        var health = RecordingHealth()
        #expect(testCase.available.map {
            health.updateSpace(available: $0, size: 100_000_000, seconds: testCase.seconds)
        } == testCase.expected)
    }

    @Test(arguments: [
        RecordingBitrateCase(videoBitrate: 8_000_000, streamBitrate: 6_000_000, expected: 8_128_000),
        RecordingBitrateCase(videoBitrate: 0, streamBitrate: 6_000_000, expected: 12_128_000),
        RecordingBitrateCase(videoBitrate: 0, streamBitrate: 2_000_000, expected: 10_128_000),
    ])
    func bitrate(_ testCase: RecordingBitrateCase) {
        #expect(estimatedRecordingBitrate(recording: makeRecording(videoBitrate: testCase.videoBitrate),
                                          streamBitrate: testCase.streamBitrate) == testCase.expected)
    }
}
