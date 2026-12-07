import Foundation

struct SettingsYouTubeScheduledBroadcast: Codable, Identifiable, Equatable {
    var id: String
    var title: String
    var startTime: Date
    var testFirst: Bool

    init(id: String, title: String, startTime: Date, testFirst: Bool) {
        self.id = id
        self.title = title
        self.startTime = startTime
        self.testFirst = testFirst
    }

    enum CodingKeys: CodingKey {
        case id
        case title
        case startTime
        case testFirst
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try container.encode(.title, title)
        try container.encode(.startTime, startTime)
        try container.encode(.testFirst, testFirst)
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = container.decode(.id, String.self, "")
        title = container.decode(.title, String.self, "")
        startTime = container.decode(.startTime, Date.self, Date())
        testFirst = container.decode(.testFirst, Bool.self, false)
    }

    func url() -> URL {
        URL(string: "https://youtu.be/\(id)")!
    }
}
