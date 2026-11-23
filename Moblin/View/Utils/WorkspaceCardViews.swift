import SwiftUI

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
        .background(RoundedRectangle(cornerRadius: 18).fill(Color.white.opacity(0.07)))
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
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.1)))
    }
}

extension View {
    func workspacePanel() -> some View {
        background(Color.black)
            .environment(\.colorScheme, .dark)
    }
}
