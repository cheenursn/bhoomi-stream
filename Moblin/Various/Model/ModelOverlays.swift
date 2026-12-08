import UIKit

func deepCopyWidget(_ widget: SettingsWidget) -> SettingsWidget {
    let data = try! JSONEncoder().encode(widget)
    let copy = try! JSONDecoder().decode(SettingsWidget.self, from: data)
    copy.id = UUID()
    return copy
}

@MainActor
func copySceneWithWidgets(database: Database, scene: SettingsScene, name: String) -> SettingsScene {
    let newScene = scene.clone()
    newScene.name = makeUniqueName(name: name.isEmpty ? scene.name : name, existingNames: database.scenes)
    var copiedWidgetIds: [UUID: UUID] = [:]
    for sceneWidget in newScene.widgets {
        if let copiedWidgetId = copiedWidgetIds[sceneWidget.widgetId] {
            sceneWidget.widgetId = copiedWidgetId
            continue
        }
        guard let widget = database.findWidget(id: sceneWidget.widgetId), !widget.imageStep else {
            continue
        }
        let copy = deepCopyWidget(widget)
        copy.name = makeUniqueName(name: "\(newScene.name) \(widget.name)", existingNames: database.widgets)
        copyLayerImages(from: widget, to: copy)
        database.widgets.append(copy)
        copiedWidgetIds[widget.id] = copy.id
        sceneWidget.widgetId = copy.id
    }
    database.scenes.append(newScene)
    return newScene
}

private let overlayImageStorage = ImageStorage()

private func copyLayerImages(from widget: SettingsWidget, to copy: SettingsWidget) {
    if widget.type == .image, let data = overlayImageStorage.tryRead(id: widget.id) {
        overlayImageStorage.write(id: copy.id, data: data)
    }
    if let imageId = widget.imageFill.originalImageId, let data = overlayImageStorage.tryRead(id: imageId) {
        let newId = UUID()
        overlayImageStorage.write(id: newId, data: data)
        copy.imageFill.originalImageId = newId
    }
    if let imageId = widget.bhoomiBranding.backgroundImageId,
       let data = overlayImageStorage.tryRead(id: imageId)
    {
        let newId = UUID()
        overlayImageStorage.write(id: newId, data: data)
        copy.bhoomiBranding.backgroundImageId = newId
    }
}

func imageSteps(database: Database) -> [SettingsWidget] {
    database.widgets.filter { $0.type == .image && $0.imageStep }
}

func shownImageStep(database: Database, scene: SettingsScene) -> SettingsWidget? {
    let steps = imageSteps(database: database)
    for sceneWidget in scene.widgets {
        if let step = steps.first(where: { $0.id == sceneWidget.widgetId }) {
            return step
        }
    }
    return nil
}

func makeImageStep(database: Database) -> SettingsWidget {
    let widget = SettingsWidget(name: makeUniqueName(name: String(localized: "Image step"),
                                                     existingNames: database.widgets))
    widget.type = .image
    widget.imageStep = true
    database.widgets.append(widget)
    return widget
}

func showImageStep(database: Database, scene: SettingsScene, step: SettingsWidget) {
    let otherStepIds = Set(imageSteps(database: database).map(\.id)).subtracting([step.id])
    scene.widgets.removeAll { otherStepIds.contains($0.widgetId) }
    if !scene.widgets.contains(where: { $0.widgetId == step.id }) {
        let sceneWidget = SettingsSceneWidget(widget: step)
        sceneWidget.layout.alignment = .center
        sceneWidget.layout.x = 0
        sceneWidget.layout.y = 0
        sceneWidget.layout.size = 80
        sceneWidget.layout.updateXString()
        sceneWidget.layout.updateYString()
        sceneWidget.layout.updateSizeString()
        scene.widgets.append(sceneWidget)
    }
    step.enabled = true
}

func hideImageSteps(database: Database, scene: SettingsScene) {
    let stepIds = Set(imageSteps(database: database).map(\.id))
    scene.widgets.removeAll { stepIds.contains($0.widgetId) }
}

func nextImageStep(database: Database, scene: SettingsScene) -> SettingsWidget? {
    let steps = imageSteps(database: database)
    guard let shown = shownImageStep(database: database, scene: scene) else {
        return steps.first
    }
    guard let index = steps.firstIndex(where: { $0 === shown }), index + 1 < steps.count else {
        return nil
    }
    return steps[index + 1]
}

func moveImageSteps(database: Database, fromOffsets: IndexSet, toOffset: Int) {
    var steps = imageSteps(database: database)
    steps.move(fromOffsets: fromOffsets, toOffset: toOffset)
    var widgets = database.widgets
    var stepIndex = 0
    for index in widgets.indices where widgets[index].type == .image && widgets[index].imageStep {
        widgets[index] = steps[stepIndex]
        stepIndex += 1
    }
    database.widgets = widgets
}

