import Foundation
@testable import Moblin
import Testing
import UIKit

struct BatteryCase: CustomTestStringConvertible {
    let level: Float
    let state: UIDevice.BatteryState
    let expected: PreflightStatus

    var testDescription: String {
        "\(level) \(state.rawValue)"
    }
}

struct ThermalCase: CustomTestStringConvertible {
    let state: ProcessInfo.ThermalState
    let expected: PreflightStatus

    var testDescription: String {
        "\(state.rawValue)"
    }
}

struct StorageCase: CustomTestStringConvertible {
    let freeBytes: UInt64?
    let bitrate: UInt32
    var backup = true
    let expected: PreflightStatus

    var testDescription: String {
        "\(freeBytes ?? 0) bytes at \(bitrate) backup \(backup)"
    }
}

struct UploadCase: CustomTestStringConvertible {
    let bitsPerSecond: Double?
    let bitrate: UInt32
    let expected: PreflightStatus

    var testDescription: String {
        "\(bitsPerSecond ?? -1) for \(bitrate)"
    }
}

struct NetworkCase: CustomTestStringConvertible {
    let satisfied: Bool
    let constrained: Bool
    let expected: PreflightStatus

    var testDescription: String {
        "satisfied \(satisfied) constrained \(constrained)"
    }
}

struct ServerCase: CustomTestStringConvertible {
    let url: String
    let host: String?
    let port: UInt16?

    var testDescription: String {
        url
    }
}

struct OverallCase: CustomTestStringConvertible {
    let statuses: [PreflightStatus]
    let expected: PreflightStatus

    var testDescription: String {
        statuses.map { "\($0)" }.joined(separator: ",")
    }
}

struct ModelPreflightSuite {
    @Test(arguments: [
        BatteryCase(level: 0.1, state: .charging, expected: .ok),
        BatteryCase(level: 1, state: .full, expected: .ok),
        BatteryCase(level: 0.8, state: .unplugged, expected: .ok),
        BatteryCase(level: 0.4, state: .unplugged, expected: .warning),
        BatteryCase(level: 0.1, state: .unplugged, expected: .failed),
        BatteryCase(level: -1, state: .unknown, expected: .skipped),
    ])
    func battery(_ testCase: BatteryCase) {
        #expect(preflightBattery(level: testCase.level, state: testCase.state).status == testCase.expected)
    }

    @Test(arguments: [
        ThermalCase(state: .nominal, expected: .ok),
        ThermalCase(state: .fair, expected: .ok),
        ThermalCase(state: .serious, expected: .warning),
        ThermalCase(state: .critical, expected: .failed),
    ])
    func temperature(_ testCase: ThermalCase) {
        #expect(preflightTemperature(testCase.state).status == testCase.expected)
    }

    @Test(arguments: [
        StorageCase(freeBytes: 50_000_000_000, bitrate: 6_000_000, expected: .ok),
        StorageCase(freeBytes: 4_000_000_000, bitrate: 6_000_000, expected: .warning),
        StorageCase(freeBytes: 1_000_000_000, bitrate: 6_000_000, expected: .failed),
        StorageCase(freeBytes: nil, bitrate: 6_000_000, expected: .skipped),
        StorageCase(freeBytes: 50_000_000_000, bitrate: 6_000_000, backup: false, expected: .skipped),
    ])
    func storage(_ testCase: StorageCase) {
        #expect(preflightStorage(freeBytes: testCase.freeBytes,
                                 bitrate: testCase.bitrate,
                                 backup: testCase.backup).status == testCase.expected)
    }

    @Test(arguments: [
        UploadCase(bitsPerSecond: 20_000_000, bitrate: 6_000_000, expected: .ok),
        UploadCase(bitsPerSecond: 7_000_000, bitrate: 6_000_000, expected: .warning),
        UploadCase(bitsPerSecond: 4_000_000, bitrate: 6_000_000, expected: .failed),
        UploadCase(bitsPerSecond: nil, bitrate: 6_000_000, expected: .warning),
    ])
    func upload(_ testCase: UploadCase) {
        #expect(preflightUpload(bitsPerSecond: testCase.bitsPerSecond, timedOut: false, bitrate: testCase.bitrate)
            .status == testCase.expected)
    }

    @Test(arguments: [
        NetworkCase(satisfied: true, constrained: false, expected: .ok),
        NetworkCase(satisfied: true, constrained: true, expected: .warning),
        NetworkCase(satisfied: false, constrained: false, expected: .failed),
    ])
    func network(_ testCase: NetworkCase) {
        #expect(preflightNetwork(satisfied: testCase.satisfied, constrained: testCase.constrained, interface: "Wi-Fi")
            .status == testCase.expected)
    }

    @Test(arguments: [
        ServerCase(url: "rtmps://a.rtmps.youtube.com/live2/key", host: "a.rtmps.youtube.com", port: 443),
        ServerCase(url: "rtmp://a.rtmp.youtube.com/live2/key", host: "a.rtmp.youtube.com", port: 1935),
        ServerCase(url: "rtmp://example.com:2000/app/key", host: "example.com", port: 2000),
        ServerCase(url: "srt://example.com:9000", host: nil, port: nil),
        ServerCase(url: "", host: nil, port: nil),
    ])
    func serverAddress(_ testCase: ServerCase) {
        #expect(preflightServerAddress(url: testCase.url)?.host == testCase.host)
        #expect(preflightServerAddress(url: testCase.url)?.port == testCase.port)
    }

    @Test(arguments: [
        OverallCase(statuses: [.ok, .skipped], expected: .skipped),
        OverallCase(statuses: [.ok, .checking, .warning], expected: .warning),
        OverallCase(statuses: [.ok, .checking], expected: .checking),
        OverallCase(statuses: [.warning, .failed, .ok], expected: .failed),
    ])
    func overall(_ testCase: OverallCase) {
        #expect(preflightOverall(testCase.statuses.map { PreflightResult(status: $0, detail: "") })
            == testCase.expected)
    }
}
