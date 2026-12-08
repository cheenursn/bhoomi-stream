import PhotosUI
import SwiftUI

private struct ImageStepItemView: View {
    let model: Model
    let step: SettingsWidget
    let number: Int
    let isShown: Bool
    let onTap: () -> Void
    @State private var thumbnail: UIImage?

    var body: some View {
        Button {
            onTap()
        } label: {
            HStack {
                DraggableItemPrefixView()
                Image(systemName: "checkmark")
                    .opacity(isShown ? 1 : 0)
                    .foregroundStyle(.blue)
                if let thumbnail {
                    Image(uiImage: thumbnail)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 64, height: 36)
                } else {
                    Image(systemName: "photo")
                        .frame(width: 64, height: 36)
                }
                Text(String(localized: "Step \(number)"))
                    .foregroundStyle(.primary)
                Spacer()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .onAppear {
            if thumbnail == nil, let data = model.imageStorage.tryRead(id: step.id) {
                thumbnail = UIImage(data: data)
            }
        }
    }
}

private struct ImageStepsView: View {
    let model: Model
    @ObservedObject var database: Database
    @ObservedObject var sceneSelector: SceneSelector
    @State private var selectedItems: [PhotosPickerItem] = []
    @State private var shownStepId: UUID?

    private func updateShownStep() {
        shownStepId = model.shownImageStepInSelectedScene()?.id
    }

    private func addImages(_ items: [PhotosPickerItem]) {
        guard !items.isEmpty else {
            return
        }
        selectedItems = []
        Task { @MainActor in
            for item in items {
                if let data = try? await item.loadTransferable(type: Data.self) {
                    model.addImageStep(data: data)
                }
            }
        }
    }

    var body: some View {
        let steps = imageSteps(database: database)
        Section {
            ForEach(Array(steps.enumerated()), id: \.element.id) { index, step in
                ImageStepItemView(model: model,
                                  step: step,
                                  number: index + 1,
                                  isShown: shownStepId == step.id)
                {
                    model.toggleImageStep(step)
                    updateShownStep()
                }
            }
            .onMove { fromOffsets, toOffset in
                model.reorderImageSteps(fromOffsets: fromOffsets, toOffset: toOffset)
            }
            .onDelete { offsets in
                for index in offsets {
                    model.deleteImageStep(steps[index])
                }
                updateShownStep()
            }
            HStack {
                PhotosPicker(selection: $selectedItems, matching: .images) {
                    Label(String(localized: "Add images"), systemImage: "plus")
                }
                .buttonStyle(.borderless)
                Spacer()
                if !steps.isEmpty {
                    Button(String(localized: "Hide")) {
                        if let step = model.shownImageStepInSelectedScene() {
                            model.toggleImageStep(step)
                        }
                        updateShownStep()
                    }
                    .buttonStyle(.borderless)
                    .disabled(shownStepId == nil)
                    Button(String(localized: "Next")) {
                        model.showNextImageStep()
                        updateShownStep()
                    }
                    .buttonStyle(.borderless)
                    .bold()
                    .padding(.leading)
                }
            }
        } header: {
            Text("Images")
        } footer: {
            Text("Tap a step to show it on stream, tap it again to hide it. Next shows the following step.")
        }
        .onChange(of: selectedItems) { items in
            addImages(items)
        }
        .onChange(of: sceneSelector.sceneIndex) { _ in
            updateShownStep()
        }
        .onAppear {
            model.checkPhotoLibraryAuthorization()
            updateShownStep()
        }
    }
}

private struct NewOverlayView: View {
    let model: Model
    @ObservedObject var database: Database
    let onCreated: (SettingsScene) -> Void
    @State private var sourceSceneId: UUID?
    @State private var name = ""

    private func create() {
        guard let sourceSceneId, let scene = database.findScene(id: sourceSceneId) else {
            return
        }
        let newScene = model.duplicateSceneWithWidgets(scene, name: name.trim())
        name = ""
        model.makeToast(title: String(localized: "Created \(newScene.name)"))
        onCreated(newScene)
    }

    var body: some View {
        Section {
            Picker("From", selection: $sourceSceneId) {
                Text("Select").tag(nil as UUID?)
                ForEach(database.scenes) { scene in
                    Text(scene.name).tag(scene.id as UUID?)
                }
            }
            TextField(String(localized: "Name"), text: $name)
                .disableAutocorrection(true)
            Button("Create") {
                create()
            }
            .disabled(sourceSceneId == nil || name.trim().isEmpty)
        } header: {
            Text("New overlay from…")
        } footer: {
            Text("Copies the overlay and its widgets, so edits leave the original unchanged.")
        }
    }
}

private struct NewOverlayScreenView: View {
    let model: Model
    let database: Database
    @Environment(\.dismiss) var dismiss

    var body: some View {
        Form {
            NewOverlayView(model: model, database: database) { scene in
                if scene.enabled {
                    model.selectScene(id: scene.id)
                }
                dismiss()
            }
        }
        .navigationTitle("New overlay")
    }
}

private struct OverlayLinkPillView: View {
    let title: String
    let image: String

    var body: some View {
        Label(title, systemImage: image)
            .font(.subheadline.weight(.medium))
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(Capsule().fill(workspaceSurfaceColor))
    }
}

struct QuickButtonOverlaysView: View {
    let model: Model
    @ObservedObject var database: Database
    @ObservedObject var sceneSelector: SceneSelector

    init(model: Model, database: Database) {
        self.model = model
        self.database = database
        sceneSelector = model.sceneSelector
    }

    private func cards(scenes: [SettingsScene]) -> some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(Array(scenes.enumerated()), id: \.element.id) { index, scene in
                    let frame = model.widgetsInScene(scene).first { $0.type == .bhoomiBranding }
                    Button {
                        model.selectScene(id: scene.id)
                    } label: {
                        OverlayPreviewCardView(name: scene.name,
                                               selected: index == sceneSelector.sceneIndex,
                                               branding: frame?.bhoomiBranding ?? .init(),
                                               hasFrame: frame != nil)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
        }
        .scrollIndicators(.hidden)
    }

    private func links() -> some View {
        HStack(spacing: 8) {
            NavigationLink {
                NewOverlayScreenView(model: model, database: database)
                    .workspaceBack(parent: String(localized: "Overlays"), title: String(localized: "New overlay"))
            } label: {
                OverlayLinkPillView(title: String(localized: "New overlay"), image: "plus")
            }
            NavigationLink {
                Form {
                    ImageStepsView(model: model, database: database, sceneSelector: sceneSelector)
                }
                .navigationTitle("Image steps")
                .workspaceBack(parent: String(localized: "Overlays"), title: String(localized: "Image steps"))
            } label: {
                OverlayLinkPillView(title: String(localized: "Image steps"), image: "photo.stack")
            }
            Spacer(minLength: 0)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 12)
    }

    var body: some View {
        let scenes = model.enabledScenes
        GeometryReader { metrics in
            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: 12) {
                    cards(scenes: scenes)
                    SlokaCardView(model: model, database: database, sloka: model.sloka)
                        .padding(.horizontal, 12)
                    if sceneSelector.sceneIndex < scenes.count {
                        let scene = scenes[sceneSelector.sceneIndex]
                        OverlayInlineEditorView(model: model, scene: scene, wide: metrics.size.width > 520)
                            .id(scene.id)
                            .padding(.horizontal, 12)
                    }
                    links()
                }
                .padding(.vertical, 12)
            }
            .scrollIndicators(.hidden)
        }
        .workspacePanel()
        .navigationTitle("Overlays")
    }
}
