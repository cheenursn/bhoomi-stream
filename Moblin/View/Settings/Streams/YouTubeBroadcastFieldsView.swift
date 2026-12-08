import PhotosUI
import SwiftUI

struct YouTubeBroadcastFieldsView: View {
    @ObservedObject var details: YouTubeBroadcastDetails
    let signedIn: Bool
    var stream: SettingsStream?
    @State private var selectedImage: PhotosPickerItem?

    var body: some View {
        Section {
            Toggle("Set title, visibility and more", isOn: $details.enabled)
        } header: {
            Text("YouTube broadcast")
        } footer: {
            if !signedIn {
                Text("Needs the YouTube account sign-in at the top of YouTube streams. Off: YouTube uses the title and settings from YouTube Studio.")
            } else if details.enabled {
                Text("Applied to YouTube each time you go live with this stream.")
            } else {
                Text("Off: YouTube uses the title and settings from YouTube Studio.")
            }
        }
        if details.enabled {
            Section {
                TextField("Title", text: $details.title)
                YouTubeTitleTemplateView(details: details)
            } header: {
                Text("Title")
            } footer: {
                Text("Parts in curly brackets are filled in when the broadcast is created. Days without an observance leave it out.")
            }
            Section {
                TextField("Description", text: $details.description, axis: .vertical)
                    .lineLimit(3 ... 8)
                YouTubeDescriptionTemplateView(details: details)
                Picker("Visibility", selection: $details.visibility) {
                    ForEach(YouTubeApiLiveBroadcaseVisibility.allCases, id: \.self) {
                        Text($0.toString())
                    }
                }
            } header: {
                Text("Details")
            }
            Section {
                PhotosPicker(selection: $selectedImage, matching: .images) {
                    if let thumbnail = details.thumbnail {
                        HStack {
                            Image(uiImage: thumbnail)
                                .resizable()
                                .aspectRatio(16 / 9, contentMode: .fill)
                                .frame(width: 128, height: 72)
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                            Text("Change image")
                        }
                    } else {
                        Label("Choose image", systemImage: "photo")
                    }
                }
                if details.thumbnail != nil {
                    Button("Remove image", role: .destructive) {
                        details.setThumbnail(nil)
                        selectedImage = nil
                    }
                }
                Picker("Add the day's details", selection: $details.thumbnailDetails) {
                    ForEach(YouTubeThumbnailDetails.allCases, id: \.self) {
                        Text($0.toString())
                    }
                }
                if details.thumbnailDetails != .off {
                    YouTubeThumbnailPreviewView(details: details)
                }
            } header: {
                Text("Thumbnail")
            } footer: {
                if details.thumbnailDetails == .off {
                    Text("Cropped to 1280×720. Custom thumbnails need a verified YouTube account.")
                } else {
                    Text("The observance, Tamil date and Bhoomi logo are drawn on your image for each broadcast. Without an image, a plain background is used. Custom thumbnails need a verified YouTube account.")
                }
            }
            .onChange(of: selectedImage) { item in
                item?.loadTransferable(type: Data.self) { result in
                    guard case let .success(data?) = result, let image = UIImage(data: data) else {
                        return
                    }
                    DispatchQueue.main.async {
                        details.setThumbnail(image)
                    }
                }
            }
            Section {
                Picker("Category", selection: $details.category) {
                    ForEach(YouTubeBroadcastCategory.allCases, id: \.self) {
                        Text($0.toString())
                    }
                }
                TextField("Tags, separated by commas", text: $details.tags)
                    .textInputAutocapitalization(.never)
                Toggle("Made for kids", isOn: $details.madeForKids)
            } header: {
                Text("Audience and category")
            }
            Section {
                Picker("Latency", selection: $details.latency) {
                    ForEach(YouTubeBroadcastLatency.allCases, id: \.self) {
                        Text($0.toString())
                    }
                }
                Toggle("DVR (viewers can rewind)", isOn: $details.dvr)
                Toggle("Test before going live", isOn: $details.testFirst)
                if !details.testFirst {
                    Toggle("Auto-start when video arrives", isOn: $details.autoStart)
                }
            } header: {
                Text("Broadcast options")
            } footer: {
                if details.testFirst {
                    Text("Go live sends a private preview you can check in YouTube Studio. Tap Start broadcast when you're ready; viewers see it only from then.")
                }
            }
            if let stream {
                YouTubeScheduledBroadcastsView(stream: stream, details: details, signedIn: signedIn)
            } else {
                Section {
                    Picker("Start", selection: $details.startNow) {
                        Text("When I go live").tag(true)
                        Text("At a set time").tag(false)
                    }
                    if !details.startNow {
                        DatePicker("Start time", selection: $details.startTime, in: Date()...)
                    }
                } header: {
                    Text("Schedule")
                } footer: {
                    if details.startNow {
                        Text("A broadcast is created on YouTube when you tap Go live.")
                    } else {
                        Text("Scheduled broadcasts appear on your channel as upcoming, so viewers can set a reminder.")
                    }
                }
            }
        }
    }
}
