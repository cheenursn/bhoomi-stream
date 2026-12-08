import SwiftUI

enum KeywordHelpTarget {
    case title
    case description
    case overlay
}

struct OverlayKeyword: Identifiable {
    let keyword: String
    let description: String

    var id: String {
        keyword
    }
}

struct OverlayKeywordGroup: Identifiable {
    let name: String
    var note: String?
    let keywords: [OverlayKeyword]

    var id: String {
        name
    }
}

private let panchangamKeywordItems: [PanchangamItem] = [
    .tamildate,
    .varam,
    .observance,
    .tithi,
    .nakshatram,
    .paksham,
    .tamilyear,
    .yogam,
    .karanam,
    .rahukalam,
    .yamagandam,
    .kuligai,
    .sunrise,
    .sunset,
]

let overlayKeywordGroups: [OverlayKeywordGroup] = [
    OverlayKeywordGroup(name: String(localized: "Time"), keywords: [
        OverlayKeyword(keyword: "{time}", description: String(localized: "Time with seconds")),
        OverlayKeyword(keyword: "{shortTime}", description: String(localized: "Time without seconds")),
        OverlayKeyword(keyword: "{date}", description: String(localized: "Date")),
        OverlayKeyword(keyword: "{fullDate}", description: String(localized: "Full date")),
        OverlayKeyword(keyword: "{timer}", description: String(localized: "Countdown timer")),
        OverlayKeyword(keyword: "{stopwatch}", description: String(localized: "Stopwatch")),
        OverlayKeyword(keyword: "{lapTimes}", description: String(localized: "Lap times")),
    ]),
    OverlayKeywordGroup(name: String(localized: "Place"),
                        note: String(localized: "Needs location access."),
                        keywords: [
                            OverlayKeyword(keyword: "{city}", description: String(localized: "City")),
                            OverlayKeyword(keyword: "{area}", description: String(localized: "Area")),
                            OverlayKeyword(keyword: "{neighborhood}", description: String(localized: "Neighborhood")),
                            OverlayKeyword(keyword: "{state}", description: String(localized: "State")),
                            OverlayKeyword(keyword: "{country}", description: String(localized: "Country")),
                            OverlayKeyword(keyword: "{countryFlag}", description: String(localized: "Country flag")),
                        ]),
    OverlayKeywordGroup(name: String(localized: "Weather"),
                        note: String(localized: "Needs location access."),
                        keywords: [
                            OverlayKeyword(keyword: "{conditions}", description: String(localized: "Weather conditions")),
                            OverlayKeyword(keyword: "{temperature}", description: String(localized: "Temperature")),
                            OverlayKeyword(keyword: "{feelsLikeTemperature}",
                                           description: String(localized: "Feels like temperature")),
                            OverlayKeyword(keyword: "{wind}", description: String(localized: "Wind")),
                        ]),
    OverlayKeywordGroup(name: String(localized: "Movement"),
                        note: String(localized: "Speed, distance and altitude need location access."),
                        keywords: [
                            OverlayKeyword(keyword: "{speed}", description: String(localized: "Speed")),
                            OverlayKeyword(keyword: "{averageSpeed}", description: String(localized: "Average speed")),
                            OverlayKeyword(keyword: "{distance}", description: String(localized: "Distance")),
                            OverlayKeyword(keyword: "{splitDistance}", description: String(localized: "Split distance")),
                            OverlayKeyword(keyword: "{altitude}", description: String(localized: "Altitude")),
                            OverlayKeyword(keyword: "{altitudeAscent}", description: String(localized: "Total climb")),
                            OverlayKeyword(keyword: "{altitudeDescent}", description: String(localized: "Total descent")),
                            OverlayKeyword(keyword: "{splitAltitudeAscent}",
                                           description: String(localized: "Split climb")),
                            OverlayKeyword(keyword: "{splitAltitudeDescent}",
                                           description: String(localized: "Split descent")),
                            OverlayKeyword(keyword: "{slope}", description: String(localized: "Slope")),
                            OverlayKeyword(keyword: "{gForce}", description: String(localized: "G-force")),
                            OverlayKeyword(keyword: "{gForceRecentMax}",
                                           description: String(localized: "Recent maximum G-force")),
                            OverlayKeyword(keyword: "{gForceMax}", description: String(localized: "Maximum G-force")),
                        ]),
    OverlayKeywordGroup(name: String(localized: "Stream"), keywords: [
        OverlayKeyword(keyword: "{bitrate}", description: String(localized: "Bitrate")),
        OverlayKeyword(keyword: "{bitrateAndTotal}", description: String(localized: "Bitrate and total sent")),
        OverlayKeyword(keyword: "{resolution}", description: String(localized: "Resolution")),
        OverlayKeyword(keyword: "{fps}", description: String(localized: "FPS")),
        OverlayKeyword(keyword: "{bonding}", description: String(localized: "Bonding")),
        OverlayKeyword(keyword: "{muted}", description: String(localized: "Shown when muted")),
        OverlayKeyword(keyword: "{systemMonitor}", description: String(localized: "CPU and memory")),
        OverlayKeyword(keyword: "{debugOverlay}", description: String(localized: "Debug information")),
    ]),
    OverlayKeywordGroup(name: String(localized: "Audience"), keywords: [
        OverlayKeyword(keyword: "{latestFollower}", description: String(localized: "Latest follower")),
        OverlayKeyword(keyword: "{latestSubscriber}", description: String(localized: "Latest subscriber")),
    ]),
    OverlayKeywordGroup(name: String(localized: "Speech and extras"), keywords: [
        OverlayKeyword(keyword: "{sloka}", description: String(localized: "Sloka verse being shown")),
        OverlayKeyword(keyword: "{subtitles}", description: String(localized: "Subtitles of what you say")),
        OverlayKeyword(keyword: "{checkbox}", description: String(localized: "Checkbox")),
        OverlayKeyword(keyword: "{rating}", description: String(localized: "Star rating")),
        OverlayKeyword(keyword: "{browserTitle}", description: String(localized: "Browser page title")),
    ]),
    OverlayKeywordGroup(name: String(localized: "Fitness"),
                        note: String(localized: "Needs an Apple Watch or a connected workout device."),
                        keywords: [
                            OverlayKeyword(keyword: "{heartRate}", description: String(localized: "Heart rate")),
                            OverlayKeyword(keyword: "{stepCount}", description: String(localized: "Steps")),
                            OverlayKeyword(keyword: "{activeEnergyBurned}",
                                           description: String(localized: "Active energy burned")),
                            OverlayKeyword(keyword: "{power}", description: String(localized: "Power")),
                            OverlayKeyword(keyword: "{workoutDistance}",
                                           description: String(localized: "Workout distance")),
                            OverlayKeyword(keyword: "{runningPace}", description: String(localized: "Running pace")),
                            OverlayKeyword(keyword: "{runningCadence}",
                                           description: String(localized: "Running cadence")),
                            OverlayKeyword(keyword: "{runningDistance}",
                                           description: String(localized: "Running distance")),
                            OverlayKeyword(keyword: "{cyclingPower}", description: String(localized: "Cycling power")),
                            OverlayKeyword(keyword: "{cyclingCadence}",
                                           description: String(localized: "Cycling cadence")),
                            OverlayKeyword(keyword: "{cyclingSpeed}", description: String(localized: "Cycling speed")),
                        ]),
    OverlayKeywordGroup(name: String(localized: "Tesla"),
                        note: String(localized: "Needs a connected Tesla."),
                        keywords: [
                            OverlayKeyword(keyword: "{teslaDrive}", description: String(localized: "Drive state")),
                            OverlayKeyword(keyword: "{teslaBatteryLevel}",
                                           description: String(localized: "Battery level")),
                            OverlayKeyword(keyword: "{teslaMedia}", description: String(localized: "Media playing")),
                        ]),
]

