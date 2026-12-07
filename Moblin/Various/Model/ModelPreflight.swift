import Foundation
import Network
import UIKit

private let uploadTestUrl = URL(string: "https://speed.cloudflare.com/__up")!
private let uploadTestBytes = 4_000_000
private let uploadTestTimeout = 15.0
private let serverTestTimeout = 6.0

enum PreflightStatus: Int, Comparable {
    case ok
    case skipped
    case checking
    case warning
    case failed

    static func < (lhs: PreflightStatus, rhs: PreflightStatus) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

struct PreflightResult: Equatable {
    let status: PreflightStatus
    let detail: String
}

enum PreflightCheckKind: CaseIterable, Identifiable {
    case network
    case upload
    case server
    case youTube
    case battery
    case temperature
    case storage

    var id: Self {
        self
    }

    func title() -> String {
        switch self {
        case .network:
            String(localized: "Network")
        case .upload:
            String(localized: "Upload speed")
        case .server:
            String(localized: "Streaming server")
        case .youTube:
            String(localized: "YouTube")
        case .battery:
            String(localized: "Battery")
        case .temperature:
            String(localized: "Temperature")
        case .storage:
            String(localized: "Storage")
        }
    }
}

private func formatMbps(_ bitsPerSecond: Double) -> String {
    String(format: "%.1f Mbps", bitsPerSecond / 1_000_000)
}

func preflightBattery(level: Float, state: UIDevice.BatteryState) -> PreflightResult {
    guard level >= 0, state != .unknown else {
        return PreflightResult(status: .skipped, detail: String(localized: "Not available"))
    }
    let percent = Int((level * 100).rounded())
    if state == .charging || state == .full {
        return PreflightResult(status: .ok, detail: String(localized: "\(percent)%, charging"))
    }
    if level < 0.2 {
        return PreflightResult(status: .failed,
                               detail: String(localized: "\(percent)%. Plug in before going live."))
    }
    if level < 0.5 {
        return PreflightResult(status: .warning,
                               detail: String(localized: "\(percent)%. Plug in for a long stream."))
    }
    return PreflightResult(status: .ok, detail: String(localized: "\(percent)%"))
}

func preflightTemperature(_ state: ProcessInfo.ThermalState) -> PreflightResult {
    switch state {
    case .nominal, .fair:
        PreflightResult(status: .ok, detail: String(localized: "Normal"))
    case .serious:
        PreflightResult(status: .warning,
                        detail: String(localized: "Hot. The phone may lower quality. Keep it out of the sun."))
    case .critical:
        PreflightResult(status: .failed,
                        detail: String(localized: "Too hot. Let the phone cool down first."))
    @unknown default:
        PreflightResult(status: .skipped, detail: String(localized: "Not available"))
    }
}

func preflightStorage(freeBytes: UInt64?, bitrate: UInt32, backup: Bool) -> PreflightResult {
    guard let freeBytes, bitrate > 0 else {
        return PreflightResult(status: .skipped, detail: String(localized: "Not available"))
    }
    let gigabytes = String(format: "%.1f GB", Double(freeBytes) / 1_000_000_000)
    guard backup else {
        return PreflightResult(status: .skipped,
                               detail: String(localized: "\(gigabytes) free. Backup recording is off."))
    }
    let usableBytes = max(Double(freeBytes) - Double(recordingReservedBytes), 0)
    let hours = usableBytes * 8 / Double(bitrate) / 3600
    let hoursText = String(format: "%.1f", hours)
    if hours < 1 {
        return PreflightResult(status: .failed,
                               detail: String(localized: "\(gigabytes) free, under an hour of recording. Free up space."))
    }
    if hours < 3 {
        return PreflightResult(status: .warning,
                               detail: String(localized: "\(gigabytes) free, about \(hoursText) hours of recording"))
    }
    return PreflightResult(status: .ok,
                           detail: String(localized: "\(gigabytes) free, about \(hoursText) hours of recording"))
}

func preflightUpload(bitsPerSecond: Double?, timedOut: Bool, bitrate: UInt32) -> PreflightResult {
    guard let bitsPerSecond else {
        return PreflightResult(status: .warning, detail: String(localized: "Couldn't measure"))
    }
    let speed = formatMbps(bitsPerSecond)
    let needed = formatMbps(Double(bitrate))
    let measured = timedOut ? String(localized: "Under \(speed)") : speed
    let ratio = bitsPerSecond / Double(max(bitrate, 1))
    if ratio >= 1.5 {
        return PreflightResult(status: .ok, detail: String(localized: "\(measured), stream needs \(needed)"))
    }
    if ratio >= 1.1 {
        return PreflightResult(status: .warning,
                               detail: String(localized: "\(measured), stream needs \(needed). Little headroom."))
    }
    return PreflightResult(status: .failed,
                           detail: String(localized: "\(measured), stream needs \(needed). Lower the quality."))
}

func preflightNetwork(satisfied: Bool, constrained: Bool, interface: String) -> PreflightResult {
    guard satisfied else {
        return PreflightResult(status: .failed, detail: String(localized: "No internet connection"))
    }
    if constrained {
        return PreflightResult(status: .warning,
                               detail: String(localized: "\(interface), Low Data Mode is on"))
    }
    return PreflightResult(status: .ok, detail: interface)
}

func preflightServerAddress(url: String) -> (host: String, port: UInt16)? {
    guard let url = URL(string: url), let host = url.host, !host.isEmpty else {
        return nil
    }
    switch url.scheme?.lowercased() {
    case "rtmp":
        return (host, UInt16(url.port ?? 1935))
    case "rtmps":
        return (host, UInt16(url.port ?? 443))
    default:
        return nil
    }
}

func preflightOverall(_ results: [PreflightResult]) -> PreflightStatus {
    results.map(\.status).max() ?? .ok
}

@MainActor
final class Preflight: ObservableObject {
    @Published var results: [PreflightCheckKind: PreflightResult] = [:]
    private var pathMonitor: NWPathMonitor?
    private var connection: NWConnection?
    private var uploadTask: Task<Void, Never>?
    private var generation = 0

