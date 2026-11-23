import UIKit

extension Model {
    func resetBhoomiBrandingVideoEffects(widgets: [SettingsWidget]) {
        bhoomiBrandingEffects.removeAll()
        for widget in widgets where widget.type == .bhoomiBranding {
            let background = widget.bhoomiBranding.backgroundImageId
                .flatMap { imageStorage.tryRead(id: $0) }
                .flatMap { UIImage(data: $0) }
            let effect = BhoomiBrandingEffect(widget: widget.bhoomiBranding.clone(), backgroundImage: background)
            effect.effects = widget.getEffects(model: self)
            bhoomiBrandingEffects[widget.id] = effect
        }
    }

    func addSceneBhoomiBrandingEffects(
        _ sceneWidget: SettingsSceneWidget,
        _ widget: SettingsWidget,
        _ effects: inout [VideoEffect]
    ) {
        guard let effect = bhoomiBrandingEffects[widget.id], !effects.contains(effect) else {
            return
        }
        effect.setSceneWidget(sceneWidget: sceneWidget.clone())
        effects.append(effect)
    }
}
