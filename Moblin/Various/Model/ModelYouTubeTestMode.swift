import Foundation

extension Model {
    func isYouTubeTesting() -> Bool {
        ["testStarting", "testing"].contains(statusTopLeft.youTubeBroadcastState ?? "")
    }

    func updateYouTubeBroadcastState() {
        guard isLive, stream.youTubeBroadcast.enabled, let videoId = stream.getYouTubeVideoIds().last else {
            setYouTubeBroadcastState(nil, health: nil)
            statusTopLeft.youTubeBroadcastPrivacy = nil
            return
        }
        let streamId = stream.id
        let testFirst = stream.youTubeBroadcast.testFirst
        getYouTubeApi(stream: youTubeAccount) { youTubeApi in
            guard let youTubeApi else {
                return
            }
            youTubeApi.getLiveBroadcast(id: videoId) { broadcast in
                guard self.stream.id == streamId, let broadcast else {
                    return
                }
                let state = broadcast.status.lifeCycleStatus
                if self.statusTopLeft.youTubeBroadcastPrivacy != broadcast.status.privacyStatus {
                    self.statusTopLeft.youTubeBroadcastPrivacy = broadcast.status.privacyStatus
                }
                guard let boundStreamId = broadcast.contentDetails.boundStreamId else {
                    self.setYouTubeBroadcastState(state, health: nil)
                    return
                }
                youTubeApi.getLiveStream(id: boundStreamId) { liveStream in
                    let health = liveStream?.status?.healthStatus?.status
                    self.setYouTubeBroadcastState(state, health: health)
                    if testFirst, state == "ready", liveStream?.status?.streamStatus == "active" {
                        youTubeApi.transitionLiveBroadcast(id: videoId, status: "testing") { ok in
                            logger.info("youtube-broadcast: Start test \(videoId) \(ok)")
                        }
                    }
                }
            }
        }
    }

    func startYouTubeBroadcastFromTest() {
        guard let videoId = stream.getYouTubeVideoIds().last else {
            return
        }
        getYouTubeApi(stream: youTubeAccount) { youTubeApi in
            youTubeApi?.transitionLiveBroadcast(id: videoId, status: "live") { ok in
                logger.info("youtube-broadcast: Start live \(videoId) \(ok)")
                if ok {
                    self.makeToast(title: String(localized: "You're live on YouTube"))
                    self.setYouTubeBroadcastState("liveStarting", health: self.statusTopLeft.youTubeStreamHealth)
                } else {
                    self.makeErrorToast(title: String(localized: "Couldn't start the broadcast"),
                                        subTitle: String(localized: "Wait until the preview shows in YouTube Studio, then try again."))
                }
            }
        }
    }

    func makeYouTubeBroadcastPublic() {
        guard let videoId = stream.getYouTubeVideoIds().last else {
            return
        }
        let madeForKids = stream.youTubeBroadcast.madeForKids
        getYouTubeApi(stream: youTubeAccount) { youTubeApi in
            youTubeApi?.setBroadcastPrivacy(id: videoId, visibility: .public, madeForKids: madeForKids) { ok in
                logger.info("youtube-broadcast: Make public \(videoId) \(ok)")
                if ok {
                    self.statusTopLeft.youTubeBroadcastPrivacy = "public"
                    self.makeToast(title: String(localized: "Now public on your channel"))
                } else {
                    self.makeErrorToast(title: String(localized: "Couldn't make the broadcast public"),
                                        subTitle: String(localized: "Change it in YouTube Studio."))
                }
            }
        }
    }

    private func setYouTubeBroadcastState(_ state: String?, health: String?) {
        if statusTopLeft.youTubeBroadcastState != state {
            statusTopLeft.youTubeBroadcastState = state
        }
        if statusTopLeft.youTubeStreamHealth != health {
            statusTopLeft.youTubeStreamHealth = health
        }
    }
}