    func result(_ kind: PreflightCheckKind) -> PreflightResult {
        results[kind] ?? PreflightResult(status: .checking, detail: "")
    }

    func overall() -> PreflightStatus {
        preflightOverall(PreflightCheckKind.allCases.map { result($0) })
    }

    fileprivate func set(_ kind: PreflightCheckKind, _ result: PreflightResult, generation: Int) {
        guard generation == self.generation else {
            return
        }
        results[kind] = result
    }

    fileprivate func start() -> Int {
        cancel()
        generation += 1
        results = [:]
        return generation
    }

    func cancel() {
        pathMonitor?.cancel()
        pathMonitor = nil
        connection?.cancel()
        connection = nil
        uploadTask?.cancel()
        uploadTask = nil
    }

    fileprivate func checkNetwork(generation: Int) {
        let monitor = NWPathMonitor()
        pathMonitor = monitor
        monitor.pathUpdateHandler = { [weak self] path in
            let interface: String
            if path.usesInterfaceType(.wifi) {
                interface = String(localized: "Wi-Fi")
            } else if path.usesInterfaceType(.cellular) {
                interface = String(localized: "Cellular")
            } else if path.usesInterfaceType(.wiredEthernet) {
                interface = String(localized: "Ethernet")
            } else {
                interface = String(localized: "Connected")
            }
            let result = preflightNetwork(satisfied: path.status == .satisfied,
                                          constrained: path.isConstrained,
                                          interface: interface)
            DispatchQueue.main.async {
                self?.set(.network, result, generation: generation)
                self?.pathMonitor?.cancel()
                self?.pathMonitor = nil
            }
        }
        monitor.start(queue: .global(qos: .userInitiated))
    }

    fileprivate func checkServer(url: String, generation: Int) {
        guard let address = preflightServerAddress(url: url), let port = NWEndpoint.Port(rawValue: address.port)
        else {
            set(.server,
                PreflightResult(status: .skipped, detail: String(localized: "Only checked for RTMP streams")),
                generation: generation)
            return
        }
        let host = address.host
        let connection = NWConnection(host: NWEndpoint.Host(host), port: port, using: .tcp)
        self.connection = connection
        let startTime = ContinuousClock.now
        connection.stateUpdateHandler = { [weak self] state in
            switch state {
            case .ready:
                let milliseconds = startTime.duration(to: .now).microseconds / 1000
                let result = PreflightResult(status: .ok,
                                             detail: String(localized: "\(host) reached in \(milliseconds) ms"))
                DispatchQueue.main.async {
                    self?.finishServer(result, connection: connection, generation: generation)
                }
            case .failed, .waiting:
                let result = PreflightResult(status: .failed, detail: String(localized: "Can't reach \(host)"))
                DispatchQueue.main.async {
                    self?.finishServer(result, connection: connection, generation: generation)
                }
            default:
                break
            }
        }
        connection.start(queue: .global(qos: .userInitiated))
        DispatchQueue.main.asyncAfter(deadline: .now() + serverTestTimeout) { [weak self] in
            self?.finishServer(PreflightResult(status: .failed, detail: String(localized: "\(host) didn't answer")),
                               connection: connection,
                               generation: generation)
        }
    }

    private func finishServer(_ result: PreflightResult, connection: NWConnection, generation: Int) {
        guard self.connection === connection else {
            return
        }
        self.connection = nil
        connection.cancel()
        set(.server, result, generation: generation)
    }

