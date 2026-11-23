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

struct WorkspaceBackBarView: View {
    let parent: String
    var title: String = ""
    let action: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button {
                action()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "chevron.left")
                        .font(.subheadline.weight(.bold))
                    Text(parent)
                        .font(.subheadline.weight(.medium))
                        .lineLimit(1)
                }
                .foregroundStyle(workspaceOnAccentColor)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(Capsule().fill(workspaceAccentColor))
            }
            .buttonStyle(.plain)
            Text(title)
                .font(.headline)
                .lineLimit(1)
                .foregroundStyle(.white)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
    }
}

private struct WorkspaceBackModifier: ViewModifier {
    let parent: String
    let title: String
    @Environment(\.dismiss) var dismiss

    func body(content: Content) -> some View {
        content
            .toolbar(.hidden, for: .navigationBar)
            .safeAreaInset(edge: .top, spacing: 0) {
                WorkspaceBackBarView(parent: parent, title: title) {
                    dismiss()
                }
                .background(workspaceBackgroundColor)
            }
    }
}

extension View {
    func workspaceBack(parent: String, title: String) -> some View {
        modifier(WorkspaceBackModifier(parent: parent, title: title))
    }
}
