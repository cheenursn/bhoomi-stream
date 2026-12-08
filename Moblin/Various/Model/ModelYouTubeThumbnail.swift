import UIKit

private let thumbnailSize = CGSize(width: 1280, height: 720)
private let thumbnailAccentColor = UIColor(red: 1, green: 0.82, blue: 0.35, alpha: 1)

enum YouTubeThumbnailDetails: String, Codable, CaseIterable {
    case off
    case tamil
    case english

    func toString() -> String {
        switch self {
        case .off:
            String(localized: "Off")
        case .tamil:
            String(localized: "Tamil")
        case .english:
            String(localized: "English")
        }
    }

    func language() -> PanchangamLanguage? {
        switch self {
        case .off:
            nil
        case .tamil:
            .tamil
        case .english:
            .english
        }
    }
}

struct YouTubeThumbnailText: Equatable {
    let headline: String
    let subline: String
}

func makeYouTubeThumbnailText(day: PanchangamDay,
                              language: PanchangamLanguage,
                              date: Date,
                              timeZone: TimeZone = .current) -> YouTubeThumbnailText
{
    let tamilDate = formatPanchangam(day, .tamildate, language, now: date, timeZone: timeZone)
    let weekday = formatPanchangam(day, .varam, language, now: date, timeZone: timeZone)
    let civilDate = formatYouTubeDate(date, timeZone)
    let observances = titleObservances(day, language).prefix(2)
    guard !observances.isEmpty else {
        return YouTubeThumbnailText(headline: tamilDate, subline: "\(weekday) · \(civilDate)")
    }
    return YouTubeThumbnailText(headline: observances.joined(separator: "\n"),
                                subline: "\(tamilDate) · \(weekday) · \(civilDate)")
}

private func drawFilling(_ image: UIImage) {
    let scale = max(thumbnailSize.width / image.size.width, thumbnailSize.height / image.size.height)
    let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
    image.draw(in: CGRect(x: (thumbnailSize.width - size.width) / 2,
                          y: (thumbnailSize.height - size.height) / 2,
                          width: size.width,
                          height: size.height))
}

private func drawGradient(_ context: CGContext, colors: [UIColor], from startY: Double, to endY: Double) {
    guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                    colors: colors.map(\.cgColor) as CFArray,
                                    locations: nil)
    else {
        return
    }
    context.drawLinearGradient(gradient,
                               start: CGPoint(x: 0, y: startY),
                               end: CGPoint(x: 0, y: endY),
                               options: [])
}

private func fittedText(_ text: String,
                        color: UIColor,
                        weight: UIFont.Weight,
                        fontSizes: ClosedRange<Double>,
                        maximum: CGSize) -> (NSAttributedString, CGSize)
{
    var fontSize = fontSizes.upperBound
    while true {
        let string = NSAttributedString(string: text, attributes: [
            .font: UIFont.systemFont(ofSize: fontSize, weight: weight),
            .foregroundColor: color,
        ])
        let size = string.boundingRect(with: CGSize(width: maximum.width, height: .greatestFiniteMagnitude),
                                       options: [.usesLineFragmentOrigin, .usesFontLeading],
                                       context: nil).size
        if size.height <= maximum.height || fontSize <= fontSizes.lowerBound {
            return (string, CGSize(width: maximum.width, height: min(ceil(size.height), maximum.height)))
        }
        fontSize -= 4
    }
}

func renderYouTubeThumbnail(image: UIImage?, text: YouTubeThumbnailText?) -> UIImage {
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    format.opaque = true
    return UIGraphicsImageRenderer(size: thumbnailSize, format: format).image { context in
        if let image, image.size.width > 0, image.size.height > 0 {
            drawFilling(image)
        } else {
            drawGradient(context.cgContext,
                         colors: [UIColor(red: 0.6, green: 0.06, blue: 0.12, alpha: 1),
                                  UIColor(red: 0.25, green: 0.02, blue: 0.08, alpha: 1)],
                         from: 0,
                         to: thumbnailSize.height)
        }
        guard let text else {
            return
        }
        let margin = 48.0
        let width = thumbnailSize.width - 2 * margin
        let (subline, sublineSize) = fittedText(text.subline,
                                                color: .white,
                                                weight: .semibold,
                                                fontSizes: 24 ... 44,
                                                maximum: CGSize(width: width - 160, height: 60))
        let (headline, headlineSize) = fittedText(text.headline,
                                                  color: thumbnailAccentColor,
                                                  weight: .heavy,
                                                  fontSizes: 40 ... 100,
                                                  maximum: CGSize(width: width, height: 250))
        let sublineY = thumbnailSize.height - margin - sublineSize.height
        let headlineY = sublineY - 8 - headlineSize.height
        drawGradient(context.cgContext,
                     colors: [.black.withAlphaComponent(0), .black.withAlphaComponent(0.75),
                              .black.withAlphaComponent(0.85)],
                     from: headlineY - 140,
                     to: thumbnailSize.height)
        headline.draw(with: CGRect(origin: CGPoint(x: margin, y: headlineY), size: headlineSize),
                      options: [.usesLineFragmentOrigin, .usesFontLeading, .truncatesLastVisibleLine],
                      context: nil)
        subline.draw(with: CGRect(origin: CGPoint(x: margin, y: sublineY), size: sublineSize),
                     options: [.usesLineFragmentOrigin, .usesFontLeading, .truncatesLastVisibleLine],
                     context: nil)
        if let logo = UIImage(named: "BhoomiCreativesLogo") {
            let rect = CGRect(x: margin, y: margin - 8, width: 150, height: 150)
            context.cgContext.saveGState()
            UIBezierPath(ovalIn: rect).addClip()
            logo.draw(in: rect)
            context.cgContext.restoreGState()
            let ring = UIBezierPath(ovalIn: rect)
            ring.lineWidth = 5
            thumbnailAccentColor.setStroke()
            ring.stroke()
        }
    }
}

func youTubeThumbnailJpeg(_ image: UIImage) -> Data? {
    let resized = renderYouTubeThumbnail(image: image, text: nil)
    var quality = 0.9
    while quality > 0.3 {
        if let data = resized.jpegData(compressionQuality: quality), data.count < 2_000_000 {
            return data
        }
        quality -= 0.1
    }
    return resized.jpegData(compressionQuality: 0.3)
}

extension Model {
    func makeYouTubeThumbnail(details: YouTubeBroadcastDetails,
                              date: Date,
                              onCompleted: @escaping @MainActor (UIImage?) -> Void)
    {
        let image = details.thumbnail
        guard let language = details.thumbnailDetails.language() else {
            onCompleted(image)
            return
        }
        panchangamManager.day(at: date, location: locationManager.getLatestKnownLocation()) { day in
            guard let day else {
                onCompleted(image)
                return
            }
            let text = makeYouTubeThumbnailText(day: day, language: language, date: date)
            onCompleted(renderYouTubeThumbnail(image: image, text: text))
        }
    }
}
