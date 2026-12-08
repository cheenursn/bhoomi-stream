import Foundation

private let observanceSearchDays = 45

struct UpcomingObservance: Identifiable, Equatable {
    let date: Date
    let tamil: String
    let english: String

    var id: Date {
        date
    }
}

func dueScheduledBroadcast(_ broadcasts: [SettingsYouTubeScheduledBroadcast],
                           now: Date) -> SettingsYouTubeScheduledBroadcast?
{
    broadcasts
        .filter { now >= $0.startTime.addingTimeInterval(-3600) && now <= $0.startTime.addingTimeInterval(3 * 3600) }
        .min { abs($0.startTime.timeIntervalSince(now)) < abs($1.startTime.timeIntervalSince(now)) }
}

func updateScheduledBroadcasts(_ broadcasts: [SettingsYouTubeScheduledBroadcast],
                               from items: [YouTubeApiLiveBroadcast]) -> [SettingsYouTubeScheduledBroadcast]
{
    broadcasts.compactMap { broadcast in
        guard let item = items.first(where: { $0.id == broadcast.id }),
              !["complete", "revoked"].contains(item.status.lifeCycleStatus ?? "")
        else {
            return nil
        }
        var updated = broadcast
        updated.title = item.snippet.title
        if let startTime = parseYouTubeTime(item.snippet.scheduledStartTime) {
            updated.startTime = startTime
        }
        return updated
    }
}

func moveToDay(_ date: Date, day: Date, calendar: Calendar = .current) -> Date {
    let time = calendar.dateComponents([.hour, .minute], from: date)
    return calendar.date(bySettingHour: time.hour ?? 0, minute: time.minute ?? 0, second: 0, of: day) ?? date
}

func defaultScheduleTime(now: Date, calendar: Calendar = .current) -> Date {
    let tomorrow = calendar.date(byAdding: .day, value: 1, to: now) ?? now
    return calendar.date(bySettingHour: 18, minute: 0, second: 0, of: tomorrow) ?? tomorrow
}

@MainActor
final class UpcomingObservances: ObservableObject {
    @Published var items: [UpcomingObservance] = []
    @Published var searching = false
    private var generation = 0

    func stop() {
        generation += 1
        searching = false
    }

    func search(model: Model) {
        stop()
        items = []
        searching = true
        let noon = Calendar.current.date(bySettingHour: 12, minute: 0, second: 0, of: Date()) ?? Date()
        searchDay(model: model, noon: noon, offset: 0, generation: generation)
    }

    private func searchDay(model: Model, noon: Date, offset: Int, generation: Int) {
        guard generation == self.generation else {
            return
        }
        guard offset < observanceSearchDays,
              let date = Calendar.current.date(byAdding: .day, value: offset, to: noon)
        else {
            searching = false
            return
        }
        model.panchangamManager.day(at: date, location: model.locationManager.getLatestKnownLocation()) { day in
            guard generation == self.generation else {
                return
            }
            if let day {
                let english = titleObservances(day, .english)
                if !english.isEmpty {
                    self.items.append(UpcomingObservance(
                        date: date,
                        tamil: titleObservances(day, .tamil).joined(separator: ", "),
                        english: english.joined(separator: ", ")
                    ))
                }
            }
            self.searchDay(model: model, noon: noon, offset: offset + 1, generation: generation)
        }
    }
}

extension Model {
    func scheduleYouTubeBroadcast(stream: SettingsStream,
                                  details: YouTubeBroadcastDetails,
                                  startTime: Date,
                                  onCompleted: @escaping (Bool, String?) -> Void)
    {
        makeYouTubeBroadcastText(details: details, date: startTime) { text in
            self.getYouTubeApi(stream: self.youTubeAccount) { youTubeApi in
                guard let youTubeApi else {
                    onCompleted(false, String(localized: "Sign in under YouTube account first."))
                    return
                }
                youTubeApi.insertLiveBroadcast(details: details, text: text, startTime: startTime) { response in
                    guard case let .success(broadcast) = response else {
                        logger.info("youtube-schedule: Insert broadcast failed")
                        onCompleted(false, String(localized: "YouTube refused to create the broadcast."))
                        return
                    }
                    logger.info("youtube-schedule: Scheduled \(broadcast.id) at \(startTime)")
                    stream.youTubeScheduledBroadcasts.append(SettingsYouTubeScheduledBroadcast(
                        id: broadcast.id,
                        title: text.title,
                        startTime: startTime,
                        testFirst: details.testFirst
                    ))
                    stream.youTubeScheduledBroadcasts.sort { $0.startTime < $1.startTime }
                    self.storeSettings()
                    self.finishYouTubeBroadcast(youTubeApi: youTubeApi,
                                                videoId: broadcast.id,
                                                details: details,
                                                text: text,
                                                startTime: startTime)
                    {
                        onCompleted(true, $0)
                    }
                }
            }
        }
    }

