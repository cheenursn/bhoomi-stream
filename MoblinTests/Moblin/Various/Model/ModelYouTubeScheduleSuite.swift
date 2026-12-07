import Foundation
@testable import Moblin
import Testing

private let now = Date(timeIntervalSince1970: 1_797_748_200)
private let kolkata: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Asia/Kolkata")!
    return calendar
}()

private func scheduled(_ id: String, minutes: Double, title: String = "Title") -> SettingsYouTubeScheduledBroadcast {
    SettingsYouTubeScheduledBroadcast(id: id,
                                      title: title,
                                      startTime: now.addingTimeInterval(minutes * 60),
                                      testFirst: false)
}

private func item(_ id: String, _ state: String) -> YouTubeApiLiveBroadcast {
    YouTubeApiLiveBroadcast(
        id: id,
        snippet: .init(title: "New title", thumbnails: .init(default: .init(url: "")), scheduledStartTime: "2026-12-20T08:00:00Z"),
        status: .init(privacyStatus: "public", lifeCycleStatus: state),
        contentDetails: .init(boundStreamId: nil, enableAutoStart: true, enableAutoStop: false)
    )
}

struct DueCase: CustomTestStringConvertible {
    let testDescription: String
    let broadcasts: [SettingsYouTubeScheduledBroadcast]
    let expected: String?
}

struct UpdateCase: CustomTestStringConvertible {
    let testDescription: String
    let items: [YouTubeApiLiveBroadcast]
    let expectedTitles: [String]
}

struct ModelYouTubeScheduleSuite {
    @Test(arguments: [
        DueCase(testDescription: "none", broadcasts: [], expected: nil),
        DueCase(testDescription: "next week is not due", broadcasts: [scheduled("a", minutes: 7 * 1440)], expected: nil),
        DueCase(testDescription: "two hours early is not due", broadcasts: [scheduled("a", minutes: 120)], expected: nil),
        DueCase(testDescription: "half an hour early", broadcasts: [scheduled("a", minutes: 30)], expected: "a"),
        DueCase(testDescription: "two hours late", broadcasts: [scheduled("a", minutes: -120)], expected: "a"),
        DueCase(testDescription: "yesterday is not due", broadcasts: [scheduled("a", minutes: -1440)], expected: nil),
        DueCase(testDescription: "closest wins",
                broadcasts: [scheduled("a", minutes: -100), scheduled("b", minutes: 10)],
                expected: "b"),
    ])
    func due(_ testCase: DueCase) {
        #expect(dueScheduledBroadcast(testCase.broadcasts, now: now)?.id == testCase.expected)
    }

    @Test(arguments: [
        UpdateCase(testDescription: "edited on YouTube", items: [item("a", "created")], expectedTitles: ["New title"]),
        UpdateCase(testDescription: "deleted on YouTube", items: [], expectedTitles: []),
        UpdateCase(testDescription: "already finished", items: [item("a", "complete")], expectedTitles: []),
    ])
    func update(_ testCase: UpdateCase) {
        #expect(updateScheduledBroadcasts([scheduled("a", minutes: 60)], from: testCase.items).map(\.title)
            == testCase.expectedTitles)
    }

    @Test
    func updateTakesTheNewStartTime() {
        #expect(updateScheduledBroadcasts([scheduled("a", minutes: 60)], from: [item("a", "created")]).first?.startTime
            == Date(timeIntervalSince1970: 1_797_753_600))
    }

    @Test
    func moveKeepsTheTime() {
        let time = kolkata.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: 18, minute: 30))!
        let day = kolkata.date(from: DateComponents(year: 2026, month: 12, day: 20, hour: 12))!
        #expect(moveToDay(time, day: day, calendar: kolkata)
            == kolkata.date(from: DateComponents(year: 2026, month: 12, day: 20, hour: 18, minute: 30)))
    }

    @Test
    func scheduledBroadcastsAreStored() throws {
        let stream = SettingsStream(name: "Test")
        stream.youTubeScheduledBroadcasts = [scheduled("a", minutes: 60)]
        let reloaded = try JSONDecoder().decode(SettingsStream.self, from: JSONEncoder().encode(stream))
        #expect(reloaded.youTubeScheduledBroadcasts == stream.youTubeScheduledBroadcasts)
    }
}
