import CoreLocation
import Foundation
@testable import Moblin
import Testing

private let kolkata = TimeZone(identifier: "Asia/Kolkata")!
private let fifthDecember = Date(timeIntervalSince1970: 1_796_464_800)

private func ms(_ hour: Int, _ minute: Int) -> Double {
    (1_796_409_000 + Double(hour * 3600 + minute * 60)) * 1000
}

private func segment(_ start: Double, _ end: Double, _ en: String, _ ta: String) -> PanchangamSegment {
    PanchangamSegment(start: start, end: end, en: en, ta: ta, pakshaEn: "Krishna paksham", pakshaTa: "கிருஷ்ண பக்ஷம்")
}

private let day = PanchangamDay(
    basis: "vakya",
    sunrise: ms(6, 20),
    sunset: ms(17, 50),
    nextSunrise: ms(30, 21),
    vara: PanchangamName(en: "Saturday", ta: "சனிக்கிழமை"),
    tithis: [
        segment(ms(-10, 0), ms(13, 30), "Ekadasi", "ஏகாதசி"),
        segment(ms(13, 30), ms(26, 54), "Dvadasi", "துவாதசி"),
    ],
    nakshatras: [segment(ms(-20, 0), ms(14, 37), "Chithirai", "சித்திரை")],
    yogas: [segment(ms(0, 0), ms(40, 0), "Priti", "ப்ரீதி")],
    karanas: [segment(ms(0, 0), ms(40, 0), "Bava", "பவம்")],
    month: PanchangamName(en: "Karthigai", ta: "கார்த்திகை"),
    monthDay: 19,
    samvatsara: PanchangamName(en: "Parabhava", ta: "பராபவ"),
    rahuKalam: PanchangamSpan(start: ms(9, 15), end: ms(10, 41)),
    yamagandam: PanchangamSpan(start: ms(13, 37), end: ms(15, 4)),
    gulikai: PanchangamSpan(start: ms(6, 20), end: ms(7, 47)),
    observances: [
        PanchangamObservance(kind: "paranai", tradition: "common", approx: false, en: "Dwadasi paranai",
                             ta: "த்வாதசி பாரணை", time: ms(8, 39), timeLabelEn: "Harivasaram until",
                             timeLabelTa: "ஹரிவாஸரம்"),
        PanchangamObservance(kind: "thirunakshatram", tradition: "andavan", approx: false, en: "Chinnandavan",
                             ta: "சின்னாண்டவன்", time: nil, timeLabelEn: nil, timeLabelTa: nil),
    ]
)

struct PanchangamLoadCase: CustomTestStringConvertible {
    let format: String
    let expected: [TextFormatPart]

    var testDescription: String {
        format
    }
}

struct PanchangamFormatCase: CustomTestStringConvertible {
    let item: PanchangamItem
    let language: PanchangamLanguage
    let expected: String

    var testDescription: String {
        "\(item.rawValue) \(language)"
    }
}

@MainActor
struct PanchangamSuite {
    @Test(arguments: [
        PanchangamLoadCase(format: "{tithi}", expected: [.panchangam(.tithi, .tamil)]),
        PanchangamLoadCase(format: "{Nakshatram:en}", expected: [.panchangam(.nakshatram, .english)]),
        PanchangamLoadCase(format: "{tamilDate} · {varam:ta}",
                 expected: [.panchangam(.tamildate, .tamil), .text(" · "), .panchangam(.varam, .tamil)]),
        PanchangamLoadCase(format: "{rahukalam:fr}", expected: [.text("{rahukalam:fr}")]),
        PanchangamLoadCase(format: "{time}", expected: [.clock]),
    ])
    func load(_ testCase: PanchangamLoadCase) {
        #expect(loadTextFormat(format: testCase.format) == testCase.expected)
    }

    @Test(arguments: [
        PanchangamFormatCase(item: .tithi, language: .tamil, expected: "துவாதசி 02:54 வரை"),
        PanchangamFormatCase(item: .tithi, language: .english, expected: "Dvadasi till 02:54"),
        PanchangamFormatCase(item: .nakshatram, language: .english, expected: "Chithirai till 14:37"),
        PanchangamFormatCase(item: .paksham, language: .tamil, expected: "கிருஷ்ண பக்ஷம்"),
        PanchangamFormatCase(item: .varam, language: .english, expected: "Saturday"),
        PanchangamFormatCase(item: .tamildate, language: .tamil, expected: "கார்த்திகை 19"),
        PanchangamFormatCase(item: .tamilyear, language: .english, expected: "Parabhava"),
        PanchangamFormatCase(item: .rahukalam, language: .tamil, expected: "09:15–10:41"),
        PanchangamFormatCase(item: .sunrise, language: .tamil, expected: "06:20"),
        PanchangamFormatCase(item: .observance, language: .tamil,
                   expected: "த்வாதசி பாரணை, ஹரிவாஸரம் 08:39 வரை · சின்னாண்டவன் திருநக்ஷத்திரம் (ஆண்டவன் ஆச்ரமம்)"),
        PanchangamFormatCase(item: .observance, language: .english,
                   expected: "Dwadasi paranai, Harivasaram until 08:39 · Chinnandavan Thirunakshatram (Andavan Ashramam)"),
    ])
    func format(_ testCase: PanchangamFormatCase) {
        #expect(formatPanchangam(day, testCase.item, testCase.language, now: fifthDecember, timeZone: kolkata)
            == testCase.expected)
    }

    @Test
    func noDayShowsNoObservance() {
        #expect(formatPanchangam(nil, .observance, .tamil, now: fifthDecember, timeZone: kolkata) == "")
    }

    @Test
    func emptyTextLineIsHidden() {
        #expect(isEmptyTextLine(TextEffectLine(id: 0, parts: [TextEffectPart(id: 0, data: .text(""))])))
    }

    @Test
    func blankLineIsKept() {
        #expect(!isEmptyTextLine(TextEffectLine(id: 0, parts: [])))
    }

    @Test
    func textLineIsKept() {
        #expect(!isEmptyTextLine(TextEffectLine(id: 0, parts: [TextEffectPart(id: 0, data: .text("Ekadasi"))])))
    }

    @Test
    func noDayShowsDash() {
        #expect(formatPanchangam(nil, .tithi, .tamil, now: fifthDecember, timeZone: kolkata) == "-")
    }

    @Test
    func engineGivesTheVakyaDayAtSrirangam() throws {
        let engine = try #require(PanchangamEngine())
        let result = try #require(engine.compute(location: CLLocation(latitude: 10.8627, longitude: 78.6897),
                                                 timeZone: kolkata,
                                                 now: fifthDecember))
        #expect(result.month.ta == "கார்த்திகை" && result.monthDay == 19 && result.vara.en == "Saturday"
            && panchangamSegmentInForce(result.tithis, at: fifthDecember)?.en == "Dvadasi"
            && result.observances?.map(\.en) == ["Dwadasi paranai"])
    }
}
