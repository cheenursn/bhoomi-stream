import PhotosUI
import SwiftUI

private func loadPickedImage(_ item: PhotosPickerItem?, onLoaded: @escaping @MainActor (Data) -> Void) {
    item?.loadTransferable(type: Data.self) { result in
        guard case let .success(data?) = result,
              let image = UIImage(data: data),
              let png = image.pngData()
        else {
            return
        }
        DispatchQueue.main.async {
            onLoaded(png)
        }
    }
}

private struct OverlayTextLayerEditView: View {
    let model: Model
    @ObservedObject var widget: SettingsWidget
    @ObservedObject var text: SettingsWidgetText

    var body: some View {
        Section {
            MultiLineTextFieldView(value: $text.formatString, placeholder: String(localized: "Text"))
                .disableAutocorrection(true)
                .onChange(of: text.formatString) { _ in
                    model.textWidgetTextChanged(widget: widget)
                }
            KeywordHelpLinkView(target: .overlay, text: $text.formatString) {
                model.textWidgetTextChanged(widget: widget)
            }
            HStack {
                Text("Size")
                Slider(value: $text.fontSizeFloat, in: 10 ... 200, step: 5)
                    .onChange(of: text.fontSizeFloat) { _ in
                        text.fontSize = Int(text.fontSizeFloat)
                        model.textWidgetFontSizeChanged(widget: widget)
                    }
                Text(String(Int(text.fontSizeFloat)))
                    .frame(width: 35)
            }
            NavigationLink {
                Form {
                    WidgetSettingsSectionsView(model: model, database: model.database, widget: widget)
                }
                .navigationTitle(widget.name)
            } label: {
                Text("Font, colors and more")
            }
        } header: {
            Text("Text")
        }
    }
}

private struct OverlayImageCropView: View {
    let model: Model
    let widget: SettingsWidget
    @ObservedObject var fill: SettingsWidgetImageFill
    @State private var image: UIImage?
    @State private var dragStart: CGPoint?
    @State private var zoomStart: Double?

    private func pan(_ start: Double, _ translation: Double, _ slack: Double) -> Double {
        guard slack < 0 else {
            return start
        }
        return (start + 2 * translation / slack).clamped(to: -1 ... 1)
    }

    private func preview(image: UIImage, canvasSize: CGSize) -> some View {
        GeometryReader { metrics in
            let rect = fill.drawRect(imageSize: image.size, frameSize: metrics.size)
            Image(uiImage: image)
                .resizable()
                .frame(width: rect.width, height: rect.height)
                .offset(x: rect.minX, y: rect.minY)
                .frame(width: metrics.size.width, height: metrics.size.height, alignment: .topLeading)
                .clipped()
                .contentShape(Rectangle())
                .gesture(
                    DragGesture()
                        .onChanged { value in
                            let start = dragStart ?? CGPoint(x: fill.panX, y: fill.panY)
                            dragStart = start
                            fill.panX = pan(start.x, value.translation.width, metrics.size.width - rect.width)
                            fill.panY = pan(start.y, value.translation.height, metrics.size.height - rect.height)
                        }
                        .onEnded { _ in
                            dragStart = nil
                            model.overlayImageFillChanged(widget: widget)
                        }
                )
                .simultaneousGesture(
                    MagnificationGesture()
                        .onChanged { value in
                            let start = zoomStart ?? fill.zoom
                            zoomStart = start
                            fill.zoom = (start * value).clamped(to: 1 ... 5)
                        }
                        .onEnded { _ in
                            zoomStart = nil
                            model.overlayImageFillChanged(widget: widget)
                        }
                )
        }
        .aspectRatio(canvasSize.width / canvasSize.height, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }

    private func slider(_ title: LocalizedStringKey, _ value: Binding<Double>, _ range: ClosedRange<Double>)
        -> some View
    {
        HStack {
            Text(title)
            Slider(value: value, in: range) { editing in
                if !editing {
                    model.overlayImageFillChanged(widget: widget)
                }
            }
        }
    }

    var body: some View {
        Section {
            let canvasSize = model.media.getCanvasSize()
            if let image, canvasSize.width > 0, canvasSize.height > 0 {
                preview(image: image, canvasSize: canvasSize)
            }
            slider("Zoom", $fill.zoom, 1 ... 5)
            slider("Left–right", $fill.panX, -1 ... 1)
            slider("Up–down", $fill.panY, -1 ... 1)
            Button("Reset crop") {
                fill.zoom = 1
                fill.panX = 0
                fill.panY = 0
                model.overlayImageFillChanged(widget: widget)
            }
        } header: {
            Text("Crop")
        } footer: {
            Text("Drag the preview to move the image and pinch to zoom. The preview shows what fills the overlay.")
        }
        .onAppear {
            image = fill.originalImageId
                .flatMap { model.imageStorage.tryRead(id: $0) }
                .flatMap { UIImage(data: $0) }
        }
    }
}

private struct OverlayCommitTextFieldView: View {
    let title: String
    let value: String
    let onCommit: (String) -> Void
    @State private var draft = ""
    @FocusState private var focused: Bool

