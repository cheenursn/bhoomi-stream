import Foundation

final class SettingsStreamMoment: Codable, Identifiable, ObservableObject {
    var id: UUID = .init()
    var videoId = ""
    var time = Date()
    var offset = 0.0
    @Published var title = ""

    init(videoId: String, time: Date, offset: Double, title: String) {
        self.videoId = videoId
        self.time = time
        self.offset = offset
        self.title = title
    }

    enum CodingKeys: CodingKey {
        case id
        case videoId
        case time
        case offset
        case title
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try container.encode(.videoId, videoId)
        try container.encode(.time, time)
        try container.encode(.offset, offset)
        try container.encode(.title, title)
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = container.decode(.id, UUID.self, .init())
        videoId = container.decode(.videoId, String.self, "")
        time = container.decode(.time, Date.self, Date())
        offset = container.decode(.offset, Double.self, 0)
        title = container.decode(.title, String.self, "")
    }
}