func panchangamKeyword(_ item: PanchangamItem, _ language: PanchangamLanguage) -> String {
    let name = switch item {
    case .tamildate:
        "tamilDate"
    case .tamilyear:
        "tamilYear"
    default:
        item.rawValue
    }
    return language == .english ? "{\(name):en}" : "{\(name)}"
}

func panchangamKeywordName(_ item: PanchangamItem) -> String {
    switch item {
    case .observance:
        String(localized: "Observance")
    case .tithi:
        String(localized: "Tithi")
    case .nakshatram:
        String(localized: "Nakshatram")
    case .yogam:
        String(localized: "Yogam")
    case .karanam:
        String(localized: "Karanam")
    default:
        item.toString()
    }
}

func appendKeyword(_ keyword: String, to text: String, target: KeywordHelpTarget) -> String {
    guard !text.trim().isEmpty else {
        return keyword
    }
    switch target {
    case .title:
        return "\(text.trim()) | \(keyword)"
    case .description, .overlay:
        return text.last?.isWhitespace == true ? text + keyword : "\(text) \(keyword)"
    }
}

private struct KeywordRowView: View {
    let keyword: String
    let name: String
    let example: String?
    let onAdd: () -> Void

    var body: some View {
        Button {
            onAdd()
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(keyword)
                        .font(.body.monospaced())
                        .foregroundStyle(.primary)
                    Text(name)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if let example {
                        Text(example)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                Image(systemName: "plus.circle")
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct KeywordHelpView: View {
    @EnvironmentObject var model: Model
    let target: KeywordHelpTarget
    @Binding var text: String
    let onAdd: () -> Void
    @State private var language: PanchangamLanguage = .tamil
    @State private var day: PanchangamDay?

    private func add(_ keyword: String) {
        text = appendKeyword(keyword, to: text, target: target)
        onAdd()
    }

    private func example(_ keyword: String, _ item: PanchangamItem) -> String? {
        guard let day else {
            return nil
        }
        let now = Date()
        let value = switch target {
        case .title:
            makeYouTubeTitle(template: keyword, day: day, date: now, fallback: "")
        case .description:
            makeYouTubeDescription(template: keyword, day: day, date: now)
        case .overlay:
            formatPanchangam(day, item, language, now: now)
        }
        return value.isEmpty ? String(localized: "Now: empty") : String(localized: "Now: \(value)")
    }

    private func panchangamFooter() -> String {
        switch target {
        case .title, .description:
            String(localized: "An observance that traditions may date differently is left out.")
        case .overlay:
            String(localized: "The observance is hidden on days without one.")
        }
    }

    var body: some View {
        Form {
            Section {
                Text(text.isEmpty ? String(localized: "Empty") : text)
                    .foregroundStyle(text.isEmpty ? .secondary : .primary)
            } header: {
                Text("Your text")
            } footer: {
                Text("Tap a keyword to add it. You can also type it, with the curly brackets.")
            }
            Section {
                Picker("Language", selection: $language) {
                    Text("Tamil").tag(PanchangamLanguage.tamil)
                    Text("English").tag(PanchangamLanguage.english)
                }
                .pickerStyle(.segmented)
                ForEach(panchangamKeywordItems, id: \.self) { item in
                    let keyword = panchangamKeyword(item, language)
                    KeywordRowView(keyword: keyword,
                                   name: panchangamKeywordName(item),
                                   example: example(keyword, item))
                    {
                        add(keyword)
                    }
                }
            } header: {
                Text("Panchangam")
            } footer: {
                Text(panchangamFooter())
            }
            switch target {
            case .title, .description:
                Section {
                    KeywordRowView(keyword: "{date}",
                                   name: String(localized: "Date"),
                                   example: String(localized: "Now: \(makeYouTubeTitle(template: "{date}", day: nil, date: Date(), fallback: ""))"))
                    {
                        add("{date}")
                    }
                } header: {
                    Text("Time")
                } footer: {
                    Text("Other overlay keywords, such as {city}, don't work on YouTube.")
                }
            case .overlay:
                ForEach(overlayKeywordGroups) { group in
                    Section {
                        ForEach(group.keywords) { keyword in
                            KeywordRowView(keyword: keyword.keyword, name: keyword.description, example: nil) {
                                add(keyword.keyword)
                            }
                        }
                    } header: {
                        Text(group.name)
                    } footer: {
                        if let note = group.note {
                            Text(note)
                        }
                    }
                }
            }
        }
        .navigationTitle("Keywords")
        .onAppear {
            model.panchangamManager.day(at: Date(), location: model.locationManager.getLatestKnownLocation()) {
                day = $0
            }
        }
    }
}

struct KeywordHelpLinkView: View {
    let target: KeywordHelpTarget
    @Binding var text: String
    var onAdd: () -> Void = {}

    var body: some View {
        NavigationLink {
            KeywordHelpView(target: target, text: $text, onAdd: onAdd)
        } label: {
            Label("Keywords you can use", systemImage: "questionmark.circle")
        }
    }
}
