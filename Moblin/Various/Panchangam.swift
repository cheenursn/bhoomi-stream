import CoreLocation
import Foundation
import JavaScriptCore

private let srirangam = CLLocation(latitude: 10.8627, longitude: 78.6897)
private let recomputeDistance: CLLocationDistance = 25000
let panchangamOverlayFormat = "{tamilDate} · {varam}\n{tithi}\n{nakshatram}"

struct PanchangamName: Decodable, Equatable {
    let en: String
    let ta: String
}

struct PanchangamSegment: Decodable, Equatable {
    let start: Double
    let end: Double
    let en: String
    let ta: String
    let pakshaEn: String?
    let pakshaTa: String?
}

struct PanchangamSpan: Decodable, Equatable {
    let start: Double
    let end: Double
}

struct PanchangamObservance: Decodable, Equatable {
    let kind: String
    let tradition: String
    let approx: Bool
    let en: String
    let ta: String
    let time: Double?
    let timeLabelEn: String?
    let timeLabelTa: String?
}

struct PanchangamDay: Decodable, Equatable {
    let basis: String
    let sunrise: Double
    let sunset: Double
    let nextSunrise: Double
    let vara: PanchangamName
    let tithis: [PanchangamSegment]
    let nakshatras: [PanchangamSegment]
    let yogas: [PanchangamSegment]
    let karanas: [PanchangamSegment]
    let month: PanchangamName
    let monthDay: Int
    let samvatsara: PanchangamName
    let rahuKalam: PanchangamSpan
    let yamagandam: PanchangamSpan
    let gulikai: PanchangamSpan
    let observances: [PanchangamObservance]?

    func contains(_ date: Date) -> Bool {
        let time = date.timeIntervalSince1970 * 1000
        return time >= sunrise && time < nextSunrise
    }
}

enum PanchangamItem: String, CaseIterable {
    case observance
    case tithi
    case nakshatram
    case yogam
    case karanam
    case paksham
    case varam
    case tamildate
    case tamilyear
    case rahukalam
    case yamagandam
    case kuligai
    case sunrise
    case sunset

    func toString() -> String {
        switch self {
        case .observance:
            String(localized: "Today's observances, such as Ekadasi or a thirunakshatram. Empty on other days.")
        case .tithi:
            String(localized: "Tithi in force now, with its end time")
        case .nakshatram:
            String(localized: "Nakshatram in force now, with its end time")
        case .yogam:
            String(localized: "Yogam in force now, with its end time")
        case .karanam:
            String(localized: "Karanam in force now, with its end time")
        case .paksham:
            String(localized: "Paksham")
        case .varam:
            String(localized: "Weekday")
        case .tamildate:
            String(localized: "Tamil month and date")
        case .tamilyear:
            String(localized: "Tamil year")
        case .rahukalam:
            String(localized: "Rahu kalam")
        case .yamagandam:
            String(localized: "Yamagandam")
        case .kuligai:
            String(localized: "Kuligai")
        case .sunrise:
            String(localized: "Sunrise")
        case .sunset:
            String(localized: "Sunset")
        }
    }
}

enum PanchangamLanguage {
    case tamil
    case english
}

private func panchangamTime(_ milliseconds: Double, _ timeZone: TimeZone) -> String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = timeZone
    formatter.dateFormat = "HH:mm"
    return formatter.string(from: Date(timeIntervalSince1970: milliseconds / 1000))
}

func panchangamSegmentInForce(_ segments: [PanchangamSegment], at date: Date) -> PanchangamSegment? {
    let time = date.timeIntervalSince1970 * 1000
    if let segment = segments.first(where: { time >= $0.start && time < $0.end }) {
        return segment
    }
    guard let first = segments.first else {
        return nil
    }
    return time < first.start ? first : segments.last
}

private func formatSegment(_ segment: PanchangamSegment?,
                           _ language: PanchangamLanguage,
                           _ timeZone: TimeZone) -> String
{
    guard let segment else {
        return "-"
    }
    let end = panchangamTime(segment.end, timeZone)
    switch language {
    case .tamil:
        return "\(segment.ta) \(end) வரை"
    case .english:
        return "\(segment.en) till \(end)"
    }
}

private func formatSpan(_ span: PanchangamSpan, _ timeZone: TimeZone) -> String {
    "\(panchangamTime(span.start, timeZone))–\(panchangamTime(span.end, timeZone))"
}

private func pick(_ name: PanchangamName, _ language: PanchangamLanguage) -> String {
    language == .tamil ? name.ta : name.en
}

func formatObservance(_ observance: PanchangamObservance,
                      _ language: PanchangamLanguage,
                      _ timeZone: TimeZone) -> String
{
    var text: String
    switch language {
    case .tamil:
        text = observance.kind == "thirunakshatram" ? "\(observance.ta) திருநக்ஷத்திரம்" : observance.ta
        switch observance.tradition {
        case "ahobila":
            text += " (அஹோபில மடம்)"
        case "andavan":
            text += " (ஆண்டவன் ஆச்ரமம்)"
        default:
            break
        }
        if let time = observance.time, let label = observance.timeLabelTa {
            let until = observance.kind == "paranai" ? " வரை" : ""
            text += ", \(label) \(panchangamTime(time, timeZone))\(until)"
        }
    case .english:
        text = observance.kind == "thirunakshatram" ? "\(observance.en) Thirunakshatram" : observance.en
        switch observance.tradition {
        case "ahobila":
            text += " (Ahobila Mutt)"
        case "andavan":
            text += " (Andavan Ashramam)"
        default:
            break
        }
        if let time = observance.time, let label = observance.timeLabelEn {
            text += ", \(label) \(panchangamTime(time, timeZone))"
        }
    }
    return text
}

