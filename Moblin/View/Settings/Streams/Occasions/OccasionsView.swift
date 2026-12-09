import SwiftUI

private struct OccasionObservanceView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var occasion: SettingsOccasion
    @State private var upcoming: [String] = []

    var body: some View {
        Section {
            TextField("For example Ekadasi", text: $occasion.observance)
                .autocorrectionDisabled()
            if !upcoming.isEmpty {
                Menu {
                    ForEach(upcoming, id: \.self) { name in
                        Button(name) {
                            occasion.observance = name
                            if occasion.name.hasPrefix(SettingsOccasion.baseName) {
                                occasion.name = name
                            }
                        }
                    }
                } label: {
                    Label("Pick from the next 60 days", systemImage: "calendar")
                }
            }
        } header: {
            Text("Suggest on days with")
        } footer: {
            Text("The Go live screen picks this preset on days whose observance contains this text. Leave it empty to only choose it yourself.")
        }
        .onAppear {
            model.upcomingObservances { upcoming = $0 }
        }
    }
}

private struct OccasionYouTubeView: View {
    @ObservedObject var occasion: SettingsOccasion

    var body: some View {
        Section {
            TextField("Stream's title", text: $occasion.title, axis: .vertical)
            KeywordHelpLinkView(target: .title, text: $occasion.title)
        } header: {
            Text("YouTube title")
        }
        Section {
            TextField("Stream's description", text: $occasion.description, axis: .vertical)
                .lineLimit(3 ... 10)
            KeywordHelpLinkView(target: .description, text: $occasion.description)
        } header: {
            Text("YouTube description")
        } footer: {
            Text("Leave empty to use the stream's own. Used when a new broadcast is created.")
        }
    }
}

struct OccasionView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var database: Database
    @ObservedObject var occasion: SettingsOccasion

    var body: some View {
        Form {
            Section {
                TextField("Name", text: $occasion.name)
            } header: {
                Text("Name")
            }
            OccasionObservanceView(occasion: occasion)
            Section {
                Picker("Scene", selection: $occasion.sceneId) {
                    Text("Keep the current scene").tag(UUID?.none)
                    ForEach(database.scenes) { scene in
                        Text(scene.name).tag(UUID?.some(scene.id))
                    }
                }
                Picker("Sloka", selection: $occasion.slokaId) {
                    Text("Keep the current sloka").tag(UUID?.none)
                    ForEach(database.slokas) { sloka in
                        Text(sloka.name).tag(UUID?.some(sloka.id))
                    }
                }
            } header: {
                Text("Overlays")
            } footer: {
                Text("Switched to when you go live or record with this preset.")
            }
            OccasionYouTubeView(occasion: occasion)
        }
        .navigationTitle(occasion.name)
        .onDisappear {
            model.storeSettings()
        }
    }
}

struct OccasionsView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var database: Database
    @State private var created: SettingsOccasion?

    var body: some View {
        Form {
            Section {
                ForEach(database.occasions) { occasion in
                    NavigationLink {
                        OccasionView(database: database, occasion: occasion)
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(occasion.name)
                            if !occasion.observance.isEmpty {
                                Text(occasion.observance)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                .onDelete { offsets in
                    model.deleteOccasions(offsets: offsets)
                }
                Button {
                    created = model.createOccasion()
                } label: {
                    Label("Add occasion", systemImage: "plus")
                }
            } footer: {
                Text("An occasion sets the scene, sloka, and YouTube title for a festival or temple day in one tap on the Go live screen.")
            }
        }
        .navigationTitle("Occasions")
        .navigationDestination(isPresented: Binding(get: { created != nil },
                                                    set: { if !$0 { created = nil } }))
        {
            if let created {
                OccasionView(database: database, occasion: created)
            }
        }
    }
}
