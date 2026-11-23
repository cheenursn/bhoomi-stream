import SwiftUI

class SettingsWidgetImageFill: Codable, ObservableObject {
    @Published var originalImageId: UUID?
    @Published var zoom: Double = 1
    @Published var panX: Double = 0
    @Published var panY: Double = 0

    init() {}

    enum CodingKeys: CodingKey {
        case originalImageId
        case zoom
        case panX
        case panY
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.originalImageId, originalImageId)
        try container.encode(.zoom, zoom)
        try container.encode(.panX, panX)
        try container.encode(.panY, panY)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        originalImageId = container.decode(.originalImageId, UUID?.self, nil)
        zoom = container.decode(.zoom, Double.self, 1)
        panX = container.decode(.panX, Double.self, 0)
        panY = container.decode(.panY, Double.self, 0)
    }

    func drawRect(imageSize: CGSize, frameSize: CGSize) -> CGRect {
        let scale = max(frameSize.width / imageSize.width, frameSize.height / imageSize.height) * zoom
        let size = CGSize(width: imageSize.width * scale, height: imageSize.height * scale)
        return CGRect(x: (frameSize.width - size.width) / 2 * (1 + panX),
                      y: (frameSize.height - size.height) / 2 * (1 + panY),
                      width: size.width,
                      height: size.height)
    }
}
