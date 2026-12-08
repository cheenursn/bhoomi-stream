import Foundation
@testable import Moblin
import Testing

private let slokaId = UUID()

private func makeSloka() -> SettingsSloka {
    let sloka = SettingsSloka()
    sloka.id = slokaId
    sloka.name = "Thaniyan"
    sloka.text = "a\n\nb\n\nc"
    return sloka
}

private func watchSloka(verse: Int) -> WatchProtocolSloka {
    WatchProtocolSloka(id: slokaId, name: "", verse: verse, count: 3, text: "", shown: true)
}

struct WatchSlokaStepCase: CustomTestStringConvertible {
    let verse: Int
    let next: WatchProtocolAction
    let previous: WatchProtocolAction

    var testDescription: String {
        "verse \(verse)"
    }
}

struct WatchImageStepCase: CustomTestStringConvertible {
    let testDescription: String
    let shown: Int?
    let expected: WatchProtocolAction
}

struct ModelAppleWatchControlSuite {
    @Test
    func slokaForWatch() {
        #expect(makeWatchSloka(sloka: makeSloka(), position: SlokaPosition(verse: 1, shown: true)) ==
            WatchProtocolSloka(id: slokaId, name: "Thaniyan", verse: 1, count: 3, text: "b", shown: true))
    }

    @Test
    func slokaPositionOutsideTheText() {
        #expect(makeWatchSloka(sloka: makeSloka(), position: SlokaPosition(verse: 3, shown: true)) == nil)
    }

    @Test(arguments: [
        WatchSlokaStepCase(verse: 0,
                           next: .showSlokaVerse(slokaId: slokaId, verse: 1),
                           previous: .showSlokaVerse(slokaId: slokaId, verse: 0)),
        WatchSlokaStepCase(verse: 2,
                           next: .finishSloka(slokaId: slokaId),
                           previous: .showSlokaVerse(slokaId: slokaId, verse: 1)),
    ])
    func slokaStep(_ testCase: WatchSlokaStepCase) {
        #expect(watchSloka(verse: testCase.verse).nextAction() == testCase.next)
        #expect(watchSloka(verse: testCase.verse).previousAction() == testCase.previous)
    }

    @Test(arguments: [
        WatchImageStepCase(testDescription: "none shown", shown: nil, expected: .showImageStep(index: 0)),
        WatchImageStepCase(testDescription: "first shown", shown: 0, expected: .showImageStep(index: 1)),
        WatchImageStepCase(testDescription: "last shown", shown: 1, expected: .hideImageSteps),
    ])
    func imageStep(_ testCase: WatchImageStepCase) {
        let state = WatchProtocolState(imageStep: testCase.shown, imageStepCount: 2)
        #expect(state.nextImageStepAction() == testCase.expected)
    }

    @Test(arguments: [
        WatchProtocolAction.goLive(scheduledId: nil),
        .goLive(scheduledId: "abc"),
        .setPaused(true),
        .showSlokaVerse(slokaId: slokaId, verse: 4),
        .hideImageSteps,
    ])
    func actionSurvivesSending(_ action: WatchProtocolAction) throws {
        let data = try JSONEncoder().encode(action)
        #expect(try JSONDecoder().decode(WatchProtocolAction.self, from: data) == action)
    }
}
