import Foundation

class SettingsSloka: Codable, Identifiable, ObservableObject, Named {
    static let baseName = String(localized: "My sloka")
    var id: UUID = .init()
    @Published var name: String = baseName
    @Published var text: String = ""

    init() {}

    enum CodingKeys: CodingKey {
        case id
        case name
        case text
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try container.encode(.name, name)
        try container.encode(.text, text)
    }

    required init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = container.decode(.id, UUID.self, .init())
        name = container.decode(.name, String.self, Self.baseName)
        text = container.decode(.text, String.self, "")
    }
}
