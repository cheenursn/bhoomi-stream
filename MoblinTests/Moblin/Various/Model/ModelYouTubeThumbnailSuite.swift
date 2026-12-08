import Foundation
@testable import Moblin
import Testing
import UIKit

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

struct YouTubeThumbnailTextCase: CustomTestStringConvertible {
    let testDescription: String
    let observances: [PanchangamObservance]
    let language: PanchangamLanguage
    let expected: YouTubeThumbnailText
}

struct ModelYouTubeThumbnailSuite {
    @Test(arguments: [
        YouTubeThumbnailTextCase(testDescription: "observance in Tamil",
                                 observances: [vaikuntaEkadasi],
                                 language: .tamil,
                                 expected: .init(headline: "வைகுண்ட ஏகாதசி",
                                                 subline: "மார்கழி 5 · ஞாயிற்றுக்கிழமை · 20 Dec 2026")),
        YouTubeThumbnailTextCase(testDescription: "two observances in English",
                                 observances: [vaikuntaEkadasi, azhagiyasingar],
                                 language: .english,
                                 expected: .init(headline: "Vaikunta Ekadasi\n8th Azhagiyasingar Thirunakshatram",
                                                 subline: "Margazhi 5 · Sunday · 20 Dec 2026")),
        YouTubeThumbnailTextCase(testDescription: "uncertain observance is left out",
                                 observances: [uncertain],
                                 language: .tamil,
                                 expected: .init(headline: "மார்கழி 5",
                                                 subline: "ஞாயிற்றுக்கிழமை · 20 Dec 2026")),
    ])
    func text(_ testCase: YouTubeThumbnailTextCase) {
        #expect(makeYouTubeThumbnailText(day: makeDay(testCase.observances),
                                         language: testCase.language,
                                         date: noon,
                                         timeZone: kolkata) == testCase.expected)
    }

    @Test
    func renderedSize() {
        let image = renderYouTubeThumbnail(image: nil, text: .init(headline: "a", subline: "b"))
        #expect(image.size == CGSize(width: 1280, height: 720))
    }

    @Test
    func detailsSurviveSaving() throws {
        let details = YouTubeBroadcastDetails()
        details.thumbnailDetails = .english
        let decoded = try JSONDecoder().decode(YouTubeBroadcastDetails.self, from: JSONEncoder().encode(details))
        #expect(decoded.thumbnailDetails == .english)
        #expect(details.clone().thumbnailDetails == .english)
    }
}