    private func commit() {
        if draft != value {
            onCommit(draft)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            TextField(title, text: $draft)
                .disableAutocorrection(true)
                .focused($focused)
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(RoundedRectangle(cornerRadius: 10).fill(workspaceSurfaceLowColor))
                .onSubmit {
                    commit()
                }
                .onChange(of: focused) { focused in
                    if !focused {
                        commit()
                    }
                }
        }
        .onAppear {
            draft = value
        }
        .onDisappear {
            commit()
        }
    }
}

private struct OverlayColorSwatchesView: View {
    let selected: SettingsWidgetBhoomiBrandingColorScheme
    let onSelected: (SettingsWidgetBhoomiBrandingColorScheme) -> Void

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 10) {
                ForEach(SettingsWidgetBhoomiBrandingColorScheme.allCases.filter { $0 != .custom },
                        id: \.self)
                { scheme in
                    if let colors = scheme.colors() {
                        Button {
                            onSelected(scheme)
                        } label: {
                            Circle()
                                .fill(colors.background.color())
                                .overlay(Circle().stroke(colors.accent.color(), lineWidth: 4))
                                .overlay(
                                    Image(systemName: "checkmark")
                                        .font(.caption.bold())
                                        .foregroundStyle(colors.text.color())
                                        .opacity(selected == scheme ? 1 : 0)
                                )
                                .frame(width: 34, height: 34)
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel(scheme.toString())
                    }
                }
            }
            .padding(.vertical, 4)
        }
        .scrollIndicators(.hidden)
    }
}

private struct OverlayPositionGridView: View {
    let selected: SettingsAlignment
    let onSelected: (SettingsAlignment) -> Void

