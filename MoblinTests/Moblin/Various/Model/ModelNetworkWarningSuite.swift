import Foundation
@testable import Moblin
import Testing

private let start = Date(timeIntervalSince1970: 1_800_000_000)
private let target: UInt32 = 5_000_000

struct NetworkWarningStep {
    let connected: Bool
    let speed: Int64
    let second: Double
}

struct NetworkWarningCase: CustomTestStringConvertible {
    let testDescription: String
    let before: [NetworkWarningStep]
    let everConnected: Bool
    let step: NetworkWarningStep
    let expected: WatchProtocolNetwork?
}

private func good(_ second: Double) -> NetworkWarningStep {
    NetworkWarningStep(connected: true, speed: 4_000_000, second: second)
}

private func weak(_ second: Double) -> NetworkWarningStep {
    NetworkWarningStep(connected: true, speed: 500_000, second: second)
}

private func offline(_ second: Double) -> NetworkWarningStep {
    NetworkWarningStep(connected: false, speed: 0, second: second)
}

struct ModelNetworkWarningSuite {
    @Test(arguments: [
        NetworkWarningCase(testDescription: "good speed", before: [], everConnected: true,
                           step: good(0), expected: nil),
        NetworkWarningCase(testDescription: "weak for a moment is ignored", before: [weak(0)],
                           everConnected: true, step: weak(5), expected: nil),
        NetworkWarningCase(testDescription: "weak for 10 seconds", before: [weak(0), weak(5)],
                           everConnected: true, step: weak(10), expected: .weak),
        NetworkWarningCase(testDescription: "a good second restarts the wait",
                           before: [weak(0), good(6)], everConnected: true, step: weak(12), expected: nil),
        NetworkWarningCase(testDescription: "recovered", before: [weak(0), weak(10)],
                           everConnected: true, step: good(11), expected: nil),
        NetworkWarningCase(testDescription: "disconnected after being live", before: [good(0)],
                           everConnected: true, step: offline(1), expected: .reconnecting),
        NetworkWarningCase(testDescription: "still connecting at the start", before: [],
                           everConnected: false, step: offline(0), expected: nil),
        NetworkWarningCase(testDescription: "weak wait restarts after reconnecting",
                           before: [weak(0), offline(5)], everConnected: true, step: weak(10), expected: nil),
    ])
    func warning(_ testCase: NetworkWarningCase) {
        var tracker = NetworkWarningTracker()
        for step in testCase.before {
            _ = tracker.update(connected: step.connected, everConnected: testCase.everConnected, speed: step.speed,
                               targetBitrate: target, now: start.addingTimeInterval(step.second))
        }
        #expect(tracker.update(connected: testCase.step.connected,
                               everConnected: testCase.everConnected,
                               speed: testCase.step.speed,
                               targetBitrate: target,
                               now: start.addingTimeInterval(testCase.step.second)) == testCase.expected)
    }
}
