import Foundation
@testable import Moblin
import Testing

private let start = Date(timeIntervalSince1970: 1_800_000_000)

struct StreamReportMomentsCase: CustomTestStringConvertible {
    let testDescription: String
    let moments: [(Double, String)]
    let expected: [String]
}

struct ModelStreamReportSuite {
    @Test(arguments: [
        StreamReportMomentsCase(testDescription: "in order",
                                moments: [(60, "Arati"), (1200, "Pasuram")],
                                expected: ["60 Arati", "1200 Pasuram"]),
        StreamReportMomentsCase(testDescription: "sorted and earlier ones left out",
                                moments: [(900, "Later"), (-30, "Before"), (10, "First")],
                                expected: ["10 First", "900 Later"]),
        StreamReportMomentsCase(testDescription: "none", moments: [], expected: []),
    ])
    func moments(_ testCase: StreamReportMomentsCase) {
        let moments = testCase.moments.map { (time: start.addingTimeInterval($0.0), title: $0.1) }
        #expect(streamReportMoments(moments, start: start)
            .map { "\(Int($0.offset)) \($0.title)" } == testCase.expected)
    }

    @Test
    func peakViewers() {
        var session = StreamSession(startTime: start)
        #expect(session.peakViewers == nil)
        session.viewers(12)
        session.viewers(40)
        session.viewers(25)
        #expect(session.peakViewers == 40)
    }

    @Test
    func oldHistoryStillLoads() throws {
        let stream = StreamingHistoryStream(settings: SettingsStream(name: "Temple"))
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(stream)) as? [String: Any] ?? [:]
        json.removeValue(forKey: "drops")
        let decoded = try JSONDecoder().decode(StreamingHistoryStream.self,
                                               from: JSONSerialization.data(withJSONObject: json))
        #expect(decoded.drops == nil)
        #expect(decoded.moments == nil)
    }
}