    func refreshScheduledYouTubeBroadcasts(stream: SettingsStream) {
        let ids = stream.youTubeScheduledBroadcasts.prefix(5).map(\.id)
        guard !ids.isEmpty, isYouTubeAccountSignedIn() else {
            return
        }
        getYouTubeApi(stream: youTubeAccount) { youTubeApi in
            youTubeApi?.listLiveBroadcasts(ids: ids) { response in
                guard case let .success(response) = response else {
                    return
                }
                let known = stream.youTubeScheduledBroadcasts.filter { ids.contains($0.id) }
                let added = stream.youTubeScheduledBroadcasts.filter { !ids.contains($0.id) }
                let updated = (updateScheduledBroadcasts(known, from: response.items) + added)
                    .sorted { $0.startTime < $1.startTime }
                guard updated != stream.youTubeScheduledBroadcasts else {
                    return
                }
                stream.youTubeScheduledBroadcasts = updated
                self.storeSettings()
            }
        }
    }

    func cancelScheduledYouTubeBroadcast(stream: SettingsStream,
                                         broadcast: SettingsYouTubeScheduledBroadcast,
                                         onCompleted: @escaping (Bool) -> Void)
    {
        getYouTubeApi(stream: youTubeAccount) { youTubeApi in
            guard let youTubeApi else {
                onCompleted(false)
                return
            }
            youTubeApi.deleteLiveBroadcast(id: broadcast.id) { response in
                guard case .success = response else {
                    self.refreshScheduledYouTubeBroadcasts(stream: stream)
                    onCompleted(false)
                    return
                }
                self.removeScheduledYouTubeBroadcast(stream: stream, id: broadcast.id)
                onCompleted(true)
            }
        }
    }

    func openScheduledYouTubeBroadcast(stream: SettingsStream,
                                       broadcast: SettingsYouTubeScheduledBroadcast,
                                       onCompleted: @escaping (String?) -> Void)
    {
        getYouTubeApi(stream: youTubeAccount) { youTubeApi in
            guard let youTubeApi else {
                onCompleted(String(localized: "Sign in under YouTube account first."))
                return
            }
            self.releasePreviousYouTubeBroadcast(youTubeApi: youTubeApi, stream: stream) { released in
                guard released else {
                    onCompleted(String(localized: "Your previous broadcast is still open. End it in YouTube Studio."))
                    return
                }
                self.findYouTubeLiveStream(youTubeApi: youTubeApi, stream: stream) { liveStream, error in
                    guard let liveStream else {
                        onCompleted(error)
                        return
                    }
                    youTubeApi.bindLiveBroadcast(boardcastId: broadcast.id, streamId: liveStream.id) { bound in
                        logger.info("youtube-schedule: Bind \(broadcast.id) to \(liveStream.id) \(bound)")
                        guard bound else {
                            onCompleted(String(localized: "YouTube couldn't open it. It may have been deleted."))
                            return
                        }
                        stream.youTubeBroadcast.testFirst = broadcast.testFirst
                        self.useYouTubeBroadcast(stream: stream, id: broadcast.id)
                        self.removeScheduledYouTubeBroadcast(stream: stream, id: broadcast.id)
                        onCompleted(nil)
                    }
                }
            }
        }
    }

    private func releasePreviousYouTubeBroadcast(youTubeApi: YouTubeApi,
                                                 stream: SettingsStream,
                                                 onCompleted: @escaping (Bool) -> Void)
    {
        guard let videoId = stream.getYouTubeVideoIds().last else {
            onCompleted(true)
            return
        }
        youTubeApi.getLiveBroadcast(id: videoId) { previous in
            switch previous?.status.lifeCycleStatus {
            case "live", "liveStarting":
                youTubeApi.transitionLiveBroadcast(id: videoId, status: "complete") { ok in
                    logger.info("youtube-schedule: End previous \(videoId) \(ok)")
                    onCompleted(ok)
                }
            case "ready":
                youTubeApi.unbindLiveBroadcast(id: videoId) { ok in
                    logger.info("youtube-schedule: Release previous \(videoId) \(ok)")
                    onCompleted(ok)
                }
            case "testing", "testStarting":
                youTubeApi.unbindLiveBroadcast(id: videoId) { _ in
                    onCompleted(true)
                }
            default:
                onCompleted(true)
            }
        }
    }

    private func removeScheduledYouTubeBroadcast(stream: SettingsStream, id: String) {
        stream.youTubeScheduledBroadcasts.removeAll { $0.id == id }
        storeSettings()
    }
}