func formatPanchangam(_ day: PanchangamDay?,
                      _ item: PanchangamItem,
                      _ language: PanchangamLanguage,
                      now: Date,
                      timeZone: TimeZone = .current) -> String
{
    guard let day else {
        return item == .observance ? "" : "-"
    }
    switch item {
    case .observance:
        return (day.observances ?? [])
            .map { formatObservance($0, language, timeZone) }
            .joined(separator: " · ")
    case .tithi:
        return formatSegment(panchangamSegmentInForce(day.tithis, at: now), language, timeZone)
    case .nakshatram:
        return formatSegment(panchangamSegmentInForce(day.nakshatras, at: now), language, timeZone)
    case .yogam:
        return formatSegment(panchangamSegmentInForce(day.yogas, at: now), language, timeZone)
    case .karanam:
        return formatSegment(panchangamSegmentInForce(day.karanas, at: now), language, timeZone)
    case .paksham:
        let tithi = panchangamSegmentInForce(day.tithis, at: now)
        return (language == .tamil ? tithi?.pakshaTa : tithi?.pakshaEn) ?? "-"
    case .varam:
        return pick(day.vara, language)
    case .tamildate:
        return "\(pick(day.month, language)) \(day.monthDay)"
    case .tamilyear:
        return pick(day.samvatsara, language)
    case .rahukalam:
        return formatSpan(day.rahuKalam, timeZone)
    case .yamagandam:
        return formatSpan(day.yamagandam, timeZone)
    case .kuligai:
        return formatSpan(day.gulikai, timeZone)
    case .sunrise:
        return panchangamTime(day.sunrise, timeZone)
    case .sunset:
        return panchangamTime(day.sunset, timeZone)
    }
}

final class PanchangamEngine {
    private let context: JSContext
    private let function: JSValue

    init?() {
        guard let url = Bundle.main.url(forResource: "panchangam", withExtension: "js"),
              let script = try? String(contentsOf: url, encoding: .utf8),
              let context = JSContext()
        else {
            return nil
        }
        context.exceptionHandler = { _, exception in
            logger.info("panchangam: Script error: \(exception?.toString() ?? "")")
        }
        context.evaluateScript(script)
        guard let function = context.objectForKeyedSubscript("bhoomiPanchangam"), !function.isUndefined else {
            return nil
        }
        self.context = context
        self.function = function
    }

    func compute(location: CLLocation, timeZone: TimeZone, now: Date) -> PanchangamDay? {
        let result = function.call(withArguments: [
            location.coordinate.latitude,
            location.coordinate.longitude,
            timeZone.identifier,
            now.timeIntervalSince1970 * 1000,
            "vakya",
        ])
        guard let json = result?.toString(), let data = json.data(using: .utf8) else {
            return nil
        }
        return try? JSONDecoder().decode(PanchangamDay.self, from: data)
    }
}

@MainActor
final class PanchangamManager {
    private var day: PanchangamDay?
    private var dayLocation: CLLocation?
    private var computing = false
    private var lastAttempt: Date?
    private let queue = DispatchQueue(label: "com.eerimoq.moblin.panchangam")
    nonisolated(unsafe) private var engine: PanchangamEngine?

    func latest(now: Date, location: CLLocation?) -> PanchangamDay? {
        let location = location ?? srirangam
        if needsCompute(now: now, location: location) {
            compute(now: now, location: location)
        }
        guard let day, day.contains(now) else {
            return nil
        }
        return day
    }

    func day(at date: Date,
             location: CLLocation?,
             onCompleted: @escaping @MainActor (PanchangamDay?) -> Void)
    {
        let location = location ?? srirangam
        if let day, let dayLocation, day.contains(date), dayLocation.distance(from: location) <= recomputeDistance {
            onCompleted(day)
            return
        }
        let timeZone = TimeZone.current
        queue.async {
            if self.engine == nil {
                self.engine = PanchangamEngine()
            }
            let day = self.engine?.compute(location: location, timeZone: timeZone, now: date)
            DispatchQueue.main.async {
                onCompleted(day)
            }
        }
    }

    func days(from date: Date,
              count: Int,
              location: CLLocation?,
              onCompleted: @escaping @MainActor ([PanchangamDay]) -> Void)
    {
        let location = location ?? srirangam
        let timeZone = TimeZone.current
        queue.async {
            if self.engine == nil {
                self.engine = PanchangamEngine()
            }
            var days: [PanchangamDay] = []
            for index in 0 ..< count {
                let date = date.addingTimeInterval(Double(index) * 86400)
                if let day = self.engine?.compute(location: location, timeZone: timeZone, now: date) {
                    days.append(day)
                }
            }
            DispatchQueue.main.async {
                onCompleted(days)
            }
        }
    }

    private func needsCompute(now: Date, location: CLLocation) -> Bool {
        guard !computing else {
            return false
        }
        if let lastAttempt, now.timeIntervalSince(lastAttempt) < 60 {
            return false
        }
        guard let day, let dayLocation else {
            return true
        }
        return !day.contains(now) || dayLocation.distance(from: location) > recomputeDistance
    }

    private func compute(now: Date, location: CLLocation) {
        computing = true
        lastAttempt = now
        let timeZone = TimeZone.current
        queue.async {
            if self.engine == nil {
                self.engine = PanchangamEngine()
            }
            let day = self.engine?.compute(location: location, timeZone: timeZone, now: now)
            DispatchQueue.main.async {
                self.computing = false
                if let day {
                    self.day = day
                    self.dayLocation = location
                } else {
                    logger.info("panchangam: Could not compute")
                }
            }
        }
    }
}
