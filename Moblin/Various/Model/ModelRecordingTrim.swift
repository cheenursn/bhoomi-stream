import AVFoundation
import UIKit

struct RecordingCut: Identifiable, Equatable {
    let id = UUID()
    var from: Double
    var to: Double
}

func isRecordingTrimmed(start: Double, end: Double, duration: Double, cuts: [RecordingCut] = []) -> Bool {
    start > 0.5 || end < duration - 0.5 || !cuts.isEmpty
}

func recordingKeptRanges(start: Double, end: Double, cuts: [RecordingCut]) -> [ClosedRange<Double>] {
    var kept: [ClosedRange<Double>] = []
    var cursor = start
    for cut in cuts.sorted(by: { $0.from < $1.from }) {
        let from = min(max(cut.from, start), end)
        let to = min(max(cut.to, start), end)
        if from > cursor + 0.1 {
            kept.append(cursor ... from)
        }
        cursor = max(cursor, to)
    }
    if end > cursor + 0.1 {
        kept.append(cursor ... end)
    }
    return kept
}

func recordingKeptDuration(_ kept: [ClosedRange<Double>]) -> Double {
    kept.reduce(0) { $0 + $1.upperBound - $1.lowerBound }
}

func recordingKeptOffset(_ offset: Double, kept: [ClosedRange<Double>]) -> Double? {
    var before = 0.0
    for range in kept {
        if range.contains(offset) {
            return before + offset - range.lowerBound
        }
        before += range.upperBound - range.lowerBound
    }
    return nil
}

func trimmedRecordingUrl(file: URL) -> URL {
    let name = file.deletingPathExtension().lastPathComponent
    return file.deletingLastPathComponent().appendingPathComponent("\(name) trimmed.mp4")
}

func trimRecording(file: URL, kept: [ClosedRange<Double>], destination: URL) async -> Bool {
    try? FileManager.default.removeItem(at: destination)
    let asset = AVURLAsset(url: file)
    let composition = AVMutableComposition()
    var position = CMTime.zero
    for range in kept {
        let timeRange = CMTimeRange(start: CMTime(seconds: range.lowerBound, preferredTimescale: 600),
                                    end: CMTime(seconds: range.upperBound, preferredTimescale: 600))
        guard (try? await composition.insertTimeRange(timeRange, of: asset, at: position)) != nil else {
            return false
        }
        position = position + timeRange.duration
    }
    guard !kept.isEmpty,
          let session = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetPassthrough)
    else {
        return false
    }
    session.outputURL = destination
    session.outputFileType = .mp4
    session.shouldOptimizeForNetworkUse = true
    await session.export()
    guard session.status == .completed else {
        logger.info("recording-trim: Failed with \(session.error?.localizedDescription ?? "")")
        try? FileManager.default.removeItem(at: destination)
        return false
    }
    return true
}

func recordingFrame(file: URL, at seconds: Double) async -> UIImage? {
    let generator = AVAssetImageGenerator(asset: AVURLAsset(url: file))
    generator.appliesPreferredTrackTransform = true
    generator.requestedTimeToleranceBefore = .zero
    generator.requestedTimeToleranceAfter = .zero
    guard let (image, _) = try? await generator.image(at: CMTime(seconds: seconds, preferredTimescale: 600)) else {
        return nil
    }
    return UIImage(cgImage: image)
}

func youTubeUploadThumbnailsDirectory() -> URL {
    FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        .appendingPathComponent("YouTubeUploadThumbnails")
}

func storeYouTubeUploadThumbnail(image: UIImage) -> URL? {
    guard let jpeg = youTubeThumbnailJpeg(image) else {
        return nil
    }
    let directory = youTubeUploadThumbnailsDirectory()
    try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let file = directory.appendingPathComponent("\(UUID().uuidString).jpg")
    guard (try? jpeg.write(to: file)) != nil else {
        return nil
    }
    return file
}
