import SwiftUI

private struct StreamMomentRowView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var moment: SettingsStreamMoment

    var body: some View {
        HStack {
            Text(moment.time.formatted(date: .omitted, time: .shortened))
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
            TextField("Title", text: $moment.title)
                .onSubmit {
                    model.storeSettings()
                }
        }
    }
}

struct StreamMomentsView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var stream: SettingsStream
    @State private var adding = false
    @State private var presentingClearConfirm = false

    var body: some View {
        let moments = model.currentMoments(stream: stream)
        let videoId = model.currentMomentsVideoId(stream: stream)
        if !moments.isEmpty {
            Section {
                ForEach(moments) { moment in
                    StreamMomentRowView(moment: moment)
                }
                .onDelete { offsets in
                    let ids = offsets.map { moments[$0].id }
                    stream.moments.removeAll { ids.contains($0.id) }
                    model.storeSettings()
                }
                if videoId.isEmpty {
                    Button {
                        UIPasteboard.general.string = model.localChaptersText(stream: stream)
                        model.makeToast(title: String(localized: "Chapters copied"))
                    } label: {
                        Label("Copy chapters", systemImage: "doc.on.doc")
                    }
                } else {
                    Button {
                        model.storeSettings()
                        adding = true
                        model.addYouTubeChapters(stream: stream, videoId: videoId) { ok in
                            adding = false
                            if ok {
                                model.makeToast(title: String(localized: "Chapters added to the YouTube description"))
                            } else {
                                model.makeErrorToast(title: String(localized: "Couldn't add chapters to YouTube"))
                            }
                        }
                    } label: {
                        HStack {
                            Label("Add chapters to YouTube description", systemImage: "list.bullet.rectangle")
                            if adding {
                                Spacer()
                                ProgressView()
                            }
                        }
                    }
                    .disabled(adding || !model.isYouTubeAccountSignedIn())
                }
                Button("Clear moments", role: .destructive) {
                    presentingClearConfirm = true
                }
                .confirmationDialog("Clear all moments?",
                                    isPresented: $presentingClearConfirm,
                                    titleVisibility: .visible)
                {
                    Button("Clear", role: .destructive) {
                        model.clearMoments(stream: stream)
                    }
                }
            } header: {
                Text("Moments")
            } footer: {
                if videoId.isEmpty {
                    Text("Times are from when the stream connected. Paste the chapters into your video description.")
                } else {
                    Text("Ending the broadcast adds these to the YouTube description as chapters. Rename them first, or add them again after renaming.")
                }
            }
        }
    }
}
