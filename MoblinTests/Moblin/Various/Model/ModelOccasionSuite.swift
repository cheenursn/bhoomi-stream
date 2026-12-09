import Foundation
@testable import Moblin
import Testing

private func observance(_ en: String, _ ta: String) -> PanchangamObservance {
    PanchangamObservance(kind: "ekadasi", tradition: "common", approx: false, en: en, ta: ta, time: nil,
                         timeLabelEn: nil, timeLabelTa: nil)
}

private let vaikuntaEkadasi = observance("Vaikunta Ekadasi", "வைகுண்ட ஏகாதசி")
private let pradosham = observance("Pradosham", "பிரதோஷம்")

private func makeDay(_ observances: [PanchangamObservance]?) -> PanchangamDay {
    let segment = PanchangamSegment(start: 0, end: 1, en: "Ekadasi", ta: "ஏகாதசி", pakshaEn: nil, pakshaTa: nil)
    let span = PanchangamSpan(start: 0, end: 1)
    let name = PanchangamName(en: "x", ta: "x")
    return PanchangamDay(basis: "vakya", sunrise: 0, sunset: 0, nextSunrise: 1, vara: name,
                         tithis: [segment], nakshatras: [segment], yogas: [segment], karanas: [segment],
                         month: name, monthDay: 1, samvatsara: name, rahuKalam: span, yamagandam: span,
                         gulikai: span, observances: observances)
}

private func makeOccasion(_ name: String, _ observance: String) -> SettingsOccasion {
    let occasion = SettingsOccasion()
    occasion.name = name
    occasion.observance = observance
    return occasion
}

struct OccasionMatchCase: CustomTestStringConvertible {
    let testDescription: String
    let observance: String
    let observances: [PanchangamObservance]?
    let expected: Bool
}

struct OccasionPickCase: CustomTestStringConvertible {
    let testDescription: String
    let occasions: [(String, String)]
    let observances: [PanchangamObservance]
    let expected: String?
}

struct UpcomingObservancesCase: CustomTestStringConvertible {
    let testDescription: String
    let days: [[PanchangamObservance]]
    let expected: [String]
}

struct ModelOccasionSuite {
    @Test(arguments: [
        OccasionMatchCase(testDescription: "exact English name",
                          observance: "Vaikunta Ekadasi", observances: [vaikuntaEkadasi], expected: true),
        OccasionMatchCase(testDescription: "part of the name, any case",
                          observance: "ekadasi", observances: [pradosham, vaikuntaEkadasi], expected: true),
        OccasionMatchCase(testDescription: "Tamil name",
                          observance: "வைகுண்ட", observances: [vaikuntaEkadasi], expected: true),
        OccasionMatchCase(testDescription: "surrounding spaces are ignored",
                          observance: "  Pradosham ", observances: [pradosham], expected: true),
        OccasionMatchCase(testDescription: "other observance",
                          observance: "Ekadasi", observances: [pradosham], expected: false),
        OccasionMatchCase(testDescription: "empty text never matches",
                          observance: " ", observances: [pradosham], expected: false),
        OccasionMatchCase(testDescription: "day without observances",
                          observance: "Ekadasi", observances: nil, expected: false),
    ])
    func matches(_ testCase: OccasionMatchCase) {
        #expect(occasionMatches(observance: testCase.observance,
                                day: makeDay(testCase.observances)) == testCase.expected)
    }

    @Test(arguments: [
        OccasionPickCase(testDescription: "first matching in list order",
                         occasions: [("Pradosham", "Pradosham"), ("Ekadasi", "Ekadasi"), ("Big", "Vaikunta")],
                         observances: [vaikuntaEkadasi], expected: "Ekadasi"),
        OccasionPickCase(testDescription: "skips presets without a day",
                         occasions: [("Any", ""), ("Pradosham", "Pradosham")],
                         observances: [pradosham], expected: "Pradosham"),
        OccasionPickCase(testDescription: "nothing matches",
                         occasions: [("Pradosham", "Pradosham")],
                         observances: [vaikuntaEkadasi], expected: nil),
    ])
    func pick(_ testCase: OccasionPickCase) {
        let occasions = testCase.occasions.map { makeOccasion($0.0, $0.1) }
        #expect(matchingOccasion(occasions, day: makeDay(testCase.observances))?.name == testCase.expected)
    }

    @Test(arguments: [
        UpcomingObservancesCase(testDescription: "in date order without repeats",
                                days: [[pradosham], [], [vaikuntaEkadasi, pradosham]],
                                expected: ["Pradosham", "Vaikunta Ekadasi"]),
        UpcomingObservancesCase(testDescription: "no observances", days: [[], []], expected: []),
    ])
    func upcoming(_ testCase: UpcomingObservancesCase) {
        #expect(upcomingObservanceNames(testCase.days.map { makeDay($0) }) == testCase.expected)
    }
}
