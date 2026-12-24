import AVFoundation
import Foundation

struct StreamSession {
    let startTime: Date
    private(set) var drops = 0
    private(set) var offlineSeconds = 0.0
    private(set) var everConnected = false
    private(set) var peakViewers: Int?
    private(set) var recordingUrls: [URL] = []
    private var offlineSince: Date?

    init(startTime: Date) {
        self.startTime = startTime
    }

    mutating func connected(now: Date) {
        everConnected = true
        if let offlineSince {
            offlineSeconds += now.timeIntervalSince(offlineSince)
        }
        offlineSince = nil
    }

    mutating func disconnected(now: Date) {
        guard everConnected, offlineSince == nil else {
            return
        }
        drops += 1
        offlineSince = now
    }

    mutating func finished(now: Date) {
        if let offlineSince {
            offlineSeconds += now.timeIntervalSince(offlineSince)
        }
        offlineSince = nil
    }

    mutating func viewers(_ count: Int) {
        peakViewers = max(peakViewers ?? 0, count)
    }

    mutating func recordingStarted(url: URL?) {
        guard let url, !recordingUrls.contains(url) else {
            return
        }
        recordingUrls.append(url)
    }
}

enum StreamSummaryBroadcast {
    case none
    case leftOpen
    case ending
    case ended
    case failed
}

enum StreamSummaryChapters {
    case none
    case adding
    case added
    case failed
}

enum StreamSummaryRecordingState: Equatable {
    case checking
    case recording
    case saved(seconds: Double)
    case damaged
    case missing
}

struct StreamSummaryRecording: Identifiable, Equatable {
    let url: URL
    var size: UInt64 = 0
    var state: StreamSummaryRecordingState = .checking

    var id: URL {
        url
    }
}

@MainActor
final class StreamSummaryProvider: ObservableObject {
    @Published var name = ""
    @Published var duration = 0.0
    @Published var everConnected = false
    @Published var drops = 0
    @Published var offlineSeconds = 0.0
    @Published var totalBytes: UInt64 = 0
    @Published var averageBitrate = ""
    @Published var lowestBattery = ""
    @Published var moments = 0
    @Published var videoUrl: URL?
    @Published var broadcast: StreamSummaryBroadcast = .none
    @Published var chapters: StreamSummaryChapters = .none
    @Published var recordings: [StreamSummaryRecording] = []
    private var generation = 0

    func startCheckingRecordings(_ urls: [URL], activeUrl: URL?) {
        generation += 1
        let generation = generation
        recordings = urls.map {
            StreamSummaryRecording(url: $0, state: $0 == activeUrl ? .recording : .checking)
        }
        let finished = urls.filter { $0 != activeUrl }
        Task {
            try? await Task.sleep(for: .seconds(2))
            for url in finished {
                let recording = await checkRecording(url: url)
                guard generation == self.generation else {
                    return
                }
                if let index = recordings.firstIndex(where: { $0.url == url }) {
                    recordings[index] = recording
                }
            }
        }
    }
}

func checkRecording(url: URL) async -> StreamSummaryRecording {
    let size = url.fileSize
    guard size > 0 else {
        return StreamSummaryRecording(url: url, size: 0, state: .missing)
    }
    let asset = AVURLAsset(url: url)
    guard let (playable, duration) = try? await asset.load(.isPlayable, .duration),
          playable, duration.seconds > 0
    else {
        return StreamSummaryRecording(url: url, size: size, state: .damaged)
    }
    return StreamSummaryRecording(url: url, size: size, state: .saved(seconds: duration.seconds))
}

extension Model {
    func startStreamSession() {
        streamSession = StreamSession(startTime: Date())
        if isRecording {
            streamSession?.recordingStarted(url: currentRecording?.url())
        }
    }

    func finishStreamSession() {
        guard var session = streamSession else {
            return
        }
        let now = Date()
        session.finished(now: now)
        streamSession = nil
        streamSummary.name = stream.name
        streamSummary.duration = now.timeIntervalSince(session.startTime)
        streamSummary.everConnected = session.everConnected
        streamSummary.drops = session.drops
        streamSummary.offlineSeconds = session.offlineSeconds
        streamSummary.totalBytes = streamTotalBytes
        streamSummary.averageBitrate = streamingHistoryStream?.averageBitrateString() ?? ""
        streamSummary.lowestBattery = streamingHistoryStream?.lowestBatteryPercentageString() ?? ""
        streamSummary.moments = currentMoments(stream: stream)
            .filter { $0.time >= session.startTime }
            .count
        let videoId = stream.youTubeBroadcast.enabled ? stream.getYouTubeVideoIds().last : nil
        streamSummary.videoUrl = videoId.flatMap { URL(string: "https://youtu.be/\($0)") }
        streamSummary.broadcast = videoId == nil ? .none : .leftOpen
        streamSummary.chapters = .none
        streamSummary.startCheckingRecordings(session.recordingUrls,
                                              activeUrl: isRecording ? currentRecording?.url() : nil)
    }

    func endStreamWithSummary(stopObsStreamIfEnabled: Bool = true, stopObsRecordingIfEnabled: Bool = true) {
        guard stopStream(stopObsStreamIfEnabled: stopObsStreamIfEnabled,
                         stopObsRecordingIfEnabled: stopObsRecordingIfEnabled)
        else {
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
            guard !self.isLive else {
                return
            }
            self.presentingStreamSummary = true
        }
    }
}
