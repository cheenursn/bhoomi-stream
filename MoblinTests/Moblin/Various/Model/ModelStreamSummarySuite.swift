import Foundation
@testable import Moblin
import Testing

private let start = Date(timeIntervalSince1970: 1_797_748_200)

private enum SessionEvent {
    case connected(Double)
    case disconnected(Double)
    case finished(Double)
}

private func makeSession(_ events: [SessionEvent]) -> StreamSession {
    var session = StreamSession(startTime: start)
    for event in events {
        switch event {
        case let .connected(seconds):
            session.connected(now: start.addingTimeInterval(seconds))
        case let .disconnected(seconds):
            session.disconnected(now: start.addingTimeInterval(seconds))
        case let .finished(seconds):
            session.finished(now: start.addingTimeInterval(seconds))
        }
    }
    return session
}

struct StreamSessionCase: CustomTestStringConvertible {
    let testDescription: String
    let session: StreamSession
    let drops: Int
    let offline: Double
}

struct ModelStreamSummarySuite {
    @Test(arguments: [
        StreamSessionCase(testDescription: "no drops",
                          session: makeSession([.connected(2), .finished(600)]),
                          drops: 0, offline: 0),
        StreamSessionCase(testDescription: "one drop",
                          session: makeSession([.connected(2), .disconnected(100), .connected(130), .finished(600)]),
                          drops: 1, offline: 30),
        StreamSessionCase(testDescription: "repeated disconnects count once",
                          session: makeSession([.connected(2), .disconnected(100), .disconnected(105), .connected(130)]),
                          drops: 1, offline: 30),
        StreamSessionCase(testDescription: "ended while offline",
                          session: makeSession([.connected(2), .disconnected(100), .finished(160)]),
                          drops: 1, offline: 60),
        StreamSessionCase(testDescription: "never connected",
                          session: makeSession([.disconnected(5), .finished(60)]),
                          drops: 0, offline: 0),
    ])
    func session(_ testCase: StreamSessionCase) {
        #expect(testCase.session.drops == testCase.drops && testCase.session.offlineSeconds == testCase.offline)
    }

    @Test
    func sameRecordingIsListedOnce() {
        var session = StreamSession(startTime: start)
        let url = URL(filePath: "/a.mp4")
        session.recordingStarted(url: url)
        session.recordingStarted(url: url)
        session.recordingStarted(url: nil)
        #expect(session.recordingUrls == [url])
    }

    @Test
    func missingRecordingIsReported() async {
        #expect(await checkRecording(url: URL(filePath: "/missing.mp4")).state == .missing)
    }

    @Test
    func unreadableRecordingIsReported() async throws {
        let url = URL.temporaryDirectory.appending(path: "\(UUID().uuidString).mp4")
        try Data("not a movie".utf8).write(to: url)
        defer {
            url.remove()
        }
        #expect(await checkRecording(url: url).state == .damaged)
    }
}
