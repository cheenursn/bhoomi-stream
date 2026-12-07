import SwiftUI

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

    var body: some View {
        if !hasYouTubePlaceholders(details.title) {
            Button {
                details.title = appendKeyword(youTubeTitlePanchangamSuffix, to: details.title, target: .title)
            } label: {
                Label("Add Tamil date and observance", systemImage: "wand.and.stars")
            }
        }
        KeywordHelpLinkView(target: .title, text: $details.title)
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
        KeywordHelpLinkView(target: .description, text: $details.description)
    }
}
