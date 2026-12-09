import Foundation
@testable import Moblin
import Testing

private let start = Date(timeIntervalSince1970: 1_800_000_000)

private func moment(_ second: Double, _ title: String) -> (Double, String) {
    (second, title)
}

struct MomentsInRecordingCase: CustomTestStringConvertible {
    let testDescription: String
    let moments: [(Double, String)]
    let duration: Double
    let expected: [String]
}

struct ModelYouTubeUploadSuite {
    @Test(arguments: [
        MomentsInRecordingCase(testDescription: "moments during the recording",
                               moments: [moment(30, "Arati"), moment(600, "Pasuram")],
                               duration: 900, expected: ["30 Arati", "600 Pasuram"]),
        MomentsInRecordingCase(testDescription: "before and after are left out",
                               moments: [moment(-5, "Before"), moment(100, "In"), moment(901, "After")],
                               duration: 900, expected: ["100 In"]),
        MomentsInRecordingCase(testDescription: "no moments", moments: [], duration: 900, expected: []),
    ])
    func moments(_ testCase: MomentsInRecordingCase) {
        let moments = testCase.moments.map {
            SettingsStreamMoment(videoId: "", time: start.addingTimeInterval($0.0), offset: 0, title: $0.1)
        }
        #expect(momentsInRecording(moments, start: start, duration: testCase.duration)
            .map { "\(Int($0.offset)) \($0.title)" } == testCase.expected)
    }
}
