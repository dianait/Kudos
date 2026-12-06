import SwiftUI

/// A kudo's photo filling whatever frame it gets, loaded lazily and off-main.
/// Uses the sticky size, so photos already seen in the carousel come straight
/// from `ImageDownsampler`'s cache. Decorative: the page around it says what
/// it shows.
struct WrappedPhotoView: View {
    let id: String

    @Environment(\.modelContext) private var modelContext
    @State private var image: UIImage?

    var body: some View {
        Color.white.opacity(0.15)
            .overlay {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .transition(.opacity)
                }
            }
            .clipped()
            .animation(.easeOut(duration: 0.25), value: image != nil)
            .accessibilityHidden(true)
            .task(id: id) {
                image = await ImageDownsampler.image(
                    id: id, in: modelContext.container, maxPixelSize: ImageDownsampler.stickyPixelSize)
            }
    }
}
