import Foundation
@testable import Moblin
import Testing

private let iPhoneOnlyKeywords: Set<String> = ["{stepCount}", "{activeEnergyBurned}", "{power}", "{workoutDistance}"]

private let overlayKeywords = overlayKeywordGroups
    .flatMap { $0.keywords.map(\.keyword) }
    .filter { !iPhoneOnlyKeywords.contains($0) }

struct AppendKeywordCase: CustomTestStringConvertible {
    let text: String
    let target: KeywordHelpTarget
    let expected: String

    var testDescription: String {
        "\(target) \(expected)"
    }
}

@MainActor
struct KeywordHelpSuite {
    @Test(arguments: overlayKeywords)
    func overlayKeywordIsKnown(_ keyword: String) {
        #expect(loadTextFormat(format: keyword) != [.text(keyword)])
    }

    @Test(arguments: PanchangamItem.allCases)
    func panchangamKeywordWorksInOverlays(_ item: PanchangamItem) {
        #expect(loadTextFormat(format: panchangamKeyword(item, .english)) == [.panchangam(item, .english)])
    }

    @Test(arguments: PanchangamItem.allCases)
    func panchangamKeywordWorksInTitles(_ item: PanchangamItem) {
        #expect(hasYouTubePlaceholders(panchangamKeyword(item, .tamil)))
    }

    @Test(arguments: [
        AppendKeywordCase(text: "", target: .title, expected: "{date}"),
        AppendKeywordCase(text: "Seva ", target: .title, expected: "Seva | {date}"),
        AppendKeywordCase(text: "Seva", target: .overlay, expected: "Seva {date}"),
        AppendKeywordCase(text: "Seva\n", target: .overlay, expected: "Seva\n{date}"),
    ])
    func append(_ testCase: AppendKeywordCase) {
        #expect(appendKeyword("{date}", to: testCase.text, target: testCase.target) == testCase.expected)
    }
}
