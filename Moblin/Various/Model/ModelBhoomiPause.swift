import Foundation

private let openBroadcastStates: Set<String> = ["ready", "testStarting", "testing", "liveStarting", "live"]

extension Model {
    func pauseStream() {
        guard isLive, !streamPaused else {
            return
        }
        pausedSceneId = sceneSelector.selectedSceneId
        pausedWasMuted = audio.muted
        setMuteOn(value: true)
        let brbName = String(localized: "Be right back")
        let card = enabledScenes.first(where: { $0.name == brbName }) ?? getSelectedScene()
        if let card {
            pauseCardScene = card
            pauseCardCameraPosition = card.videoSource.cameraPosition
            card.videoSource.cameraPosition = .none
            if card.id == sceneSelector.selectedSceneId {
                sceneUpdated(attachCamera: true, updateRemoteScene: false)
            } else {
                selectScene(id: card.id)
            }
        }
        streamPaused = true
        logger.info("pause: Paused, camera hidden")
    }

    func resumeStream() {
        guard streamPaused else {
            return
        }
        let resumeSceneId = pausedSceneId
        let card = pauseCardScene
        restorePauseCardCamera()
        if let resumeSceneId, resumeSceneId != card?.id {
            selectScene(id: resumeSceneId)
        } else {
            sceneUpdated(attachCamera: true, updateRemoteScene: false)
        }
        setMuteOn(value: pausedWasMuted)
        clearPause()
        logger.info("pause: Resumed")
    }

    private func restorePauseCardCamera() {
        if let pauseCardScene, let pauseCardCameraPosition {
            pauseCardScene.videoSource.cameraPosition = pauseCardCameraPosition
        }
        pauseCardScene = nil
        pauseCardCameraPosition = nil
    }

    func clearPause() {
        restorePauseCardCamera()
        streamPaused = false
        pausedSceneId = nil
    }

    func continueOpenYouTubeBroadcast(stream: SettingsStream, onCompleted: @escaping (Bool) -> Void) {
        guard let videoId = stream.getYouTubeVideoIds().last else {
            onCompleted(false)
            return
        }
        getYouTubeApi(stream: youTubeAccount) { youTubeApi in
            guard let youTubeApi else {
                onCompleted(false)
                return
            }
            youTubeApi.getLiveBroadcast(id: videoId) { broadcast in
                let state = broadcast?.status.lifeCycleStatus ?? "unknown"
                logger.info("youtube-broadcast: Previous broadcast \(videoId) is \(state)")
                onCompleted(openBroadcastStates.contains(state))
            }
        }
    }

    func endYouTubeBroadcast() {
        clearPause()
        endStreamWithSummary()
        let stream = stream
        guard stream.youTubeBroadcast.enabled, let videoId = stream.getYouTubeVideoIds().last else {
            return
        }
        streamSummary.broadcast = .ending
        getYouTubeApi(stream: youTubeAccount) { youTubeApi in
            guard let youTubeApi else {
                self.streamSummary.broadcast = .failed
                self.makeErrorToast(title: String(localized: "Couldn't end the YouTube broadcast"),
                                    subTitle: String(localized: "End it in YouTube Studio."))
                return
            }
            youTubeApi.transitionLiveBroadcast(id: videoId, status: "complete") { ok in
                logger.info("youtube-broadcast: End \(videoId) \(ok)")
                self.streamSummary.broadcast = ok ? .ended : .failed
                if ok {
                    self.makeToast(title: String(localized: "YouTube broadcast ended"))
                    self.addYouTubeChaptersWithToast(stream: stream, videoId: videoId)
                } else {
                    self.makeErrorToast(title: String(localized: "Couldn't end the YouTube broadcast"),
                                        subTitle: String(localized: "End it in YouTube Studio."))
                }
            }
        }
    }
}
