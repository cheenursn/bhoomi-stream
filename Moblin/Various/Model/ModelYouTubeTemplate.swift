import Foundation

let youTubeTitleMaximumLength = 100
let youTubeTitlePanchangamSuffix = "{tamilDate} | {observance}"
let youTubeDescriptionPanchangam = """
{tamilYear} · {tamilDate} · {varam}
{tithi}
{nakshatram}
{observance}
"""
private let youTubeDescriptionMaximumBytes = 5000
private let emptyMarker = "\u{0}"

struct YouTubeBroadcastText: Equatable {
    let title: String
    let description: String
}

private enum YouTubePlaceholder {
    case date
    case panchangam(PanchangamItem, PanchangamLanguage)
}

private func parsePlaceholder(_ name: Substring, _ language: Substring?) -> YouTubePlaceholder? {
    let name = name.lowercased()
    if name == "date", language == nil {
        return .date
    }
    guard let item = PanchangamItem(rawValue: name) else {
        return nil
    }
    return .panchangam(item, language?.lowercased() == "en" ? .english : .tamil)
}

private func replacePlaceholders(_ template: String, _ value: (YouTubePlaceholder) -> String) -> String {
    template.replacing(/{([A-Za-z]+)(?::(en|ta|EN|TA))?}/) { match in
        guard let placeholder = parsePlaceholder(match.output.1, match.output.2) else {
            return String(match.output.0)
        }
        let text = value(placeholder)
        return text.isEmpty ? emptyMarker : text
    }
}

func hasYouTubePlaceholders(_ template: String) -> Bool {
    template.matches(of: /{([A-Za-z]+)(?::(en|ta|EN|TA))?}/).contains {
        parsePlaceholder($0.output.1, $0.output.2) != nil
    }
}

private func formatYouTubeDate(_ date: Date, _ timeZone: TimeZone) -> String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = timeZone
    formatter.dateFormat = "d MMM yyyy"
    return formatter.string(from: date)
}

private func titleObservances(_ day: PanchangamDay, _ language: PanchangamLanguage) -> [String] {
    (day.observances ?? []).filter { !$0.approx }.map { observance in
        let name = language == .tamil ? observance.ta : observance.en
        guard observance.kind == "thirunakshatram" else {
            return name
        }
        return language == .tamil ? "\(name) திருநக்ஷத்திரம்" : "\(name) Thirunakshatram"
    }
}

private func titleValue(_ item: PanchangamItem,
                        _ language: PanchangamLanguage,
                        _ day: PanchangamDay?,
                        _ date: Date,
                        _ timeZone: TimeZone,
                        _ maximumObservances: Int) -> String
{
    guard let day else {
        return ""
    }
    let segments: [PanchangamSegment]
    switch item {
    case .observance:
        return titleObservances(day, language).prefix(maximumObservances).joined(separator: ", ")
    case .tithi:
        segments = day.tithis
    case .nakshatram:
        segments = day.nakshatras
    case .yogam:
        segments = day.yogas
    case .karanam:
        segments = day.karanas
    default:
        return formatPanchangam(day, item, language, now: date, timeZone: timeZone)
    }
    let segment = panchangamSegmentInForce(segments, at: date)
    return (language == .tamil ? segment?.ta : segment?.en) ?? ""
}

private func descriptionValue(_ item: PanchangamItem,
                              _ language: PanchangamLanguage,
                              _ day: PanchangamDay?,
                              _ date: Date,
                              _ timeZone: TimeZone) -> String
{
    guard let day else {
        return ""
    }
    guard item == .observance else {
        return formatPanchangam(day, item, language, now: date, timeZone: timeZone)
    }
    return (day.observances ?? [])
        .filter { !$0.approx }
        .map { formatObservance($0, language, timeZone) }
        .joined(separator: " · ")
}

private func removeEmptyParts(_ text: String) -> String {
    text.replacing(/\(\s*\x{0}\s*\)/, with: emptyMarker)
        .replacing(/\s*[|·•–—,:\-]\s*\x{0}/, with: "")
        .replacing(/\x{0}\s*[|·•–—,:\-]\s*/, with: "")
        .replacing(emptyMarker, with: "")
        .replacing(/\s+/, with: " ")
        .trim()
}

private func removeUnsupportedCharacters(_ text: String) -> String {
    text.replacing(/[<>]/, with: "")
}

private func truncate(_ text: String, _ fits: (String) -> Bool) -> String {
    var text = text
    while !fits(text) {
        text.removeLast()
    }
    return text.trim()
}

func makeYouTubeTitle(template: String,
                      day: PanchangamDay?,
                      date: Date,
                      fallback: String,
                      timeZone: TimeZone = .current) -> String
{
    let template = removeUnsupportedCharacters(template)
    let fits: (String) -> Bool = { $0.utf16.count <= youTubeTitleMaximumLength }
    var title = ""
    for count in stride(from: day?.observances?.count ?? 0, through: 0, by: -1) {
        title = removeEmptyParts(replacePlaceholders(template) { placeholder in
            switch placeholder {
            case .date:
                formatYouTubeDate(date, timeZone)
            case let .panchangam(item, language):
                titleValue(item, language, day, date, timeZone, count)
            }
        })
        if fits(title) {
            break
        }
    }
    return truncate(title.isEmpty ? removeUnsupportedCharacters(fallback) : title, fits)
}

func makeYouTubeDescription(template: String,
                            day: PanchangamDay?,
                            date: Date,
                            timeZone: TimeZone = .current) -> String
{
    guard hasYouTubePlaceholders(template) else {
        return template
    }
    let text = template.split(separator: "\n", omittingEmptySubsequences: false).compactMap { line -> String? in
        let replaced = replacePlaceholders(String(line)) { placeholder in
            switch placeholder {
            case .date:
                formatYouTubeDate(date, timeZone)
            case let .panchangam(item, language):
                descriptionValue(item, language, day, date, timeZone)
            }
        }
        guard replaced.contains(emptyMarker) else {
            return replaced
        }
        let cleaned = removeEmptyParts(replaced)
        return cleaned.isEmpty ? nil : cleaned
    }.joined(separator: "\n")
    return truncate(text) { $0.utf8.count <= youTubeDescriptionMaximumBytes }
}

extension Model {
    func makeYouTubeBroadcastText(details: YouTubeBroadcastDetails,
                                  date: Date,
                                  onCompleted: @escaping @MainActor (YouTubeBroadcastText) -> Void)
    {
        let title = details.title
        let description = details.description
        let finish: @MainActor (PanchangamDay?) -> Void = { day in
            onCompleted(YouTubeBroadcastText(
                title: makeYouTubeTitle(template: title, day: day, date: date, fallback: "Live"),
                description: makeYouTubeDescription(template: description, day: day, date: date)
            ))
        }
        guard hasYouTubePlaceholders(title) || hasYouTubePlaceholders(description) else {
            finish(nil)
            return
        }
        panchangamManager.day(at: date,
                              location: locationManager.getLatestKnownLocation(),
                              onCompleted: finish)
    }
}
