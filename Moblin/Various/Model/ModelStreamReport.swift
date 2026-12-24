import Foundation

struct StreamReportMoment: Codable, Equatable {
    var offset: Double
    var title: String
}

func streamReportMoments(_ moments: [(time: Date, title: String)], start: Date) -> [StreamReportMoment] {
    moments
        .filter { $0.time >= start }
        .sorted { $0.time < $1.time }
        .map { StreamReportMoment(offset: $0.time.timeIntervalSince(start), title: $0.title) }
}

extension Model {
    func updateStreamReportViewers() {
        guard isLive, let latestViewerCount else {
            return
        }
        streamSession?.viewers(latestViewerCount)
    }

    func fillStreamReport(_ report: StreamingHistoryStream) {
        guard var session = streamSession else {
            return
        }
        session.finished(now: Date())
        report.peakViewers = session.peakViewers
        report.drops = session.drops
        report.offlineSeconds = session.offlineSeconds
        let videoId = currentMomentsVideoId(stream: stream)
        report.videoId = videoId.isEmpty ? nil : videoId
        report.moments = streamReportMoments(currentMoments(stream: stream).map { ($0.time, $0.title) },
                                             start: session.startTime)
    }
}
