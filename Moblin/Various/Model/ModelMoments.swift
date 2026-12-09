import Foundation

let youTubeChaptersHeading = "Chapters"
let recordingMomentsVideoId = "recording"
private let maximumMoments = 300

struct YouTubeChapter: Equatable {
    let offset: Int
    let title: String
}

struct MomentOffset {
    let offset: Double
    let title: String
}

func makeYouTubeChapters(moments: [MomentOffset], duration: Double?, startTitle: String) -> [YouTubeChapter] {
    var chapters = [YouTubeChapter(offset: 0, title: startTitle)]
    for moment in moments.sorted(by: { $0.offset < $1.offset }) {
        guard moment.offset >= 0 else {
            continue
        }
        let offset = Int(moment.offset)
        if let duration, Double(offset) > duration - 10 {
            continue
        }
        if offset < 10 {
            if chapters.count == 1 {
                chapters[0] = YouTubeChapter(offset: 0, title: moment.title)
            }
            continue
        }
        guard let last = chapters.last, offset >= last.offset + 10 else {
            continue
        }
        chapters.append(YouTubeChapter(offset: offset, title: moment.title))
    }
    return chapters
}

func formatChapterOffset(_ offset: Int, withHours: Bool) -> String {
    let hours = offset / 3600
    let minutes = (offset % 3600) / 60
    let seconds = offset % 60
    if withHours {
        return String(format: "%d:%02d:%02d", hours, minutes, seconds)
    } else {
        return String(format: "%02d:%02d", minutes, seconds)
    }
}

func formatYouTubeChapters(_ chapters: [YouTubeChapter]) -> String {
    let withHours = (chapters.last?.offset ?? 0) >= 3600
    return chapters
        .map { "\(formatChapterOffset($0.offset, withHours: withHours)) \($0.title)" }
        .joined(separator: "\n")
}

func descriptionWithChapters(description: String, chapters: String) -> String {
    var base = description
    if let range = base.range(of: "\n\n\(youTubeChaptersHeading)\n") {
        base = String(base[..<range.lowerBound])
    } else if base.hasPrefix("\(youTubeChaptersHeading)\n") {
        base = ""
    }
    base = base.trimmingCharacters(in: .whitespacesAndNewlines)
    let block = "\(youTubeChaptersHeading)\n\(chapters)"
    return base.isEmpty ? block : "\(base)\n\n\(block)"
}

func parseYouTubeTime(_ value: String?) -> Date? {
    guard let value else {
        return nil
    }
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    if let date = formatter.date(from: value) {
        return date
    }
    formatter.formatOptions = [.withInternetDateTime]
    return formatter.date(from: value)
}

extension Model {
    func currentMomentsVideoId(stream: SettingsStream) -> String {
        stream.youTubeBroadcast.enabled ? stream.getYouTubeVideoIds().last ?? "" : ""
    }

    func currentMoments(stream: SettingsStream) -> [SettingsStreamMoment] {
        let videoId = currentMomentsVideoId(stream: stream)
        return stream.moments.filter { $0.videoId == videoId }
    }

    func markMoment() {
        guard isLive || isRecording else {
            makeErrorToast(title: String(localized: "Go live or record to mark moments"))
            return
        }
        let videoId: String
        let elapsed: Double
        let number: Int
        if isLive {
            videoId = currentMomentsVideoId(stream: stream)
            elapsed = streamStartTime.map { Double($0.duration(to: .now).microseconds) / 1_000_000 } ?? 0
            number = currentMoments(stream: stream).count + 1
        } else {
            videoId = recordingMomentsVideoId
            let start = currentRecording?.startTime ?? Date()
            elapsed = Date().timeIntervalSince(start)
            number = stream.moments.filter { $0.videoId == videoId && $0.time >= start }.count + 1
        }
        let moment = SettingsStreamMoment(videoId: videoId,
                                          time: Date(),
                                          offset: elapsed,
                                          title: String(localized: "Moment \(number)"))
        stream.moments.append(moment)
        if stream.moments.count > maximumMoments {
            stream.moments.removeFirst(stream.moments.count - maximumMoments)
        }
        storeSettings()
        makeToast(title: String(localized: "Moment \(number) marked"),
                  subTitle: formatChapterOffset(Int(elapsed), withHours: elapsed >= 3600))
    }

    func clearLocalMoments(stream: SettingsStream) {
        stream.moments.removeAll { $0.videoId.isEmpty }
    }

    func clearMoments(stream: SettingsStream) {
        let videoId = currentMomentsVideoId(stream: stream)
        stream.moments.removeAll { $0.videoId == videoId }
        storeSettings()
    }

    func localChaptersText(stream: SettingsStream) -> String {
        let moments = currentMoments(stream: stream).map { MomentOffset(offset: $0.offset, title: $0.title) }
        let chapters = makeYouTubeChapters(moments: moments,
                                           duration: nil,
                                           startTitle: String(localized: "Start"))
        return formatYouTubeChapters(chapters)
    }

    func addYouTubeChapters(stream: SettingsStream, videoId: String, onCompleted: @escaping (Bool) -> Void) {
        let moments = stream.moments.filter { $0.videoId == videoId }
        guard !moments.isEmpty else {
            onCompleted(true)
            return
        }
        getYouTubeApi(stream: youTubeAccount) { youTubeApi in
            guard let youTubeApi else {
                onCompleted(false)
                return
            }
            youTubeApi.getVideoDetails(videoId: videoId) { video in
                guard let video,
                      let start = parseYouTubeTime(video.liveStreamingDetails?.actualStartTime)
                else {
                    logger.info("moments: No start time for \(videoId)")
                    onCompleted(false)
                    return
                }
                let end = parseYouTubeTime(video.liveStreamingDetails?.actualEndTime)
                let offsets = moments.map {
                    MomentOffset(offset: $0.time.timeIntervalSince(start), title: $0.title)
                }
                let chapters = makeYouTubeChapters(moments: offsets,
                                                   duration: end?.timeIntervalSince(start),
                                                   startTitle: String(localized: "Start"))
                let description = descriptionWithChapters(description: video.snippet.description ?? "",
                                                          chapters: formatYouTubeChapters(chapters))
                youTubeApi.updateVideoCategoryAndTags(
                    videoId: videoId,
                    title: video.snippet.title,
                    description: description,
                    categoryId: video.snippet.categoryId ?? stream.youTubeBroadcast.category.rawValue,
                    tags: video.snippet.tags ?? []
                ) { ok in
                    logger.info("moments: Added \(chapters.count) chapters to \(videoId): \(ok)")
                    onCompleted(ok)
                }
            }
        }
    }

    func addYouTubeChaptersWithToast(stream: SettingsStream, videoId: String) {
        guard stream.moments.contains(where: { $0.videoId == videoId }) else {
            return
        }
        streamSummary.chapters = .adding
        addYouTubeChapters(stream: stream, videoId: videoId) { ok in
            self.streamSummary.chapters = ok ? .added : .failed
            if ok {
                self.makeToast(title: String(localized: "Chapters added to the YouTube description"))
            } else {
                self.makeErrorToast(title: String(localized: "Couldn't add chapters to YouTube"),
                                    subTitle: String(localized: "Try again from the stream's Moments."))
            }
        }
    }
}
