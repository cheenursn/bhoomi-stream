import SwiftUI

let settingsHalfWidth = 350.0

private struct AppModeView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var database: Database

    var body: some View {
        Picker("App mode", selection: $database.appMode) {
            ForEach(SettingsAppMode.allCases, id: \.self) {
                Text($0.toString())
            }
        }
        .disabled(model.isLive || model.isRecording)
        .onChange(of: database.appMode) { _ in
            model.appModeChanged()
        }
    }
}

private struct SettingsItem: Identifiable {
    let title: String
    let image: String
    let destination: () -> AnyView

    var id: String {
        title
    }

    init(_ title: String, _ image: String, @ViewBuilder _ destination: @escaping () -> some View) {
        self.title = title
        self.image = image
        self.destination = { AnyView(destination()) }
    }
}

private struct SettingsGroup: Identifiable {
    let title: String
    let items: [SettingsItem]

    var id: String {
        title
    }
}

private struct SettingsItemView: View {
    let item: SettingsItem

    var body: some View {
        NavigationLink {
            item.destination()
                .workspaceBack(parent: String(localized: "Settings"), title: item.title)
        } label: {
            HStack(spacing: 10) {
                Image(systemName: item.image)
                    .font(.system(size: 16))
                    .frame(width: 34, height: 34)
                    .background(RoundedRectangle(cornerRadius: 9).fill(workspaceSurfaceColor))
                Text(item.title)
                    .font(.subheadline)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .foregroundStyle(.white)
            .padding(8)
            .background(RoundedRectangle(cornerRadius: 12).fill(workspaceSurfaceLowColor))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct SettingsView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var database: Database
    @State private var search = ""

    private func streamingItems() -> [SettingsItem] {
        var items = [
            SettingsItem(String(localized: "YouTube streams"), "play.rectangle.fill") {
                YouTubeStreamsView(database: database, createStreamWizard: model.createStreamWizard) {}
            },
            SettingsItem(String(localized: "Scenes"), "photo.on.rectangle") {
                ScenesSettingsView(model: model, database: database)
            },
            SettingsItem(String(localized: "Chat"), "message") {
                ChatSettingsView(model: model, database: database, chat: database.chat, stream: model.stream)
            },
            SettingsItem(String(localized: "Display"), "rectangle.inset.topright.fill") {
                DisplaySettingsView(database: database)
            },
            SettingsItem(String(localized: "Camera"), "camera") {
                CameraSettingsView(database: database, stream: model.stream, color: database.color)
            },
        ]
        if database.showAllSettings {
            items += [
                SettingsItem(String(localized: "Audio"), "waveform") {
                    AudioSettingsView(database: database,
                                      stream: model.stream,
                                      mic: model.mic,
                                      debug: database.debug,
                                      audio: database.audio)
                },
                SettingsItem(String(localized: "Macros"), "increase.indent") {
                    MacrosSettingsView(model: model, database: database, macros: database.macros)
                },
            ]
        }
        items.append(SettingsItem(String(localized: "Location"), "location") {
            LocationSettingsView(database: database,
                                 location: database.location,
                                 locationManager: model.locationManager,
                                 stream: $model.stream)
        })
        return items
    }

    private func connectionItems() -> [SettingsItem] {
        var items: [SettingsItem] = []
        if database.showAllSettings {
            items += [
                SettingsItem(String(localized: "Ingests"), "server.rack") {
                    IngestsSettingsView(model: model, database: database)
                },
                SettingsItem(String(localized: "Talkback"), "speaker.wave.2.bubble.left") {
                    TalkbackSettingsView(model: model, mics: database.mics, talkback: database.talkback)
                },
            ]
        }
        items.append(SettingsItem(String(localized: "Moblink"), "app.connected.to.app.below.fill") {
            MoblinkSettingsView(status: model.statusOther, streamer: database.moblink.streamer)
        })
        if database.showAllSettings {
            items += [
                SettingsItem(String(localized: "Media players"), "play.rectangle.on.rectangle") {
                    MediaPlayersSettingsView(model: model, mediaPlayers: database.mediaPlayers)
                },
                SettingsItem(String(localized: "Apple Music"), "music.note") {
                    AppleMusicSettingsView(model: model, musicPlaylist: model.musicPlaylist)
                },
                SettingsItem(String(localized: "Remote control"), "appletvremote.gen1") {
                    RemoteControlSettingsView(database: database, stream: $model.stream)
                },
            ]
            if !isMac() {
                items.append(SettingsItem(String(localized: "Moblin Cloud"), "cloud") {
                    MoblinCloudSettingsView(model: model, database: database, moblinCloud: database.moblinCloud)
                })
            }
        }
        return items
    }

    private func controllerItems() -> [SettingsItem] {
        var items = [
            SettingsItem(String(localized: "Gimbal"), "iphone.dock.motorized.viewfinder") {
                GimbalSettingsView(model: model, gimbal: database.gimbal)
            },
            SettingsItem(String(localized: "Selfie stick"), "line.diagonal") {
                SelfieStickSettingsView(model: model, selfieStick: database.selfieStick)
            },
            SettingsItem(String(localized: "Game controllers"), "gamecontroller") {
                GameControllersSettingsView(model: model, database: database)
            },
        ]
        if #available(iOS 17.0, *) {
            items.append(SettingsItem(String(localized: "Keyboard"), "keyboard") {
                KeyboardSettingsView(model: model, keyboard: database.keyboard)
            })
        }
        #if !targetEnvironment(macCatalyst)
        if isPad() {
            items.append(SettingsItem(String(localized: "Stream decks"), "square.grid.3x3.square") {
                StreamDecksSettingsView(model: model,
                                        streamDeck: model.streamDeck,
                                        streamDecks: database.streamDecks)
            })
        }
        #endif
        if isPhone() {
            items.append(SettingsItem(String(localized: "Apple Watch"), "applewatch") {
                WatchSettingsView(model: model, watch: database.watch)
            })
        }
        return items
    }

    private func deviceItems() -> [SettingsItem] {
        [
            SettingsItem(String(localized: "DJI devices"), "camera.aperture") {
                DjiDevicesSettingsView(model: model, djiDevices: database.djiDevices)
            },
            SettingsItem(String(localized: "GoPro"), "video") {
                GoProSettingsView()
            },
            SettingsItem(String(localized: "Cat printers"), "pawprint") {
                CatPrintersSettingsView(model: model, catPrinters: database.catPrinters)
            },
            SettingsItem(String(localized: "Tesla"), "car.side") {
                TeslaSettingsView(tesla: model.tesla)
            },
            SettingsItem(String(localized: "Workout devices"), "figure.walk.motion") {
                WorkoutDevicesSettingsView(model: model, workoutDevices: database.workoutDevices)
            },
            SettingsItem(String(localized: "Black Shark coolers"), "fan") {
                BlackSharkCoolerDevicesSettingsView(model: model,
                                                    blackSharkCoolerDevices: database.blackSharkCoolerDevices)
            },
        ]
    }

    private func libraryItems() -> [SettingsItem] {
        var items = [
            SettingsItem(String(localized: "Recordings"), "photo.on.rectangle.angled") {
                RecordingsSettingsView(model: model)
            },
        ]
        if database.showAllSettings {
            items.append(SettingsItem(String(localized: "Streaming history"), "text.book.closed") {
                StreamingHistorySettingsView(model: model)
            })
        }
        return items
    }

    private func helpItems() -> [SettingsItem] {
        var items = [
            SettingsItem(String(localized: "Help and support"), "questionmark.circle") {
                HelpAndSupportSettingsView()
            },
            SettingsItem(String(localized: "Store"), "cart") {
                StoreSettingsView(model: model, store: model.store)
            },
        ]
        if database.showAllSettings {
            items += [
                SettingsItem(String(localized: "About"), "info.circle") {
                    AboutSettingsView()
                },
                SettingsItem(String(localized: "Debug"), "ladybug") {
                    DebugSettingsView(model: model, debug: database.debug)
                },
                SettingsItem(String(localized: "Import and export settings"), "square.and.arrow.up.on.square") {
                    ImportExportSettingsView(model: model)
                },
                SettingsItem(String(localized: "Deep link creator"), "link.badge.plus") {
                    DeepLinkCreatorSettingsView(deepLinkCreator: database.deepLinkCreator)
                },
            ]
        }
        return items
    }

    private func groups() -> [SettingsGroup] {
        var groups = [
            SettingsGroup(title: String(localized: "Streaming"), items: streamingItems()),
            SettingsGroup(title: String(localized: "Connections"), items: connectionItems()),
        ]
        if database.showAllSettings {
            groups += [
                SettingsGroup(title: String(localized: "Controllers"), items: controllerItems()),
                SettingsGroup(title: String(localized: "Devices"), items: deviceItems()),
            ]
        }
        groups += [
            SettingsGroup(title: String(localized: "Library"), items: libraryItems()),
            SettingsGroup(title: String(localized: "Help"), items: helpItems()),
        ]
        let query = search.trim().lowercased()
        guard !query.isEmpty else {
            return groups
        }
        return groups
            .map { SettingsGroup(title: $0.title, items: $0.items.filter { $0.title.lowercased().contains(query) }) }
            .filter { !$0.items.isEmpty }
    }

    private func searchField() -> some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField("Search settings", text: $search)
                .disableAutocorrection(true)
                .textInputAutocapitalization(.never)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 12).fill(workspaceSurfaceColor))
    }

    private func general() -> some View {
        WorkspaceCardView(title: String(localized: "General")) {
            if database.showAllSettings, !isMac() {
                AppModeView(database: database)
            }
            Toggle("Show all settings", isOn: $database.showAllSettings)
            HStack(spacing: 8) {
                SettingsSaveView(model: model)
                    .padding(.vertical, 9)
                    .background(RoundedRectangle(cornerRadius: 12).fill(workspaceSurfaceColor))
                SettingsResetView(model: model)
                    .padding(.vertical, 9)
                    .background(RoundedRectangle(cornerRadius: 12).fill(workspaceSurfaceColor))
            }
        }
        .font(.subheadline)
    }

    var body: some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 12) {
                searchField()
                if model.isLive {
                    Label("Settings that would stop the stream are disabled when live.",
                          systemImage: "info.circle.fill")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                ForEach(groups()) { group in
                    WorkspaceCardView(title: group.title) {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 170), spacing: 8)], spacing: 8) {
                            ForEach(group.items) { item in
                                SettingsItemView(item: item)
                            }
                        }
                    }
                }
                if search.trim().isEmpty {
                    general()
                }
            }
            .padding(12)
        }
        .scrollIndicators(.hidden)
        .workspacePanel()
        .navigationTitle("Settings")
    }
}
