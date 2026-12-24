import SwiftUI

private struct SlokaEditView: View {
    let model: Model
    @ObservedObject var sloka: SettingsSloka

    var body: some View {
        let count = splitSlokaVerses(sloka.text).count
        Form {
            Section {
                TextField("Name", text: $sloka.name)
                    .disableAutocorrection(true)
            } header: {
                Text("Name")
            }
            Section {
                MultiLineTextFieldView(value: $sloka.text, placeholder: String(localized: "Paste the text here"))
                    .disableAutocorrection(true)
                    .textInputAutocapitalization(.never)
                    .onChange(of: sloka.text) { _ in
                        model.slokaTextChanged(sloka)
                    }
            } header: {
                Text("Text")
            } footer: {
                Text("Verses: \(count). Leave an empty line between verses. Each verse is shown on its own.")
            }
        }
        .navigationTitle(sloka.name)
        .onDisappear {
            model.storeSettings()
        }
    }
}

private struct SlokaRowView: View {
    @ObservedObject var sloka: SettingsSloka

    var body: some View {
        HStack {
            Text(sloka.name)
            Spacer()
            Text("Verses: \(splitSlokaVerses(sloka.text).count)")
                .foregroundStyle(.secondary)
        }
    }
}

private struct SlokasView: View {
    let model: Model
    @ObservedObject var database: Database

    var body: some View {
        Form {
            Section {
                ForEach(database.slokas) { sloka in
                    NavigationLink {
                        SlokaEditView(model: model, sloka: sloka)
                            .workspaceBack(parent: String(localized: "Slokas"), title: sloka.name)
                    } label: {
                        SlokaRowView(sloka: sloka)
                    }
                }
                .onDelete { offsets in
                    model.deleteSlokas(offsets: offsets)
                }
                CreateButtonView {
                    _ = model.createSloka()
                }
            } footer: {
                SwipeLeftToDeleteHelpView(kind: String(localized: "a sloka"))
            }
        }
        .navigationTitle("Slokas")
    }
}

private struct SlokaVersesView: View {
    let model: Model
    @ObservedObject var selected: SettingsSloka
    @ObservedObject var sloka: SlokaProvider
    @State private var query = ""

