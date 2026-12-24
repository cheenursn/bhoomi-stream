import Foundation
import HealthKit
import SwiftUI

enum WatchMessageToWatch: String {
    case chatMessage
    case speedAndTotal
    case recordingLength
    case audioLevel
    case preview
    case settings
    case isLive
    case isRecording
    case isMuted
    case thermalState
    case zoom
    case zoomPresets
    case zoomPreset
    case scenes
    case scene
    case viewerCount
    case padelScoreboard
    case genericScoreboard
    case removeScoreboard
    case scoreboardPlayers
    case state

    static func pack(type: WatchMessageToWatch, data: Any) -> [String: Any] {
        [
            "type": type.rawValue,
            "data": data,
        ]
    }

    static func unpack(_ message: [String: Any]) -> (WatchMessageToWatch, Any)? {
        guard let type = message["type"] as? String, let type = WatchMessageToWatch(rawValue: type),
              let data = message["data"]
        else {
            return nil
        }
        return (type, data)
    }
}

enum WatchMessageFromWatch: String {
    case getImage
    case setIsLive
    case setIsRecording
    case setIsMuted
    case keepAlive
    case skipCurrentChatTextToSpeechMessage
    case setZoom
    case setZoomPreset
    case setScene
    case updateWorkoutStats
    case updatePadelScoreboard
    case updateGenericScoreboard
    case createStreamMarker
    case instantReplay
    case saveReplay
    case action

    static func pack(type: WatchMessageFromWatch, data: Any) -> [String: Any] {
        [
            "type": type.rawValue,
            "data": data,
        ]
    }

    static func unpack(_ message: [String: Any]) -> (WatchMessageFromWatch, Any)? {
        guard let type = message["type"] as? String, let type = WatchMessageFromWatch(rawValue: type),
              let data = message["data"]
        else {
            return nil
        }
        return (type, data)
    }
}

struct WatchProtocolChatSegment: Codable {
    var text: String?
    var url: String?
}

enum WatchProtocolChatHighlightKind: Codable {
    case reply
    case redemption
    case other
    case moderator
}

struct WatchProtocolChatHighlight: Codable {
    let kind: WatchProtocolChatHighlightKind
    let barColor: WatchProtocolColor
    let image: String
    let title: String?
}

struct WatchProtocolChatMessage: Codable {
    // Starts at 1 and incremented for each new message
    var id: Int
    var timestamp: String
    var displayName: String
    var userColor: WatchProtocolColor
    var userBadges: [URL]
    var segments: [WatchProtocolChatSegment]
    var highlight: WatchProtocolChatHighlight?
}

struct WatchProtocolColor: Codable {
    var red: Int
    var green: Int
    var blue: Int
}

struct WatchProtocolScene: Codable, Identifiable {
    var id: UUID
    var name: String
}

struct WatchProtocolZoomPreset: Codable, Identifiable {
    var id: UUID
    var name: String
}

enum WatchProtocolWorkoutType: Codable {
    case walking
    case running
    case cycling
}

struct WatchProtocolWorkoutStats: Codable, Equatable {
    var heartRate: Int?
    var activeEnergyBurned: Int?
    var distance: Int?
    var stepCount: Int?
    var power: Int?
    var cyclingPower: Int?
    var cyclingCadence: Int?

    mutating func update(statistics: HKStatistics) {
        switch statistics.quantityType {
        case heartRateType:
            if let heartRate = statistics.mostRecentQuantity()?
                .doubleValue(for: .count().unitDivided(by: HKUnit.minute()))
            {
                self.heartRate = Int(heartRate)
            }
        case activeEnergyBurnedType:
            if let activeEnergyBurned = statistics.sumQuantity()?.doubleValue(for: .kilocalorie()) {
                self.activeEnergyBurned = Int(activeEnergyBurned)
            }
        case distanceWalkingRunningType, distanceCyclingType:
            if let distance = statistics.sumQuantity()?.doubleValue(for: .meter()) {
                self.distance = Int(distance)
            }
        case stepCountType:
            if let stepCount = statistics.sumQuantity()?.doubleValue(for: .count()) {
                self.stepCount = Int(stepCount)
            }
        case runningPowerType:
            if let power = statistics.mostRecentQuantity()?.doubleValue(for: .watt()) {
                self.power = Int(power)
            }
        default:
            break
        }
        if #available(iOS 17.0, watchOS 10.0, *) {
            switch statistics.quantityType {
            case cyclingPowerType:
                if let cyclingPower = statistics.mostRecentQuantity()?.doubleValue(for: .watt()) {
                    self.cyclingPower = Int(cyclingPower)
                }
            case cyclingCadenceType:
                if let cyclingCadence = statistics.mostRecentQuantity()?
                    .doubleValue(for: .count().unitDivided(by: HKUnit.minute()))
                {
                    self.cyclingCadence = Int(cyclingCadence)
                }
            default:
                break
            }
        }
    }
}

