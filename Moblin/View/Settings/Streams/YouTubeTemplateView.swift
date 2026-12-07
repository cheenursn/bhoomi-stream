import SwiftUI

private let titleItems: [PanchangamItem] = [
    .tamildate,
    .varam,
    .observance,
    .tithi,
    .nakshatram,
    .paksham,
    .tamilyear,
]

private func itemName(_ item: PanchangamItem) -> String {
    switch item {
    case .tamildate:
        String(localized: "Tamil month and date")
    case .observance:
        String(localized: "Observance")
    case .tithi:
        String(localized: "Tithi")
    case .nakshatram:
        String(localized: "Nakshatram")
    default:
        item.toString()
    }
}

private func placeholderName(_ item: PanchangamItem) -> String {
    switch item {
    case .tamildate:
        "tamilDate"
    case .tamilyear:
        "tamilYear"
    default:
        item.rawValue
    }
}

struct YouTubeTitlePreviewView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var details: YouTubeBroadcastDetails
    let date: () -> Date
    @State private var title = ""

    private func update() {
        let template = details.title
        model.makeYouTubeBroadcastText(details: details, date: date()) { text in
            guard template == details.title else {
                return
            }
            title = text.title
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
            Text("\(title.utf16.count) of \(youTubeTitleMaximumLength) characters")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .onAppear {
            update()
        }
        .onChange(of: details.title) { _ in
            update()
        }
        .onChange(of: details.startNow) { _ in
            update()
        }
        .onChange(of: details.startTime) { _ in
            update()
        }
    }
}

struct YouTubeTitleTemplateView: View {
    @ObservedObject var details: YouTubeBroadcastDetails

    private func append(_ text: String) {
        let title = details.title.trim()
        details.title = title.isEmpty ? text : "\(title) | \(text)"
    }

    private func itemButtons(suffix: String) -> some View {
        ForEach(titleItems, id: \.self) { item in
            Button(itemName(item)) {
                append("{\(placeholderName(item))\(suffix)}")
            }
        }
    }

    var body: some View {
        if !hasYouTubePlaceholders(details.title) {
            Button {
                append(youTubeTitlePanchangamSuffix)
            } label: {
                Label("Add Tamil date and observance", systemImage: "wand.and.stars")
            }
        }
        Menu {
            Menu("Tamil") {
                itemButtons(suffix: "")
            }
            Menu("English") {
                itemButtons(suffix: ":en")
            }
            Button("Date") {
                append("{date}")
            }
        } label: {
            Label("Add to title", systemImage: "plus")
        }
        if hasYouTubePlaceholders(details.title) {
            YouTubeTitlePreviewView(details: details) {
                details.startNow ? Date() : details.startTime
            }
        }
    }
}

struct YouTubeDescriptionTemplateView: View {
    @ObservedObject var details: YouTubeBroadcastDetails

    var body: some View {
        if !hasYouTubePlaceholders(details.description) {
            Button {
                let description = details.description.trim()
                details.description = description.isEmpty
                    ? youTubeDescriptionPanchangam
                    : "\(description)\n\n\(youTubeDescriptionPanchangam)"
            } label: {
                Label("Add panchangam to description", systemImage: "wand.and.stars")
            }
        }
    }
}
