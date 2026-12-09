import Foundation

private func normalizedObservance(_ text: String) -> String {
    text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
        .trimmingCharacters(in: .whitespaces)
}

func occasionMatches(observance: String, day: PanchangamDay) -> Bool {
    let wanted = normalizedObservance(observance)
    guard !wanted.isEmpty else {
        return false
    }
    return (day.observances ?? []).contains {
        normalizedObservance($0.en).contains(wanted) || normalizedObservance($0.ta).contains(wanted)
    }
}

func matchingOccasion(_ occasions: [SettingsOccasion], day: PanchangamDay) -> SettingsOccasion? {
    occasions.first { occasionMatches(observance: $0.observance, day: day) }
}

func upcomingObservanceNames(_ days: [PanchangamDay]) -> [String] {
    var names: [String] = []
    for day in days {
        for observance in day.observances ?? [] where !names.contains(observance.en) {
            names.append(observance.en)
        }
    }
    return names
}

extension YouTubeBroadcastDetails {
    func forOccasion(_ occasion: SettingsOccasion?) -> YouTubeBroadcastDetails {
        guard let occasion, !occasion.title.isEmpty || !occasion.description.isEmpty else {
            return self
        }
        let new = YouTubeBroadcastDetails()
        new.enabled = enabled
        new.title = occasion.title.isEmpty ? title : occasion.title
        new.description = occasion.description.isEmpty ? description : occasion.description
        new.startNow = startNow
        new.startTime = startTime
        new.visibility = visibility
        new.category = category
        new.tags = tags
        new.madeForKids = madeForKids
        new.autoStart = autoStart
        new.testFirst = testFirst
        new.autoStop = autoStop
        new.dvr = dvr
        new.latency = latency
        new.thumbnail = thumbnail
        new.thumbnailDetails = thumbnailDetails
        return new
    }
}

extension Model {
    func createOccasion() -> SettingsOccasion {
        let occasion = SettingsOccasion()
        occasion.name = makeUniqueName(name: SettingsOccasion.baseName, existingNames: database.occasions)
        occasion.sceneId = getSelectedScene()?.id
        database.occasions.append(occasion)
        storeSettings()
        return occasion
    }

    func deleteOccasions(offsets: IndexSet) {
        database.occasions.remove(atOffsets: offsets)
        storeSettings()
    }

    func todaysOccasion(onCompleted: @escaping @MainActor (SettingsOccasion?) -> Void) {
        guard !database.occasions.isEmpty else {
            onCompleted(nil)
            return
        }
        panchangamManager.day(at: Date(), location: locationManager.getLatestKnownLocation()) { day in
            onCompleted(day.flatMap { matchingOccasion(self.database.occasions, day: $0) })
        }
    }

    func upcomingObservances(onCompleted: @escaping @MainActor ([String]) -> Void) {
        panchangamManager.days(from: Date(),
                               count: 60,
                               location: locationManager.getLatestKnownLocation())
        { days in
            onCompleted(upcomingObservanceNames(days))
        }
    }

    func applyOccasion(_ occasion: SettingsOccasion) {
        logger.info("occasion: Applying \(occasion.name)")
        if let sceneId = occasion.sceneId {
            selectScene(id: sceneId)
        }
        if let slokaId = occasion.slokaId, database.slokas.contains(where: { $0.id == slokaId }) {
            selectSloka(id: slokaId)
        }
    }
}
