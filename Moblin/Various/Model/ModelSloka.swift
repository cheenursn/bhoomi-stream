import Foundation

struct SlokaPosition: Equatable {
    var verse = 0
    var shown = false

    mutating func next(count: Int) {
        if verse + 1 < count {
            verse += 1
        } else {
            verse = 0
            shown = false
        }
    }

    mutating func previous() {
        verse = max(verse - 1, 0)
    }
}

@MainActor
final class SlokaProvider: ObservableObject {
    @Published var position = SlokaPosition()
}

func splitSlokaVerses(_ text: String) -> [String] {
    var verses: [[String]] = [[]]
    for line in text.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline) {
        let line = line.trimmingCharacters(in: .whitespaces)
        if !line.isEmpty {
            verses[verses.count - 1].append(line)
        } else if verses.last?.isEmpty == false {
            verses.append([])
        }
    }
    return verses.filter { !$0.isEmpty }.map { $0.joined(separator: "\n") }
}

func findSlokaVerses(_ verses: [String], query: String) -> [Int] {
    let query = query.trimmingCharacters(in: .whitespaces)
    guard !query.isEmpty else {
        return []
    }
    var found: [Int] = []
    if let number = Int(query), verses.indices.contains(number - 1) {
        found.append(number - 1)
    }
    for (index, verse) in verses.enumerated() where !found.contains(index) {
        if verse.replacingOccurrences(of: "\n", with: " ").localizedStandardContains(query) {
            found.append(index)
        }
    }
    return found
}

func wrapSlokaLine(_ line: String, fits: (String) -> Bool) -> [String] {
    guard !fits(line) else {
        return [line]
    }
    var lines: [String] = []
    var current = ""
    for word in line.split(separator: " ") {
        let candidate = current.isEmpty ? String(word) : "\(current) \(word)"
        if current.isEmpty || fits(candidate) {
            current = candidate
        } else {
            lines.append(current)
            current = String(word)
        }
    }
    lines.append(current)
    return lines
}

extension Model {
    func selectedSloka() -> SettingsSloka? {
        database.slokas.first { $0.id == database.selectedSlokaId } ?? database.slokas.first
    }

    func shownSlokaVerse() -> String {
        guard sloka.position.shown, let selected = selectedSloka() else {
            return ""
        }
        let verses = splitSlokaVerses(selected.text)
        return verses.indices.contains(sloka.position.verse) ? verses[sloka.position.verse] : ""
    }

    func createSloka() -> SettingsSloka {
        let sloka = SettingsSloka()
        sloka.name = makeUniqueName(name: SettingsSloka.baseName, existingNames: database.slokas)
        database.slokas.append(sloka)
        return sloka
    }

    func deleteSlokas(offsets: IndexSet) {
        let selected = selectedSloka()
        database.slokas.remove(atOffsets: offsets)
        if selectedSloka() !== selected {
            setSlokaPosition(SlokaPosition())
        }
        storeSettings()
    }

    func selectSloka(id: UUID) {
        guard id != selectedSloka()?.id else {
            return
        }
        database.selectedSlokaId = id
        setSlokaPosition(SlokaPosition())
        storeSettings()
    }

    func showSlokaVerse(_ verse: Int) {
        if let scene = getSelectedScene(), !hasSlokaLayer(scene: scene) {
            addOverlaySlokaLayer(scene: scene)
        }
        setSlokaPosition(SlokaPosition(verse: verse, shown: true))
    }

    func goToSlokaVerse(_ verse: Int) {
        if sloka.position.shown {
            showSlokaVerse(verse)
        } else {
            setSlokaPosition(SlokaPosition(verse: verse, shown: false))
        }
    }

    func hideSloka() {
        setSlokaPosition(SlokaPosition(verse: sloka.position.verse, shown: false))
    }

    func finishSloka() {
        setSlokaPosition(SlokaPosition())
    }

    func showNextSlokaVerse() {
        guard let selected = selectedSloka() else {
            return
        }
        var position = sloka.position
        position.next(count: splitSlokaVerses(selected.text).count)
        setSlokaPosition(position)
    }

    func showPreviousSlokaVerse() {
        var position = sloka.position
        position.previous()
        setSlokaPosition(position)
    }

    func slokaTextChanged(_ changed: SettingsSloka) {
        if changed === selectedSloka(), sloka.position.verse >= splitSlokaVerses(changed.text).count {
            setSlokaPosition(SlokaPosition())
        }
    }

    private func hasSlokaLayer(scene: SettingsScene) -> Bool {
        widgetsInScene(scene).contains { widget in
            widget.type == .text && widget.enabled && loadTextFormat(format: widget.text.formatString).contains(.sloka)
        }
    }

    private func setSlokaPosition(_ position: SlokaPosition) {
        sloka.position = position
        updateTextEffects(now: .now, timestamp: .now)
        forceUpdateTextEffects()
    }
}
