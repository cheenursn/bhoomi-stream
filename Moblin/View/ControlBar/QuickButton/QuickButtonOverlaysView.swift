import PhotosUI
import SwiftUI

private struct OverlayItemView: View {
    let model: Model
    @ObservedObject var scene: SettingsScene
    let isSelected: Bool
    let onEdit: () -> Void

    var body: some View {
        HStack {
            Button {
                model.selectScene(id: scene.id)
            } label: {
                HStack {
                    Image(systemName: "checkmark")
                        .opacity(isSelected ? 1 : 0)
                        .foregroundStyle(.blue)
                    Text(scene.name)
                        .foregroundStyle(.primary)
                    Spacer()
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            Button {
                onEdit()
            } label: {
                HStack(spacing: 4) {
                    Text("Edit")
                    Image(systemName: "chevron.right")
                        .font(.footnote.bold())
                }
            }
            .buttonStyle(.borderless)
        }
    }
}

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

struct QuickButtonOverlaysView: View {
    let model: Model
    @ObservedObject var database: Database
    @ObservedObject var sceneSelector: SceneSelector
    @State private var editingScene: SettingsScene?
    @State private var isEditing = false

    init(model: Model, database: Database) {
        self.model = model
        self.database = database
        sceneSelector = model.sceneSelector
    }

    private func edit(scene: SettingsScene) {
        editingScene = scene
        isEditing = true
    }

    var body: some View {
        Form {
            Section {
                ForEach(model.enabledScenes) { scene in
                    OverlayItemView(model: model,
                                    scene: scene,
                                    isSelected: sceneSelector.selectedSceneId == scene.id)
                    {
                        edit(scene: scene)
                    }
                }
            } footer: {
                Text("Tap an overlay to show it. Tap Edit to change its text, background and layers.")
            }
            ImageStepsView(model: model, database: database, sceneSelector: sceneSelector)
            NewOverlayView(model: model, database: database) { scene in
                if scene.enabled {
                    edit(scene: scene)
                }
            }
        }
        .navigationTitle("Overlays")
        .navigationDestination(isPresented: $isEditing) {
            if let editingScene {
                OverlayEditView(model: model, scene: editingScene)
            }
        }
    }
}
