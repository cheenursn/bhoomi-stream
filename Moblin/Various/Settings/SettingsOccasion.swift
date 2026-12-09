import Foundation

class SettingsOccasion: Codable, Identifiable, ObservableObject, Named {
    static let baseName = String(localized: "My occasion")
    var id: UUID = .init()
    @Published var name: String = baseName
    @Published var observance: String = ""
    @Published var sceneId: UUID?
    @Published var slokaId: UUID?
    @Published var title: String = ""
    @Published var description: String = ""

    init() {}

    enum CodingKeys: CodingKey {
        case id
        case name
        case observance
        case sceneId
        case slokaId
        case title
        case description
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try container.encode(.name, name)
        try container.encode(.observance, observance)
        try container.encode(.sceneId, sceneId)
        try container.encode(.slokaId, slokaId)
        try container.encode(.title, title)
        try container.encode(.description, description)
    }

    required init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = container.decode(.id, UUID.self, .init())
        name = container.decode(.name, String.self, Self.baseName)
        observance = container.decode(.observance, String.self, "")
        sceneId = container.decode(.sceneId, UUID?.self, nil)
        slokaId = container.decode(.slokaId, UUID?.self, nil)
        title = container.decode(.title, String.self, "")
        description = container.decode(.description, String.self, "")
    }
}
