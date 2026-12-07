import SwiftUI

private struct ScheduledBroadcastRowView: View {
    @EnvironmentObject var model: Model
    let stream: SettingsStream
    let broadcast: SettingsYouTubeScheduledBroadcast
    @State private var presentingCancelConfirm = false
    @State private var cancelling = false

    private func cancel() {
        cancelling = true
        model.cancelScheduledYouTubeBroadcast(stream: stream, broadcast: broadcast) { ok in
            cancelling = false
            if ok {
                model.makeToast(title: String(localized: "Scheduled broadcast deleted"))
            } else {
                model.makeErrorToast(title: String(localized: "Couldn't delete the broadcast"),
                                     subTitle: String(localized: "Try again, or delete it in YouTube Studio."))
            }
        }
    }

    var body: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text(broadcast.title)
                Text(broadcast.startTime.formatted(date: .complete, time: .shortened))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            ShareLink(item: broadcast.url()) {
                Image(systemName: "square.and.arrow.up")
            }
            .buttonStyle(.borderless)
            if cancelling {
                ProgressView()
            } else {
                Button(role: .destructive) {
                    presentingCancelConfirm = true
                } label: {
                    Image(systemName: "trash")
                }
                .buttonStyle(.borderless)
            }
        }
        .confirmationDialog("Delete this broadcast from YouTube? The link you shared stops working.",
                            isPresented: $presentingCancelConfirm,
                            titleVisibility: .visible)
        {
            Button("Delete broadcast", role: .destructive) {
                cancel()
            }
        }
    }
}

private struct ScheduleBroadcastView: View {
    @EnvironmentObject var model: Model
    @Environment(\.dismiss) var dismiss
    let stream: SettingsStream
    @ObservedObject var details: YouTubeBroadcastDetails
    @StateObject private var observances = UpcomingObservances()
    @State private var startTime = defaultScheduleTime(now: Date())
    @State private var scheduling = false
    @State private var error: String?

    private func schedule() {
        scheduling = true
        error = nil
        model.scheduleYouTubeBroadcast(stream: stream, details: details, startTime: startTime) { scheduled, message in
            scheduling = false
            guard scheduled else {
                error = message
                return
            }
            if let message {
                model.makeErrorToast(title: String(localized: "Scheduled, with a problem"), subTitle: message)
            } else {
                model.makeToast(title: String(localized: "Scheduled on YouTube"),
                                subTitle: String(localized: "Share the link from Scheduled broadcasts."))
            }
            dismiss()
        }
    }

    var body: some View {
        Form {
            Section {
                DatePicker("Start time", selection: $startTime, in: Date()...)
                YouTubeTitlePreviewView(details: details) {
                    startTime
                }
                .id(startTime)
            } footer: {
                Text("The title is filled in for this time. The panchangam day begins at sunrise, so an earlier start uses the day before.")
            }
            Section {
                if scheduling {
                    HCenter {
                        ProgressView()
                    }
                } else {
                    TextButtonView("Schedule on YouTube") {
                        schedule()
                    }
                    .disabled(startTime <= Date())
                }
            } footer: {
                if let error {
                    Text(error)
                        .foregroundStyle(.red)
                } else {
                    Text("\(details.visibility.toString()). Uses this stream's description, thumbnail and options.")
                }
            }
            Section {
                ForEach(observances.items) { observance in
                    Button {
                        startTime = moveToDay(startTime, day: observance.date)
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(observance.tamil)
                                    .foregroundStyle(.primary)
                                Text(observance.english)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Text(observance.date.formatted(.dateTime.weekday().day().month()))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 0)
                            if Calendar.current.isDate(startTime, inSameDayAs: observance.date) {
                                Image(systemName: "checkmark")
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                if observances.searching {
                    HCenter {
                        ProgressView()
                    }
                }
            } header: {
                Text("Coming observances")
            } footer: {
                Text("Tap one to move the start to that day.")
            }
        }
        .navigationTitle("Schedule a broadcast")
        .onAppear {
            observances.search(model: model)
        }
        .onDisappear {
            observances.stop()
        }
    }
}

struct YouTubeScheduledBroadcastsView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var stream: SettingsStream
    let details: YouTubeBroadcastDetails
    let signedIn: Bool

    var body: some View {
        Section {
            ForEach(stream.youTubeScheduledBroadcasts) { broadcast in
                ScheduledBroadcastRowView(stream: stream, broadcast: broadcast)
            }
            NavigationLink {
                ScheduleBroadcastView(stream: stream, details: details)
            } label: {
                Label("Schedule a broadcast", systemImage: "calendar.badge.plus")
            }
            .disabled(!signedIn)
        } header: {
            Text("Scheduled broadcasts")
        } footer: {
            Text("They show as upcoming on your channel. When it's time, tap Go live and choose the scheduled broadcast.")
        }
        .onAppear {
            model.refreshScheduledYouTubeBroadcasts(stream: stream)
        }
    }
}