    var body: some View {
        HStack {
            Text("Position")
            Spacer()
            VStack(spacing: 4) {
                ForEach([
                    [SettingsAlignment.topLeft, .topCenter, .topRight],
                    [.leftCenter, .center, .rightCenter],
                    [.bottomLeft, .bottomCenter, .bottomRight],
                ], id: \.self) { row in
                    HStack(spacing: 4) {
                        ForEach(row, id: \.self) { alignment in
                            Button {
                                onSelected(alignment)
                            } label: {
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(selected == alignment ? Color.accentColor : Color.gray.opacity(0.3))
                                    .frame(width: 44, height: 28)
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                }
            }
        }
    }
}

private struct OverlayLayerEditView: View {
    let model: Model
    @ObservedObject var database: Database
    let scene: SettingsScene
    @ObservedObject var sceneWidget: SettingsSceneWidget
    @ObservedObject var widget: SettingsWidget
    @ObservedObject var fill: SettingsWidgetImageFill
    @Environment(\.dismiss) var dismiss
    @State private var selectedImage: PhotosPickerItem?
    @State private var imageVersion = 0

    private func imageSections() -> some View {
        Group {
            Section {
                PhotosPicker(selection: $selectedImage, matching: .images) {
                    Label("Replace image", systemImage: "photo")
                }
                .onChange(of: selectedImage) { item in
                    loadPickedImage(item) { data in
                        model.replaceOverlayLayerImage(widget: widget, data: data)
                        selectedImage = nil
                        imageVersion += 1
                    }
                }
                if fill.originalImageId == nil {
                    Button {
                        model.fillOverlayWithImageLayer(scene: scene, sceneWidget: sceneWidget, widget: widget)
                    } label: {
                        Label("Fill the whole overlay", systemImage: "arrow.up.left.and.arrow.down.right")
                    }
                } else {
                    Button {
                        model.stopFillingOverlayWithImageLayer(sceneWidget: sceneWidget, widget: widget)
                    } label: {
                        Label("Stop filling the overlay", systemImage: "arrow.down.right.and.arrow.up.left")
                    }
                }
            } header: {
                Text("Image")
            } footer: {
                if fill.originalImageId == nil {
                    Text("Fill crops the image to cover the whole overlay and puts it behind everything else.")
                }
            }
            if fill.originalImageId != nil {
                OverlayImageCropView(model: model, widget: widget, fill: fill)
                    .id(imageVersion)
            }
        }
    }

    private func positionSection() -> some View {
        Section {
            OverlayPositionGridView(selected: sceneWidget.layout.alignment) {
                sceneWidget.layout.alignment = $0
                sceneWidget.layout.x = 2
                sceneWidget.layout.y = 2
                sceneWidget.layout.updateXString()
                sceneWidget.layout.updateYString()
                model.sceneUpdated()
            }
            HStack {
                Text("Size")
                Slider(value: $sceneWidget.layout.size, in: 5 ... 100, step: 1)
                    .onChange(of: sceneWidget.layout.size) { _ in
                        sceneWidget.layout.updateSizeString()
                        model.sceneUpdatedThrottled()
                    }
                Text("\(Int(sceneWidget.layout.size))%")
                    .frame(width: 50, alignment: .trailing)
                    .monospacedDigit()
            }
            NavigationLink {
                Form {
                    WidgetLayoutView(model: model,
                                     database: model.database,
                                     layout: $sceneWidget.layout,
                                     widget: widget,
                                     numericInput: $database.sceneNumericInput)
                }
                .navigationTitle("Advanced")
            } label: {
                Text("Advanced")
            }
        } header: {
            Text("Position and size")
        }
    }

    var body: some View {
        Form {
            if widget.type == .text {
                OverlayTextLayerEditView(model: model, widget: widget, text: widget.text)
            } else {
                imageSections()
            }
            if fill.originalImageId == nil {
                positionSection()
            }
            Section {
                Button("Delete layer", role: .destructive) {
                    model.deleteOverlayLayer(scene: scene, sceneWidget: sceneWidget)
                    dismiss()
                }
            }
        }
        .navigationTitle(widget.type == .text ? String(localized: "Text layer") : String(localized: "Image layer"))
        .onDisappear {
            model.storeSettings()
        }
    }
}

private struct OverlayTextCardView: View {
    let model: Model
    @ObservedObject var branding: SettingsWidgetBhoomiBranding

    private func update() {
        model.resetSelectedScene(changeScene: false, attachCamera: false)
        model.storeSettings()
    }

    var body: some View {
        WorkspaceCardView(title: String(localized: "Title and footer")) {
            OverlayCommitTextFieldView(title: String(localized: "Title"), value: branding.header) {
                branding.header = $0
                update()
            }
            OverlayCommitTextFieldView(title: String(localized: "Footer"), value: branding.footer) {
                branding.footer = $0
                update()
            }
            OverlayColorSwatchesView(selected: branding.colorScheme) {
                branding.setColorScheme($0)
                update()
            }
            NavigationLink {
                Form {
                    Section {
                        Toggle("Show logo", isOn: $branding.showLogo)
                            .onChange(of: branding.showLogo) { _ in
                                update()
                            }
                    }
                    Section {
                        BhoomiTextStyleSettingsView(style: branding.titleStyle, onChange: update)
                    } header: {
                        Text("Title text")
                    }
                    Section {
                        BhoomiTextStyleSettingsView(style: branding.footerStyle, onChange: update)
                    } header: {
                        Text("Footer text")
                    }
                }
                .navigationTitle("Logo and fonts")
                .workspaceBack(parent: String(localized: "Overlays"), title: String(localized: "Logo and fonts"))
            } label: {
                WorkspacePillLabelView(title: String(localized: "Logo and fonts"), image: "textformat.size")
            }
            .buttonStyle(.plain)
        }
    }
}

private struct OverlayBackgroundCardView: View {
    let model: Model
    let widget: SettingsWidget
    @ObservedObject var branding: SettingsWidgetBhoomiBranding
    @State private var selectedImage: PhotosPickerItem?
    @State private var thumbnail: UIImage?

    private func loadThumbnail() {
        thumbnail = branding.backgroundImageId
            .flatMap { model.imageStorage.tryRead(id: $0) }
            .flatMap { UIImage(data: $0) }
    }

    private func update() {
        model.resetSelectedScene(changeScene: false, attachCamera: false)
        model.storeSettings()
    }

    var body: some View {
        WorkspaceCardView(title: String(localized: "Background")) {
            let thumbnail = thumbnail
            HStack(spacing: 10) {
                if let thumbnail {
                    Image(uiImage: thumbnail)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 96, height: 54)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                }
                PhotosPicker(selection: $selectedImage, matching: .images) {
                    WorkspacePillLabelView(title: thumbnail == nil ? String(localized: "Choose image") :
                        String(localized: "Change"),
                        image: "photo.on.rectangle")
                }
                .buttonStyle(.plain)
                if thumbnail != nil {
                    Button {
                        model.setOverlayBackgroundImage(widget: widget, data: nil)
                        selectedImage = nil
                        loadThumbnail()
                    } label: {
                        Image(systemName: "trash")
                            .foregroundStyle(.red)
                            .frame(width: 40, height: 38)
                            .background(RoundedRectangle(cornerRadius: 12).fill(workspaceSurfaceColor))
                    }
                    .buttonStyle(.plain)
                }
            }
            .onChange(of: selectedImage) { item in
                loadPickedImage(item) { data in
                    model.setOverlayBackgroundImage(widget: widget, data: data)
                    selectedImage = nil
                    loadThumbnail()
                }
            }
            if branding.backgroundImageId != nil {
                Toggle("Show camera in the middle", isOn: $branding.backgroundKeepsCamera)
                    .font(.subheadline)
                    .onChange(of: branding.backgroundKeepsCamera) { _ in
                        update()
                    }
                HStack {
                    Text("Opacity")
                        .font(.subheadline)
                    Slider(value: $branding.backgroundOpacity, in: 0.1 ... 1) { editing in
                        if !editing {
                            update()
                        }
                    }
                }
            }
        }
        .onAppear {
            loadThumbnail()
        }
    }
}

private struct OverlayLayerRowView: View {
    let model: Model
    @ObservedObject var widget: SettingsWidget
    @ObservedObject var text: SettingsWidgetText
    @ObservedObject var fill: SettingsWidgetImageFill
    @State private var thumbnail: UIImage?

    var body: some View {
        HStack(spacing: 10) {
            if let thumbnail {
                Image(uiImage: thumbnail)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 48, height: 30)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
            } else {
                Image(systemName: widget.type == .text ? "textformat" : "photo")
                    .frame(width: 48, height: 30)
            }
            Text(widget.type == .text ? text.formatString :
                fill.originalImageId == nil ? String(localized: "Image") : String(localized: "Image, fills overlay"))
                .font(.subheadline)
                .lineLimit(1)
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.caption.weight(.bold))
                .foregroundStyle(.secondary)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(RoundedRectangle(cornerRadius: 12).fill(workspaceSurfaceLowColor))
        .onAppear {
            if widget.type == .image {
                thumbnail = model.imageStorage.tryRead(id: widget.id).flatMap { UIImage(data: $0) }
            }
        }
    }
}

private struct OverlayLayersCardView: View {
    let model: Model
    @ObservedObject var scene: SettingsScene
    @State private var selectedImage: PhotosPickerItem?

