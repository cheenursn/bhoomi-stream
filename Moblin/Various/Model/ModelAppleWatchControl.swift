import UIKit

private let stateResendInterval = Duration.seconds(5)
private let goLiveTimeout = Duration.seconds(60)

@MainActor
final class WatchStateProvider {
    var latest: WatchProtocolState?
    var latestTime = ContinuousClock.now
}

func makeWatchSloka(sloka: SettingsSloka, position: SlokaPosition) -> WatchProtocolSloka? {
    let verses = splitSlokaVerses(sloka.text)
    guard verses.indices.contains(position.verse) else {
        return nil
    }
    return WatchProtocolSloka(id: sloka.id,
                              name: sloka.name,
                              verse: position.verse,
                              count: verses.count,
                              text: verses[position.verse],
                              shown: position.shown)
}

extension Model {
    func dueScheduledBroadcastForWatch() -> SettingsYouTubeScheduledBroadcast? {
        guard stream.youTubeBroadcast.enabled else {
            return nil
        }
        return dueScheduledBroadcast(stream.youTubeScheduledBroadcasts, now: Date())
    }

    private func isGoingLive() -> Bool {
        guard !isLive, let goLiveStartTime else {
            return false
        }
        return goLiveStartTime.duration(to: .now) < goLiveTimeout
    }

    private func isPhoneAppOpen() -> Bool {
        UIApplication.shared.applicationState != .background
    }

    private func makeWatchState() -> WatchProtocolState {
        let scheduled = dueScheduledBroadcastForWatch()
        let steps = imageSteps(database: database)
        let shownStep = shownImageStepInSelectedScene()
        return WatchProtocolState(
            streamName: stream.name,
            phoneAppOpen: isPhoneAppOpen(),
            goingLive: isGoingLive(),
            paused: streamPaused,
            youTubeBroadcast: stream.youTubeBroadcast.enabled,
            canStartBroadcast: canStartBroadcastFromWatch(),
            scheduledId: scheduled?.id,
            scheduledTitle: scheduled?.title,
            moments: isLive ? currentMoments(stream: stream).count : 0,
            torch: streamOverlay.isTorchOn,
            imageStep: steps.firstIndex { $0 === shownStep },
            imageStepCount: steps.count,
            slokas: database.slokas.map { WatchProtocolSlokaName(id: $0.id, name: $0.name) },
            sloka: selectedSloka().flatMap { makeWatchSloka(sloka: $0, position: sloka.position) },
            network: networkWarning,
            device: deviceWarnings.isEmpty ? nil : deviceWarnings
        )
    }

    func sendStateToWatch(force: Bool = false) {
        guard isWatchReachable(), isWatchLocal() else {
            return
        }
        let state = makeWatchState()
        let now = ContinuousClock.now
        guard force || state != watchState.latest || watchState.latestTime.duration(to: now) > stateResendInterval,
              let data = try? JSONEncoder().encode(state)
        else {
            return
        }
        watchState.latest = state
        watchState.latestTime = now
        sendMessageToWatch(type: .state, data: data)
    }

    func goLiveFromWatch(scheduledId: String?) {
        guard !isLive, !isGoingLive(), isPhoneAppOpen() else {
            return
        }
        guard isStreamConfigured() else {
            makeErrorToast(title: String(localized: "Set up a stream before going live from the watch"))
            return
        }
        guard let scheduledId else {
            goLive(stream: stream)
            return
        }
        guard let scheduled = stream.youTubeScheduledBroadcasts.first(where: { $0.id == scheduledId }) else {
            makeErrorToast(title: String(localized: "Not live. The scheduled broadcast is gone"))
            return
        }
        goLive(stream: stream, scheduled: scheduled)
    }

    func endStreamFromWatch() {
        guard isLive else {
            return
        }
        clearPause()
        endStreamWithSummary()
    }

    private func canStartBroadcastFromWatch() -> Bool {
        isLive && stream.youTubeBroadcast.testFirst && statusTopLeft.youTubeBroadcastState == "testing"
    }

    private func showImageStepFromWatch(index: Int) {
        let steps = imageSteps(database: database)
        guard steps.indices.contains(index), let scene = getSelectedScene() else {
            return
        }
        showImageStep(database: database, scene: scene, step: steps[index])
        sceneUpdated()
    }

    private func hideImageStepsFromWatch() {
        guard let scene = getSelectedScene() else {
            return
        }
        hideImageSteps(database: database, scene: scene)
        sceneUpdated()
    }

    private func showSlokaVerseFromWatch(slokaId: UUID, verse: Int) {
        guard let selected = selectedSloka(), selected.id == slokaId,
              splitSlokaVerses(selected.text).indices.contains(verse)
        else {
            return
        }
        showSlokaVerse(verse)
    }

    private func finishSlokaFromWatch(slokaId: UUID) {
        guard selectedSloka()?.id == slokaId else {
            return
        }
        finishSloka()
    }

    private func performWatchAction(_ action: WatchProtocolAction) {
        switch action {
        case let .goLive(scheduledId):
            goLiveFromWatch(scheduledId: scheduledId)
        case .endBroadcast:
            if isLive {
                endYouTubeBroadcast()
            }
        case .disconnect:
            endStreamFromWatch()
        case .startBroadcast:
            if canStartBroadcastFromWatch() {
                startYouTubeBroadcastFromTest()
            }
        case let .setPaused(paused):
            if paused {
                pauseStream()
            } else {
                resumeStream()
            }
        case let .setTorch(on):
            setTorch(on: on)
            setQuickButton(type: .torch, isOn: on)
        case .snapshot:
            takeSnapshot(age: 0.0, isChatBot: false, message: nil)
        case let .selectSloka(slokaId):
            if database.slokas.contains(where: { $0.id == slokaId }) {
                selectSloka(id: slokaId)
            }
        case let .showSlokaVerse(slokaId, verse):
            showSlokaVerseFromWatch(slokaId: slokaId, verse: verse)
        case .hideSloka:
            hideSloka()
        case let .finishSloka(slokaId):
            finishSlokaFromWatch(slokaId: slokaId)
        case let .showImageStep(index):
            showImageStepFromWatch(index: index)
        case .hideImageSteps:
            hideImageStepsFromWatch()
        }
    }

    nonisolated func handleKeepAlive() {
        DispatchQueue.main.async {
            self.sendStateToWatch()
        }
    }

    nonisolated func handleAction(_ data: Any) {
        guard let data = data as? Data,
              let action = try? JSONDecoder().decode(WatchProtocolAction.self, from: data)
        else {
            return
        }
        DispatchQueue.main.async {
            guard self.isWatchLocal() else {
                return
            }
            logger.info("watch: Action \(action)")
            self.performWatchAction(action)
            self.sendStateToWatch(force: true)
        }
    }
}
