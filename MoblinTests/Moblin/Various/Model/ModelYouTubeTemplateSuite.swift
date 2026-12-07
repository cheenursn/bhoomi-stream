import Foundation
@testable import Moblin
import Testing

private let kolkata = TimeZone(identifier: "Asia/Kolkata")!
private let noon = Date(timeIntervalSince1970: 1_797_748_200)

private func observance(_ kind: String, _ en: String, _ ta: String, approx: Bool = false) -> PanchangamObservance {
    PanchangamObservance(kind: kind, tradition: "common", approx: approx, en: en, ta: ta, time: nil,
                         timeLabelEn: nil, timeLabelTa: nil)
}

private let vaikuntaEkadasi = observance("ekadasi", "Vaikunta Ekadasi", "வைகுண்ட ஏகாதசி")
private let azhagiyasingar = observance("thirunakshatram", "8th Azhagiyasingar", "8-ம் அழகியசிங்கர்")
private let uncertain = observance("thiruvonam", "Thiruvonam", "திருவோணம்", approx: true)

private func makeDay(_ observances: [PanchangamObservance]) -> PanchangamDay {
    let start = noon.timeIntervalSince1970 * 1000 - 21_600_000
    let end = start + 86_400_000
    let segment = PanchangamSegment(start: start, end: end, en: "Ekadasi", ta: "ஏகாதசி",
                                    pakshaEn: "Shukla paksham", pakshaTa: "சுக்ல பக்ஷம்")
    let span = PanchangamSpan(start: start, end: end)
    return PanchangamDay(basis: "vakya",
                         sunrise: start,
                         sunset: start + 43_200_000,
                         nextSunrise: end,
                         vara: PanchangamName(en: "Sunday", ta: "ஞாயிற்றுக்கிழமை"),
                         tithis: [segment],
                         nakshatras: [segment],
                         yogas: [segment],
                         karanas: [segment],
                         month: PanchangamName(en: "Margazhi", ta: "மார்கழி"),
                         monthDay: 5,
                         samvatsara: PanchangamName(en: "Parabhava", ta: "பராபவ"),
                         rahuKalam: span,
                         yamagandam: span,
                         gulikai: span,
                         observances: observances)
}

struct YouTubeTitleCase: CustomTestStringConvertible {
    let template: String
    var day: PanchangamDay? = makeDay([vaikuntaEkadasi])
    let expected: String

    var testDescription: String {
        "\(template) → \(expected)"
    }
}

struct YouTubeDescriptionCase: CustomTestStringConvertible {
    let template: String
    let day: PanchangamDay?
    let expected: String

    var testDescription: String {
        expected
    }
}

struct ModelYouTubeTemplateSuite {
    @Test(arguments: [
        YouTubeTitleCase(template: "Morning walk - part 2", expected: "Morning walk - part 2"),
        YouTubeTitleCase(template: "Seva | {tamilDate} | {observance}",
                         expected: "Seva | மார்கழி 5 | வைகுண்ட ஏகாதசி"),
        YouTubeTitleCase(template: "Seva | {tamilDate:en} | {observance:en}",
                         expected: "Seva | Margazhi 5 | Vaikunta Ekadasi"),
        YouTubeTitleCase(template: "Seva | {tithi:en} | {date}", expected: "Seva | Ekadasi | 20 Dec 2026"),
        YouTubeTitleCase(template: "Seva | {observance} | {tamilDate}", day: makeDay([]),
                         expected: "Seva | மார்கழி 5"),
        YouTubeTitleCase(template: "{observance} - Seva", day: makeDay([]), expected: "Seva"),
        YouTubeTitleCase(template: "Seva ({observance})", day: makeDay([]), expected: "Seva"),
        YouTubeTitleCase(template: "Seva | {observance}", day: makeDay([uncertain]), expected: "Seva"),
        YouTubeTitleCase(template: "Seva | {tamilDate} | {observance}", day: nil, expected: "Seva"),
        YouTubeTitleCase(template: "{observance}", day: makeDay([]), expected: "Live"),
        YouTubeTitleCase(template: "", expected: "Live"),
        YouTubeTitleCase(template: "Seva {unknown} <3", expected: "Seva {unknown} 3"),
        YouTubeTitleCase(template: "\(String(repeating: "a", count: 70)) | {observance:en}",
                         day: makeDay([vaikuntaEkadasi, azhagiyasingar]),
                         expected: "\(String(repeating: "a", count: 70)) | Vaikunta Ekadasi"),
        YouTubeTitleCase(template: String(repeating: "a", count: 120), expected: String(repeating: "a", count: 100)),
    ])
    func title(_ testCase: YouTubeTitleCase) {
        #expect(makeYouTubeTitle(template: testCase.template,
                                 day: testCase.day,
                                 date: noon,
                                 fallback: "Live",
                                 timeZone: kolkata) == testCase.expected)
    }

    @Test(arguments: [
        YouTubeDescriptionCase(template: "Plain  text\n\n- one", day: nil, expected: "Plain  text\n\n- one"),
        YouTubeDescriptionCase(template: "Seva\n\n{tamilDate:en}\n{observance:en}\nEnd",
                               day: makeDay([vaikuntaEkadasi]),
                               expected: "Seva\n\nMargazhi 5\nVaikunta Ekadasi\nEnd"),
        YouTubeDescriptionCase(template: "Seva\n\n{tamilDate:en}\n{observance:en}\nEnd",
                               day: makeDay([uncertain]),
                               expected: "Seva\n\nMargazhi 5\nEnd"),
    ])
    func description(_ testCase: YouTubeDescriptionCase) {
        #expect(makeYouTubeDescription(template: testCase.template,
                                       day: testCase.day,
                                       date: noon,
                                       timeZone: kolkata) == testCase.expected)
    }
}
