import SwiftUI

let workspaceBackgroundColor = Color(red: 0.078, green: 0.067, blue: 0.043)
let workspaceSurfaceLowColor = Color(red: 0.125, green: 0.106, blue: 0.067)
let workspaceSurfaceColor = Color(red: 0.165, green: 0.141, blue: 0.09)
let workspaceAccentColor = Color(red: 0.914, green: 0.725, blue: 0.286)
let workspaceOnAccentColor = Color(red: 0.11, green: 0.086, blue: 0.024)

struct WorkspaceCardView<Content: View>: View {
    let title: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
            content()
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18).fill(workspaceSurfaceLowColor))
    }
}

struct WorkspacePillLabelView: View {
    let title: String
    let image: String
    var fullWidth = true

    var body: some View {
        Label(title, systemImage: image)
            .font(.subheadline.weight(.medium))
            .lineLimit(1)
            .foregroundStyle(.white)
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .background(RoundedRectangle(cornerRadius: 12).fill(workspaceSurfaceColor))
    }
}

extension View {
    func workspacePanel() -> some View {
        background(workspaceBackgroundColor)
            .environment(\.colorScheme, .dark)
    }
}