    var body: some View {
        WorkspaceCardView(title: String(localized: "Layers")) {
            ForEach(model.overlayLayers(scene), id: \.0.id) { sceneWidget, widget in
                NavigationLink {
                    OverlayLayerEditView(model: model,
                                         database: model.database,
                                         scene: scene,
                                         sceneWidget: sceneWidget,
                                         widget: widget,
                                         fill: widget.imageFill)
                        .workspaceBack(parent: String(localized: "Overlays"),
                                       title: widget.type == .text ? String(localized: "Text layer") :
                                           String(localized: "Image layer"))
                } label: {
                    OverlayLayerRowView(model: model, widget: widget, text: widget.text, fill: widget.imageFill)
                }
                .buttonStyle(.plain)
            }
            HStack(spacing: 8) {
                PhotosPicker(selection: $selectedImage, matching: .images) {
                    WorkspacePillLabelView(title: String(localized: "Add image"), image: "photo.badge.plus")
                }
                .buttonStyle(.plain)
                Button {
                    model.addOverlayTextLayer(scene: scene)
                } label: {
                    WorkspacePillLabelView(title: String(localized: "Add text"), image: "character.textbox")
                }
                .buttonStyle(.plain)
            }
            HStack(spacing: 8) {
                Button {
                    model.addOverlayPanchangamLayer(scene: scene)
                } label: {
                    WorkspacePillLabelView(title: String(localized: "Add panchangam"), image: "moon.stars")
                }
                .buttonStyle(.plain)
                Button {
                    model.addOverlayObservanceLayer(scene: scene)
                } label: {
                    WorkspacePillLabelView(title: String(localized: "Add observance"), image: "sparkles")
                }
                .buttonStyle(.plain)
            }
            .onChange(of: selectedImage) { item in
                loadPickedImage(item) { data in
                    model.addOverlayImageLayer(scene: scene, data: data)
                    selectedImage = nil
                }
            }
        }
    }
}

struct OverlayInlineEditorView: View {
    let model: Model
    @ObservedObject var scene: SettingsScene
    let wide: Bool

