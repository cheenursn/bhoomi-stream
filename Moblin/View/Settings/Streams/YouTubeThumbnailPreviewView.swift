import SwiftUI

struct YouTubeThumbnailPreviewView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var details: YouTubeBroadcastDetails
    @State private var image: UIImage?

    private func update() {
        let thumbnail = details.thumbnail
        let thumbnailDetails = details.thumbnailDetails
        model.makeYouTubeThumbnail(details: details,
                                   date: details.startNow ? Date() : details.startTime)
        {
            guard thumbnail === details.thumbnail, thumbnailDetails == details.thumbnailDetails else {
                return
            }
            image = $0
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(16 / 9, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            Text("Preview")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .onAppear {
            update()
        }
        .onChange(of: details.thumbnail) { _ in
            update()
        }
        .onChange(of: details.thumbnailDetails) { _ in
            update()
        }
        .onChange(of: details.startNow) { _ in
            update()
        }
        .onChange(of: details.startTime) { _ in
            update()
        }
    }
}