extension Model {
    func addImageStep(data: Data) {
        let step = makeImageStep(database: database)
        imageStorage.write(id: step.id, data: data)
        resetSelectedScene(changeScene: false, attachCamera: false)
    }

    func deleteImageStep(_ step: SettingsWidget) {
        database.widgets.removeAll(where: { $0 === step })
        removeDeadWidgetsFromScenes()
        imageStorage.remove(id: step.id)
        resetSelectedScene(changeScene: false, attachCamera: false)
    }

    func reorderImageSteps(fromOffsets: IndexSet, toOffset: Int) {
        moveImageSteps(database: database, fromOffsets: fromOffsets, toOffset: toOffset)
    }

    func toggleImageStep(_ step: SettingsWidget) {
        guard let scene = getSelectedScene() else {
            return
        }
        if shownImageStep(database: database, scene: scene) === step {
            hideImageSteps(database: database, scene: scene)
        } else {
            showImageStep(database: database, scene: scene, step: step)
        }
        sceneUpdated()
    }

    func showNextImageStep() {
        guard let scene = getSelectedScene() else {
            return
        }
        if let step = nextImageStep(database: database, scene: scene) {
            showImageStep(database: database, scene: scene, step: step)
        } else {
            hideImageSteps(database: database, scene: scene)
        }
        sceneUpdated()
    }

    func shownImageStepInSelectedScene() -> SettingsWidget? {
        guard let scene = getSelectedScene() else {
            return nil
        }
        return shownImageStep(database: database, scene: scene)
    }

    @discardableResult
    func duplicateSceneWithWidgets(_ scene: SettingsScene, name: String) -> SettingsScene {
        let newScene = copySceneWithWidgets(database: database, scene: scene, name: name)
        fixAlertMedias()
        resetSelectedScene(changeScene: false, attachCamera: false)
        for widget in widgetsInScene(newScene) where widget.type == .text {
            textWidgetTextChanged(widget: widget)
        }
        return newScene
    }

    func widgetsInScene(_ scene: SettingsScene) -> [SettingsWidget] {
        scene.widgets.compactMap { database.findWidget(id: $0.widgetId) }
    }

    func overlayLayers(_ scene: SettingsScene) -> [(SettingsSceneWidget, SettingsWidget)] {
        scene.widgets.compactMap { sceneWidget in
            guard let widget = database.findWidget(id: sceneWidget.widgetId),
                  [.image, .text].contains(widget.type), !widget.imageStep
            else {
                return nil
            }
            return (sceneWidget, widget)
        }
    }

    private func addOverlayLayer(_ widget: SettingsWidget,
                                 scene: SettingsScene,
                                 size: Double,
                                 alignment: SettingsAlignment = .center,
                                 y: Double = 0)
    {
        database.widgets.append(widget)
        let sceneWidget = SettingsSceneWidget(widget: widget)
        sceneWidget.layout.alignment = alignment
        sceneWidget.layout.x = 0
        sceneWidget.layout.y = y
        sceneWidget.layout.size = size
        sceneWidget.layout.updateXString()
        sceneWidget.layout.updateYString()
        sceneWidget.layout.updateSizeString()
        scene.widgets.append(sceneWidget)
        resetSelectedScene(changeScene: false, attachCamera: false)
        storeSettings()
    }

    func addOverlayImageLayer(scene: SettingsScene, data: Data) {
        let widget = SettingsWidget(name: makeUniqueName(name: String(localized: "Image"),
                                                         existingNames: database.widgets))
        widget.type = .image
        imageStorage.write(id: widget.id, data: data)
        addOverlayLayer(widget, scene: scene, size: 30)
    }

    func addOverlayTextLayer(scene: SettingsScene) {
        addOverlayTextLayer(scene: scene,
                            name: String(localized: "Text"),
                            format: String(localized: "Your text"),
                            fontSize: 50)
    }

    func addOverlayPanchangamLayer(scene: SettingsScene) {
        addOverlayTextLayer(scene: scene,
                            name: String(localized: "Panchangam"),
                            format: panchangamOverlayFormat,
                            fontSize: 30)
    }

    func addOverlayObservanceLayer(scene: SettingsScene) {
        addOverlayTextLayer(scene: scene,
                            name: String(localized: "Observance"),
                            format: "{observance}",
                            fontSize: 40)
    }

    func addOverlaySlokaLayer(scene: SettingsScene) {
        addOverlayTextLayer(scene: scene,
                            name: String(localized: "Sloka"),
                            format: "{sloka}",
                            fontSize: 40,
                            textAlignment: .center,
                            alignment: .bottomCenter,
                            y: 10)
    }