    var body: some View {
        let frame = model.widgetsInScene(scene).first { $0.type == .bhoomiBranding }
        let layout = wide ? AnyLayout(HStackLayout(alignment: .top, spacing: 10)) :
            AnyLayout(VStackLayout(spacing: 10))
        layout {
            if let frame {
                OverlayTextCardView(model: model, branding: frame.bhoomiBranding)
            }
            VStack(spacing: 10) {
                if let frame, frame.bhoomiBranding.style == .frame {
                    OverlayBackgroundCardView(model: model, widget: frame, branding: frame.bhoomiBranding)
                }
                OverlayLayersCardView(model: model, scene: scene)
            }
        }
    }
}

struct OverlayPreviewCardView: View {
    let name: String
    let selected: Bool
    @ObservedObject var branding: SettingsWidgetBhoomiBranding
    let hasFrame: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ZStack {
                RoundedRectangle(cornerRadius: 10)
                    .fill(workspaceSurfaceColor)
                if hasFrame {
                    VStack(spacing: 0) {
                        Text(branding.header)
                            .font(.system(size: 9, weight: .semibold))
                            .lineLimit(1)
                            .foregroundStyle(branding.textColorColor)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 6)
                            .frame(height: 16)
                            .background(branding.backgroundColorColor)
                        Spacer(minLength: 0)
                        if !branding.footer.isEmpty {
                            Text(branding.footer)
                                .font(.system(size: 7))
                                .lineLimit(1)
                                .foregroundStyle(branding.textColorColor)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 6)
                                .frame(height: 11)
                                .background(branding.backgroundColorColor)
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(branding.accentColorColor, lineWidth: 1.5)
                } else {
                    Image(systemName: "video")
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 132, height: 74)
            .overlay(RoundedRectangle(cornerRadius: 13)
                .stroke(workspaceAccentColor, lineWidth: selected ? 2.5 : 0)
                .padding(-4))
            Text(name)
                .font(.caption.weight(selected ? .semibold : .regular))
                .lineLimit(1)
                .foregroundStyle(selected ? .white : .secondary)
                .frame(width: 132, alignment: .leading)
        }
        .padding(4)
    }
}