    fileprivate func checkUpload(bitrate: UInt32, generation: Int) {
        uploadTask = Task { [weak self] in
            var request = URLRequest(url: uploadTestUrl, timeoutInterval: uploadTestTimeout)
            request.httpMethod = "POST"
            request.setValue("application/octet-stream", forHTTPHeaderField: "Content-Type")
            let body = Data(repeating: 0, count: uploadTestBytes)
            let configuration = URLSessionConfiguration.ephemeral
            configuration.timeoutIntervalForRequest = uploadTestTimeout
            configuration.timeoutIntervalForResource = uploadTestTimeout
            let session = URLSession(configuration: configuration)
            let startTime = ContinuousClock.now
            var bitsPerSecond: Double?
            var timedOut = false
            do {
                _ = try await session.upload(for: request, from: body)
                let seconds = Double(startTime.duration(to: .now).microseconds) / 1_000_000
                bitsPerSecond = Double(uploadTestBytes * 8) / max(seconds, 0.001)
            } catch let error as URLError where error.code == .timedOut {
                timedOut = true
                bitsPerSecond = Double(uploadTestBytes * 8) / uploadTestTimeout
            } catch {
                logger.info("preflight: Upload test failed: \(error)")
            }
            session.finishTasksAndInvalidate()
            guard !Task.isCancelled else {
                return
            }
            self?.set(.upload,
                      preflightUpload(bitsPerSecond: bitsPerSecond, timedOut: timedOut, bitrate: bitrate),
                      generation: generation)
        }
    }
}

extension Model {
    func runPreflight(_ preflight: Preflight, stream: SettingsStream) {
        let generation = preflight.start()
        let device = UIDevice.current
        preflight.set(.battery,
                      preflightBattery(level: device.batteryLevel, state: device.batteryState),
                      generation: generation)
        preflight.set(.temperature,
                      preflightTemperature(ProcessInfo.processInfo.thermalState),
                      generation: generation)
        updatePreflightStorage(preflight, stream: stream)
        preflight.checkNetwork(generation: generation)
        preflight.checkServer(url: stream.url, generation: generation)
        preflight.checkUpload(bitrate: stream.bitrate, generation: generation)
        checkYouTubeForPreflight(preflight, stream: stream, generation: generation)
    }

    func updatePreflightStorage(_ preflight: Preflight, stream: SettingsStream) {
        let recording = stream.recording
        guard recording.isDefaultRecordingPath() || !recording.autoStartRecording else {
            preflight.results[.storage] = PreflightResult(
                status: .skipped,
                detail: String(localized: "Recording to another folder, space not checked")
            )
            return
        }
        preflight.results[.storage] = preflightStorage(
            freeBytes: getAvailableDiskSpace(),
            bitrate: estimatedRecordingBitrate(recording: recording, streamBitrate: stream.bitrate),
            backup: recording.autoStartRecording
        )
    }

    private func checkYouTubeForPreflight(_ preflight: Preflight, stream: SettingsStream, generation: Int) {
        guard isYouTubeAccountSignedIn() else {
            if stream.youTubeBroadcast.enabled {
                preflight.set(.youTube,
                              PreflightResult(status: .warning,
                                              detail: String(localized: "Not signed in. Going live without your title and settings.")),
                              generation: generation)
            } else {
                preflight.set(.youTube,
                              PreflightResult(status: .skipped,
                                              detail: String(localized: "Sign in to YouTube to check the stream key")),
                              generation: generation)
            }
            return
        }
        let key = stream.url.split(separator: "/").last.map(String.init) ?? ""
        getYouTubeApi(stream: youTubeAccount) { youTubeApi in
            guard let youTubeApi else {
                preflight.set(.youTube,
                              PreflightResult(status: .failed,
                                              detail: String(localized: "YouTube sign-in expired. Sign in again.")),
                              generation: generation)
                return
            }
            youTubeApi.listLiveStreams { response in
                let result: PreflightResult
                switch response {
                case let .success(liveStreams):
                    if liveStreams.items.contains(where: { $0.cdn.ingestionInfo.streamName == key }) {
                        result = PreflightResult(status: .ok,
                                                 detail: String(localized: "Signed in, stream key is on your channel"))
                    } else {
                        result = PreflightResult(status: .warning,
                                                 detail: String(localized: "This stream key isn't on your YouTube channel"))
                    }
                case .authError:
                    result = PreflightResult(status: .failed,
                                             detail: String(localized: "YouTube sign-in expired. Sign in again."))
                case .error:
                    result = PreflightResult(status: .warning, detail: String(localized: "Couldn't reach YouTube"))
                }
                preflight.set(.youTube, result, generation: generation)
            }
        }
    }
}
