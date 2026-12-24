import Foundation
@testable import Moblin
import Testing

struct SplitSlokaVersesCase: CustomTestStringConvertible {
    let testDescription: String
    let text: String
    let expected: [String]
}

struct WrapSlokaLineCase: CustomTestStringConvertible {
    let testDescription: String
    let line: String
    let expected: [String]
}

struct SlokaNextCase: CustomTestStringConvertible {
    let testDescription: String
    let position: SlokaPosition
    let expected: SlokaPosition
}

struct FindSlokaVersesCase: CustomTestStringConvertible {
    let testDescription: String
    let query: String
    let expected: [Int]
}

struct ModelSlokaSuite {
    @Test(arguments: [
        FindSlokaVersesCase(testDescription: "empty", query: "  ", expected: []),
        FindSlokaVersesCase(testDescription: "number", query: "2", expected: [1]),
        FindSlokaVersesCase(testDescription: "number outside the text", query: "9", expected: []),
        FindSlokaVersesCase(testDescription: "number then text", query: "1", expected: [0, 2]),
        FindSlokaVersesCase(testDescription: "words ignoring case", query: "NAMO", expected: [0, 1]),
        FindSlokaVersesCase(testDescription: "words across lines", query: "namo namah", expected: [1]),
        FindSlokaVersesCase(testDescription: "no match", query: "xyz", expected: []),
    ])
    func findVerses(_ testCase: FindSlokaVersesCase) {
        #expect(findSlokaVerses(["om namo", "Namo\nnamah", "verse 1 again"], query: testCase.query) ==
            testCase.expected)
    }

    @Test(arguments: [
        SplitSlokaVersesCase(testDescription: "empty", text: " \n\n", expected: []),
        SplitSlokaVersesCase(testDescription: "one verse", text: "a\nb", expected: ["a\nb"]),
        SplitSlokaVersesCase(testDescription: "two verses", text: "a\nb\n\nc", expected: ["a\nb", "c"]),
        SplitSlokaVersesCase(testDescription: "extra empty lines", text: "\n\na\n \n\n\nb\n\n", expected: ["a", "b"]),
        SplitSlokaVersesCase(testDescription: "windows line ends", text: "a\r\nb\r\n\r\nc", expected: ["a\nb", "c"]),
        SplitSlokaVersesCase(testDescription: "spaces around lines", text: "  a  \n\tb", expected: ["a\nb"]),
    ])
    func splitVerses(_ testCase: SplitSlokaVersesCase) {
        #expect(splitSlokaVerses(testCase.text) == testCase.expected)
    }

    @Test(arguments: [
        WrapSlokaLineCase(testDescription: "fits", line: "one two", expected: ["one two"]),
        WrapSlokaLineCase(testDescription: "wraps", line: "one two three four", expected: ["one two", "three four"]),
        WrapSlokaLineCase(testDescription: "long word", line: "a abcdefghijklmno b", expected: ["a", "abcdefghijklmno", "b"]),
    ])
    func wrapLine(_ testCase: WrapSlokaLineCase) {
        #expect(wrapSlokaLine(testCase.line) { $0.count <= 10 } == testCase.expected)
    }

    @Test(arguments: [
        SlokaNextCase(testDescription: "advances",
                      position: .init(verse: 0, shown: true),
                      expected: .init(verse: 1, shown: true)),
        SlokaNextCase(testDescription: "last verse hides and starts over",
                      position: .init(verse: 2, shown: true),
                      expected: .init(verse: 0, shown: false)),
    ])
    func next(_ testCase: SlokaNextCase) {
        var position = testCase.position
        position.next(count: 3)
        #expect(position == testCase.expected)
    }

    @Test
    func settingsSurviveSaving() throws {
        let database = Database()
        let sloka = SettingsSloka()
        sloka.name = "Thaniyan"
        sloka.text = "a\n\nb"
        database.slokas = [sloka]
        database.selectedSlokaId = sloka.id
        let decoded = try JSONDecoder().decode(Database.self, from: JSONEncoder().encode(database))
        #expect(decoded.slokas.map(\.name) == ["Thaniyan"])
        #expect(decoded.slokas.map(\.text) == ["a\n\nb"])
        #expect(decoded.selectedSlokaId == sloka.id)
    }
}
