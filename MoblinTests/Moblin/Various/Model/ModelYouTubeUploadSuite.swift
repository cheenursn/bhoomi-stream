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

struct UploadProgressCase: CustomTestStringConvertible {
    let testDescription: String
    let status: Int
    let range: String?
    let failed: Bool
    let expected: YouTubeUploadProgress
}

struct ModelYouTubeUploadSuite {
    @Test(arguments: [
        UploadProgressCase(testDescription: "nothing received yet",
                           status: 308, range: nil, failed: false, expected: .incomplete(offset: 0)),
        UploadProgressCase(testDescription: "part received",
                           status: 308, range: "bytes=0-524287", failed: false, expected: .incomplete(offset: 524_288)),
        UploadProgressCase(testDescription: "already finished",
                           status: 201, range: nil, failed: false, expected: .done(Data())),
        UploadProgressCase(testDescription: "upload link expired",
                           status: 404, range: nil, failed: false, expected: .expired),
        UploadProgressCase(testDescription: "no connection",
                           status: 0, range: nil, failed: true, expected: .failed),
        UploadProgressCase(testDescription: "server error",
                           status: 503, range: nil, failed: false, expected: .failed),
    ])
    func progress(_ testCase: UploadProgressCase) {
        #expect(youTubeUploadProgress(status: testCase.status,
                                      range: testCase.range,
                                      data: Data(),
                                      failed: testCase.failed) == testCase.expected)
    }

    @Test
    func remainder() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer {
            try? FileManager.default.removeItem(at: directory)
        }
        let file = directory.appendingPathComponent("recording.mp4")
        let destination = directory.appendingPathComponent("rest.mp4")
        let bytes = Data((0 ..< 10000).map { UInt8($0 % 251) })
        try bytes.write(to: file)
        try writeYouTubeUploadRemainder(of: file, from: 4000, to: destination)
        #expect(try Data(contentsOf: destination) == bytes.subdata(in: 4000 ..< 10000))
    }

    @Test
    func recordRoundTrip() throws {
        let record = YouTubeUploadRecord(fileName: "Recording.mp4",
                                         title: "Thiruppavai",
                                         description: "Day 1",
                                         visibility: .unlisted,
                                         recordingStart: start,
                                         addThumbnail: true,
                                         wifiOnly: true,
                                         deleteWhenDone: false,
                                         uploadUrl: URL(string: "https://example.com/upload?id=1"),
                                         taskId: 7)
        let decoded = try JSONDecoder().decode(YouTubeUploadRecord.self, from: JSONEncoder().encode(record))
        #expect(decoded == record)
    }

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