    var body: some View {
        let verses = splitSlokaVerses(selected.text)
        let found = findSlokaVerses(verses, query: query)
        let shownVerses = query.trimmingCharacters(in: .whitespaces).isEmpty ? Array(verses.indices) : found
        Form {
            Section {
                TextField("Verse number or words", text: $query)
                    .disableAutocorrection(true)
                    .textInputAutocapitalization(.never)
                    .submitLabel(.go)
                    .onSubmit {
                        if let verse = found.first {
                            model.showSlokaVerse(verse)
                        }
                    }
            } footer: {
                if shownVerses.isEmpty {
                    Text("No verse matches.")
                }
            }
            Section {
                ForEach(shownVerses, id: \.self) { index in
                    let verse = verses[index]
                    let shown = sloka.position == SlokaPosition(verse: index, shown: true)
                    Button {
                        if shown {
                            model.hideSloka()
                        } else {
                            model.showSlokaVerse(index)
                        }
                    } label: {
                        HStack(alignment: .firstTextBaseline) {
                            Text(String(index + 1))
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                                .frame(width: 34, alignment: .leading)
                            Text(verse)
                                .lineLimit(2)
                                .foregroundStyle(.primary)
                            Spacer()
                            if shown {
                                Image(systemName: "checkmark")
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            } footer: {
                Text("Tap a verse to show it on stream, tap it again to hide it.")
            }
        }
        .navigationTitle(selected.name)
    }
}

private struct SlokaJumpView: View {
    let model: Model
    let verses: [String]
    let position: SlokaPosition
    @State private var query = ""
    @FocusState private var focused: Bool

    private func go(_ verse: Int) {
        model.goToSlokaVerse(verse)
        query = ""
        focused = false
    }

    var body: some View {
        let found = findSlokaVerses(verses, query: query)
        HStack(spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("Verse number or words", text: $query)
                    .disableAutocorrection(true)
                    .textInputAutocapitalization(.never)
                    .submitLabel(.go)
                    .focused($focused)
                    .onSubmit {
                        if let verse = found.first {
                            go(verse)
                        }
                    }
            }
            .font(.subheadline)
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(RoundedRectangle(cornerRadius: 12).fill(workspaceSurfaceColor))
            Button {
                go(0)
            } label: {
                WorkspacePillLabelView(title: String(localized: "First"), image: "backward.end", fullWidth: false)
            }
            .buttonStyle(.plain)
            .disabled(position.verse == 0)
            .opacity(position.verse == 0 ? 0.4 : 1)
        }
        if !query.trimmingCharacters(in: .whitespaces).isEmpty {
            if found.isEmpty {
                Text("No verse matches.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            ForEach(found.prefix(4), id: \.self) { index in
                Button {
                    go(index)
                } label: {
                    HStack(alignment: .firstTextBaseline) {
                        Text(String(index + 1))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .frame(width: 34, alignment: .leading)
                        Text(verses[index])
                            .lineLimit(1)
                            .foregroundStyle(.white)
                        Spacer()
                    }
                    .font(.subheadline)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(RoundedRectangle(cornerRadius: 12).fill(workspaceSurfaceColor))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }
}

private struct SlokaControlsView: View {
    let model: Model
    @ObservedObject var database: Database
    @ObservedObject var selected: SettingsSloka
    @ObservedObject var sloka: SlokaProvider

    private func button(_ title: String, _ image: String, action: @escaping () -> Void) -> some View {
        Button {
            action()
        } label: {
            WorkspacePillLabelView(title: title, image: image)
        }
        .buttonStyle(.plain)
    }

    private func header(verses: [String]) -> some View {
        HStack {
            Menu {
                ForEach(database.slokas) { sloka in
                    Button(sloka.name) {
                        model.selectSloka(id: sloka.id)
                    }
                }
            } label: {
                Label(selected.name, systemImage: "chevron.up.chevron.down")
                    .font(.subheadline.weight(.medium))
                    .lineLimit(1)
            }
            Spacer()
            if !verses.isEmpty {
                NavigationLink {
                    SlokaVersesView(model: model, selected: selected, sloka: sloka)
                        .workspaceBack(parent: String(localized: "Overlays"), title: selected.name)
                } label: {
                    Label("\(sloka.position.verse + 1) of \(verses.count)", systemImage: "list.number")
                        .font(.subheadline)
                        .monospacedDigit()
                }
            }
        }
    }

    var body: some View {
        let verses = splitSlokaVerses(selected.text)
        let position = sloka.position
        header(verses: verses)
        if verses.indices.contains(position.verse) {
            Text(verses[position.verse])
                .font(.subheadline)
                .lineLimit(3)
                .foregroundStyle(position.shown ? .white : .secondary)
            HStack(spacing: 8) {
                button(String(localized: "Back"), "chevron.left") {
                    model.showPreviousSlokaVerse()
                }
                .disabled(!position.shown || position.verse == 0)
                .opacity(!position.shown || position.verse == 0 ? 0.4 : 1)
                if position.shown {
                    button(String(localized: "Hide"), "eye.slash") {
                        model.hideSloka()
                    }
                    if position.verse + 1 < verses.count {
                        button(String(localized: "Next"), "chevron.right") {
                            model.showNextSlokaVerse()
                        }
                    } else {
                        button(String(localized: "Finish"), "checkmark") {
                            model.showNextSlokaVerse()
                        }
                    }
                } else {
                    button(String(localized: "Show"), "eye") {
                        model.showSlokaVerse(position.verse)
                    }
                }
            }
            if verses.count > 1 {
                SlokaJumpView(model: model, verses: verses, position: position)
            }
        } else {
            Text("This sloka has no text yet.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }
}

struct SlokaCardView: View {
    let model: Model
    @ObservedObject var database: Database
    let sloka: SlokaProvider

    var body: some View {
        WorkspaceCardView(title: String(localized: "Sloka")) {
            if let selected = model.selectedSloka() {
                SlokaControlsView(model: model, database: database, selected: selected, sloka: sloka)
            }
            NavigationLink {
                SlokasView(model: model, database: database)
                    .workspaceBack(parent: String(localized: "Overlays"), title: String(localized: "Slokas"))
            } label: {
                WorkspacePillLabelView(title: database.slokas.isEmpty ? String(localized: "Add a sloka") :
                    String(localized: "Edit slokas"),
                    image: "text.book.closed")
            }
            .buttonStyle(.plain)
        }
    }
}