struct WatchProtocolPadelScoreboardScore: Codable {
    var home: Int
    var away: Int
}

struct WatchProtocolPadelScoreboard: Codable {
    var id: UUID
    var home: [UUID]
    var away: [UUID]
    var score: [WatchProtocolPadelScoreboardScore]
}

struct WatchProtocolGenericScoreboard: Codable {
    var id: UUID
    var homeTeam: String
    var awayTeam: String
    var homeScore: Int
    var awayScore: Int
    var clockMinutes: Int
    var clockSeconds: Int
    var clockMaximum: Int
    var isClockStopped: Bool
    var title: String
}

struct WatchProtocolPadelScoreboardAction: Codable {
    let id: UUID
    let action: WatchProtocolPadelScoreboardActionType
}

struct WatchProtocolPadelScoreboardActionPlayers: Codable {
    var home: [UUID]
    var away: [UUID]
}

enum WatchProtocolPadelScoreboardActionType: Codable {
    case reset
    case undo
    case incrementHome
    case incrementAway
    case players(WatchProtocolPadelScoreboardActionPlayers)
}

struct WatchProtocolGenericScoreboardAction: Codable {
    let id: UUID
    let action: WatchProtocolGenericScoreboardActionType
}

enum WatchProtocolGenericScoreboardActionType: Codable {
    case reset
    case undo
    case incrementHome
    case incrementAway
    case setTitle(title: String)
    case setClock(minutes: Int, seconds: Int)
    case setClockState(stopped: Bool)
}

struct WatchProtocolScoreboardPlayer: Codable {
    var id: UUID
    var name: String
}

struct WatchProtocolInstantReplay: Codable {
    let duration: Int
}

struct WatchProtocolSloka: Codable, Equatable {
    var id: UUID
    var name: String
    var verse: Int
    var count: Int
    var text: String
    var shown: Bool

    func isLastVerse() -> Bool {
        verse + 1 >= count
    }

    func nextAction() -> WatchProtocolAction {
        isLastVerse() ? .finishSloka(slokaId: id) : .showSlokaVerse(slokaId: id, verse: verse + 1)
    }

    func previousAction() -> WatchProtocolAction {
        .showSlokaVerse(slokaId: id, verse: max(verse - 1, 0))
    }
}

struct WatchProtocolSlokaName: Codable, Equatable, Identifiable {
    var id: UUID
    var name: String
}

enum WatchProtocolNetwork: String, Codable {
    case weak
    case reconnecting
}

enum WatchProtocolDeviceWarning: String, Codable {
    case lowBattery
    case hot
    case lowStorage
}

struct WatchProtocolState: Codable, Equatable {
    var streamName = ""
    var phoneAppOpen = false
    var goingLive = false
    var paused = false
    var youTubeBroadcast = false
    var canStartBroadcast = false
    var scheduledId: String?
    var scheduledTitle: String?
    var moments = 0
    var torch = false
    var imageStep: Int?
    var imageStepCount = 0
    var slokas: [WatchProtocolSlokaName] = []
    var sloka: WatchProtocolSloka?
    var network: WatchProtocolNetwork?
    var device: [WatchProtocolDeviceWarning]?

    func nextImageStepAction() -> WatchProtocolAction {
        guard let imageStep else {
            return .showImageStep(index: 0)
        }
        return imageStep + 1 < imageStepCount ? .showImageStep(index: imageStep + 1) : .hideImageSteps
    }
}

enum WatchProtocolAction: Codable, Equatable {
    case goLive(scheduledId: String?)
    case endBroadcast
    case disconnect
    case startBroadcast
    case setPaused(Bool)
    case setTorch(Bool)
    case snapshot
    case selectSloka(slokaId: UUID)
    case showSlokaVerse(slokaId: UUID, verse: Int)
    case hideSloka
    case finishSloka(slokaId: UUID)
    case showImageStep(index: Int)
    case hideImageSteps
}

extension WatchProtocolColor {
    private func colorScale(_ color: Int) -> Double {
        Double(color) / 255
    }

    func color() -> Color {
        Color(
            red: colorScale(red),
            green: colorScale(green),
            blue: colorScale(blue)
        )
    }
}
