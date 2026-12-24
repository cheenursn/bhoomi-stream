import Foundation
@testable import Moblin
import Testing

struct DeviceWarningCase: CustomTestStringConvertible {
    let testDescription: String
    let active: Bool
    let batteryLevel: Double
    let charging: Bool
    let thermalState: ProcessInfo.ThermalState
    let recording: Bool
    let freeBytes: Int64?
    let expected: [WatchProtocolDeviceWarning]
}

struct ModelDeviceWarningSuite {
    @Test(arguments: [
        DeviceWarningCase(testDescription: "all fine",
                          active: true, batteryLevel: 0.8, charging: false, thermalState: .fair,
                          recording: true, freeBytes: 20_000_000_000, expected: []),
        DeviceWarningCase(testDescription: "low battery",
                          active: true, batteryLevel: 0.15, charging: false, thermalState: .nominal,
                          recording: false, freeBytes: nil, expected: [.lowBattery]),
        DeviceWarningCase(testDescription: "low battery while charging",
                          active: true, batteryLevel: 0.15, charging: true, thermalState: .nominal,
                          recording: false, freeBytes: nil, expected: []),
        DeviceWarningCase(testDescription: "battery level unknown",
                          active: true, batteryLevel: -1, charging: false, thermalState: .nominal,
                          recording: false, freeBytes: nil, expected: []),
        DeviceWarningCase(testDescription: "hot",
                          active: true, batteryLevel: 0.9, charging: false, thermalState: .serious,
                          recording: false, freeBytes: nil, expected: [.hot]),
        DeviceWarningCase(testDescription: "low storage while recording",
                          active: true, batteryLevel: 0.9, charging: false, thermalState: .nominal,
                          recording: true, freeBytes: 1_000_000_000, expected: [.lowStorage]),
        DeviceWarningCase(testDescription: "low storage while not recording",
                          active: true, batteryLevel: 0.9, charging: false, thermalState: .nominal,
                          recording: false, freeBytes: 1_000_000_000, expected: []),
        DeviceWarningCase(testDescription: "everything at once",
                          active: true, batteryLevel: 0.1, charging: false, thermalState: .critical,
                          recording: true, freeBytes: 500_000_000, expected: [.lowBattery, .hot, .lowStorage]),
        DeviceWarningCase(testDescription: "not live or recording",
                          active: false, batteryLevel: 0.1, charging: false, thermalState: .critical,
                          recording: false, freeBytes: nil, expected: []),
    ])
    func warnings(_ testCase: DeviceWarningCase) {
        #expect(makeDeviceWarnings(active: testCase.active,
                                   batteryLevel: testCase.batteryLevel,
                                   charging: testCase.charging,
                                   thermalState: testCase.thermalState,
                                   recording: testCase.recording,
                                   freeBytes: testCase.freeBytes) == testCase.expected)
    }
}
