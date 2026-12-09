import Foundation

extension Model {
    func goLive(stream: SettingsStream,
                scheduled: SettingsYouTubeScheduledBroadcast? = nil,
                occasion: SettingsOccasion? = nil)
    {
        goLiveStartTime = .now
        if let occasion {
            applyOccasion(occasion)
        }
        let broadcast = stream.youTubeBroadcast.forOccasion(occasion)
        logger.info("youtube-broadcast: Go live \(stream.name), options \(broadcast.enabled), scheduled \(scheduled?.id ?? "-")")
        guard broadcast.enabled else {
            clearLocalMoments(stream: stream)
            goLiveNow(stream: stream)
            return
        }
        guard isYouTubeAccountSignedIn() else {
            logger.info("youtube-broadcast: Not signed in")
            makeErrorToast(title: String(localized: "Not signed in to YouTube"),
                           subTitle: String(localized: "Going live without your title and settings. Sign in under YouTube streams → YouTube account."))
            goLiveNow(stream: stream)
            return
        }
        if let scheduled {
            openScheduledBroadcastAndGoLive(stream: stream, scheduled: scheduled)
            return
        }
        continueOpenYouTubeBroadcast(stream: stream) { continued in
            if continued {
                self.makeToast(title: String(localized: "Continuing your YouTube broadcast"))
                self.goLiveNow(stream: stream)
            } else {
                self.createYouTubeBroadcastAndGoLive(stream: stream, broadcast: broadcast)
            }
        }
    }

    private func openScheduledBroadcastAndGoLive(stream: SettingsStream,
                                                 scheduled: SettingsYouTubeScheduledBroadcast)
    {
        makeToast(title: String(localized: "Opening your scheduled broadcast…"))
        openScheduledYouTubeBroadcast(stream: stream, broadcast: scheduled) { error in
            if let error {
                logger.info("youtube-schedule: Failed: \(error)")
                self.goLiveStartTime = nil
                self.makeErrorToast(title: String(localized: "Not live. Couldn't open the scheduled broadcast"),
                                    subTitle: String(localized: "\(error) Try again, or choose New broadcast."))
                return
            }
            self.goLiveNow(stream: stream)
        }
    }

    private func createYouTubeBroadcastAndGoLive(stream: SettingsStream, broadcast: YouTubeBroadcastDetails) {
        makeToast(title: String(localized: "Creating YouTube broadcast…"))
        createYouTubeBroadcast(stream: stream, details: broadcast) { error in
            if let error {
                logger.info("youtube-broadcast: Failed: \(error)")
                self.makeErrorToast(title: error)
            } else {
                logger.info("youtube-broadcast: Created \(stream.youTubeVideoIds)")
                self.makeToast(title: String(localized: "YouTube broadcast created"))
            }
            self.storeSettings()
            self.goLiveNow(stream: stream)
        }
    }

    func switchToStream(_ stream: SettingsStream) -> Bool {
        guard stream.id != self.stream.id else {
            return true
        }
        guard setCurrentStream(streamId: stream.id) else {
            makeErrorToast(title: String(localized: "Failed to switch stream"))
            return false
        }
        reloadStream()
        sceneUpdated(attachCamera: true, updateRemoteScene: false)
        return true
    }

    private func goLiveNow(stream: SettingsStream) {
        goLiveStartTime = nil
        guard stream.id != self.stream.id else {
            startStream()
            return
        }
        guard switchToStream(stream) else {
            return
        }
        setIsLive(value: true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            self.startStream(delayed: true)
        }
    }

    func deleteStream(_ stream: SettingsStream) {
        let wasCurrent = stream.enabled
        database.streams.removeAll { $0 === stream }
        if wasCurrent {
            setCurrentStream()
            reloadStream()
            sceneUpdated(attachCamera: true, updateRemoteScene: false)
        }
        storeSettings()
    }

    func goLiveStreams() -> [SettingsStream] {
        (isStreamConfigured() ? [stream] : []) + database.streams.filter { $0.id != stream.id }
    }
}
