import Foundation
@testable import Moblin
import Testing

struct ChaptersCase: CustomTestStringConvertible {
    let name: String
    let moments: [MomentOffset]
    let duration: Double?
    let expected: [YouTubeChapter]

    var testDescription: String {
        name
    }
}

private func moment(_ offset: Double, _ title: String) -> MomentOffset {
    MomentOffset(offset: offset, title: title)
}

private func chapter(_ offset: Int, _ title: String) -> YouTubeChapter {
    YouTubeChapter(offset: offset, title: title)
}

struct FormatCase: CustomTestStringConvertible {
    let chapters: [YouTubeChapter]
    let expected: String

    var testDescription: String {
        expected.replacingOccurrences(of: "\n", with: " | ")
    }
}

struct DescriptionCase: CustomTestStringConvertible {
    let name: String
    let description: String
    let expected: String

    var testDescription: String {
        name
    }
}

private func roundTrip(_ moment: SettingsStreamMoment) throws -> SettingsStreamMoment {
    try JSONDecoder().decode(SettingsStreamMoment.self, from: JSONEncoder().encode(moment))
}

struct ModelMomentsSuite {
    @Test(arguments: [
        ChaptersCase(name: "no moments", moments: [], duration: nil, expected: [chapter(0, "Start")]),
        ChaptersCase(name: "one moment",
                     moments: [moment(125.7, "Aarti")],
                     duration: nil,
                     expected: [chapter(0, "Start"), chapter(125, "Aarti")]),
        ChaptersCase(name: "moment at the start renames the first chapter",
                     moments: [moment(4, "Welcome"), moment(60, "Talk")],
                     duration: nil,
                     expected: [chapter(0, "Welcome"), chapter(60, "Talk")]),
        ChaptersCase(name: "moments under ten seconds apart keep the first",
                     moments: [moment(100, "A"), moment(105, "B"), moment(110, "C")],
                     duration: nil,
                     expected: [chapter(0, "Start"), chapter(100, "A"), chapter(110, "C")]),
        ChaptersCase(name: "moments before the broadcast started are dropped",
                     moments: [moment(-30, "Test"), moment(40, "Live")],
                     duration: nil,
                     expected: [chapter(0, "Start"), chapter(40, "Live")]),
        ChaptersCase(name: "unsorted moments are sorted",
                     moments: [moment(300, "Late"), moment(50, "Early")],
                     duration: nil,
                     expected: [chapter(0, "Start"), chapter(50, "Early"), chapter(300, "Late")]),
        ChaptersCase(name: "moment in the last ten seconds is dropped",
                     moments: [moment(100, "Middle"), moment(195, "End")],
                     duration: 200,
                     expected: [chapter(0, "Start"), chapter(100, "Middle")]),
    ])
    func chapters(_ testCase: ChaptersCase) {
        #expect(makeYouTubeChapters(moments: testCase.moments,
                                    duration: testCase.duration,
                                    startTitle: "Start") == testCase.expected)
    }

    @Test(arguments: [
        FormatCase(chapters: [chapter(0, "Start"), chapter(65, "Talk")], expected: "00:00 Start\n01:05 Talk"),
        FormatCase(chapters: [chapter(0, "Start"), chapter(3725, "Q&A")],
                   expected: "0:00:00 Start\n1:02:05 Q&A"),
    ])
    func format(_ testCase: FormatCase) {
        #expect(formatYouTubeChapters(testCase.chapters) == testCase.expected)
    }

    @Test(arguments: [
        DescriptionCase(name: "empty description",
                        description: "",
                        expected: "Chapters\n00:00 Start"),
        DescriptionCase(name: "chapters are appended",
                        description: "Live from Srirangam.\n",
                        expected: "Live from Srirangam.\n\nChapters\n00:00 Start"),
        DescriptionCase(name: "earlier chapters are replaced",
                        description: "Live from Srirangam.\n\nChapters\n00:00 Old\n02:00 Older",
                        expected: "Live from Srirangam.\n\nChapters\n00:00 Start"),
        DescriptionCase(name: "description with only chapters is replaced",
                        description: "Chapters\n00:00 Old",
                        expected: "Chapters\n00:00 Start"),
    ])
    func description(_ testCase: DescriptionCase) {
        #expect(descriptionWithChapters(description: testCase.description, chapters: "00:00 Start")
            == testCase.expected)
    }

    @Test
    func youTubeTimeWithFractionalSeconds() {
        #expect(parseYouTubeTime("2026-12-05T10:00:00.500Z") == Date(timeIntervalSince1970: 1_796_464_800.5))
    }

    @Test
    func youTubeTimeWithoutFractionalSeconds() {
        #expect(parseYouTubeTime("2026-12-05T10:00:00Z") == Date(timeIntervalSince1970: 1_796_464_800))
    }

    @Test
    func momentIsKeptInSettings() throws {
        let moment = SettingsStreamMoment(videoId: "abc",
                                          time: Date(timeIntervalSince1970: 1000),
                                          offset: 42,
                                          title: "Aarti")
        let decoded = try roundTrip(moment)
        #expect(decoded.id == moment.id)
        #expect(decoded.videoId == "abc")
        #expect(decoded.time == moment.time)
        #expect(decoded.offset == 42)
        #expect(decoded.title == "Aarti")
    }
}