    private func addOverlayTextLayer(scene: SettingsScene,
                                     name: String,
                                     format: String,
                                     fontSize: Int,
                                     textAlignment: SettingsHorizontalAlignment = .leading,
                                     alignment: SettingsAlignment = .center,
                                     y: Double = 0)
    {
        let widget = SettingsWidget(name: makeUniqueName(name: name, existingNames: database.widgets))
        widget.type = .text
        widget.text.formatString = format
        widget.text.fontSize = fontSize
        widget.text.fontSizeFloat = Float(fontSize)
        widget.text.horizontalAlignment = textAlignment
        addOverlayLayer(widget, scene: scene, size: 100, alignment: alignment, y: y)
        textWidgetTextChanged(widget: widget)
    }

    func deleteOverlayLayer(scene: SettingsScene, sceneWidget: SettingsSceneWidget) {
        let widgetId = sceneWidget.widgetId
        scene.widgets.removeAll { $0 === sceneWidget }
        let stillUsed = database.scenes.contains { $0.widgets.contains { $0.widgetId == widgetId } }
        if !stillUsed {
            if let originalImageId = database.findWidget(id: widgetId)?.imageFill.originalImageId {
                imageStorage.remove(id: originalImageId)
            }
            database.widgets.removeAll { $0.id == widgetId }
            imageStorage.remove(id: widgetId)
        }
        resetSelectedScene(changeScene: false, attachCamera: false)
        storeSettings()
    }

    private func renderOverlayImageFill(widget: SettingsWidget) {
        let canvasSize = media.getCanvasSize()
        guard let originalImageId = widget.imageFill.originalImageId,
              let data = imageStorage.tryRead(id: originalImageId),
              let image = UIImage(data: data),
              image.size.width > 0, image.size.height > 0,
              canvasSize.width > 0, canvasSize.height > 0
        else {
            return
        }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let filled = UIGraphicsImageRenderer(size: canvasSize, format: format).pngData { _ in
            image.draw(in: widget.imageFill.drawRect(imageSize: image.size, frameSize: canvasSize))
        }
        imageStorage.write(id: widget.id, data: filled)
    }

    func fillOverlayWithImageLayer(scene: SettingsScene, sceneWidget: SettingsSceneWidget, widget: SettingsWidget) {
        if widget.imageFill.originalImageId == nil, let data = imageStorage.tryRead(id: widget.id) {
            let id = UUID()
            imageStorage.write(id: id, data: data)
            widget.imageFill.originalImageId = id
        }
        renderOverlayImageFill(widget: widget)
        sceneWidget.layout.alignment = .center
        sceneWidget.layout.x = 0
        sceneWidget.layout.y = 0
        sceneWidget.layout.size = 100
        sceneWidget.layout.updateXString()
        sceneWidget.layout.updateYString()
        sceneWidget.layout.updateSizeString()
        scene.widgets.removeAll { $0 === sceneWidget }
        scene.widgets.insert(sceneWidget, at: 0)
        resetSelectedScene(changeScene: false, attachCamera: false)
        storeSettings()
    }

    func stopFillingOverlayWithImageLayer(sceneWidget: SettingsSceneWidget, widget: SettingsWidget) {
        guard let originalImageId = widget.imageFill.originalImageId else {
            return
        }
        if let data = imageStorage.tryRead(id: originalImageId) {
            imageStorage.write(id: widget.id, data: data)
        }
        imageStorage.remove(id: originalImageId)
        widget.imageFill.originalImageId = nil
        widget.imageFill.zoom = 1
        widget.imageFill.panX = 0
        widget.imageFill.panY = 0
        sceneWidget.layout.size = 30
        sceneWidget.layout.updateSizeString()
        resetSelectedScene(changeScene: false, attachCamera: false)
        storeSettings()
    }

    func overlayImageFillChanged(widget: SettingsWidget) {
        renderOverlayImageFill(widget: widget)
        resetSelectedScene(changeScene: false, attachCamera: false)
        storeSettings()
    }

    func replaceOverlayLayerImage(widget: SettingsWidget, data: Data) {
        if let originalImageId = widget.imageFill.originalImageId {
            imageStorage.write(id: originalImageId, data: data)
            widget.imageFill.zoom = 1
            widget.imageFill.panX = 0
            widget.imageFill.panY = 0
            renderOverlayImageFill(widget: widget)
        } else {
            imageStorage.write(id: widget.id, data: data)
        }
        resetSelectedScene(changeScene: false, attachCamera: false)
        storeSettings()
    }

    func setOverlayBackgroundImage(widget: SettingsWidget, data: Data?) {
        if let old = widget.bhoomiBranding.backgroundImageId {
            imageStorage.remove(id: old)
            widget.bhoomiBranding.backgroundImageId = nil
        }
        if let data {
            let id = UUID()
            imageStorage.write(id: id, data: data)
            widget.bhoomiBranding.backgroundImageId = id
        }
        resetSelectedScene(changeScene: false, attachCamera: false)
        storeSettings()
    }
}
