import ImageIO
import UIKit

/// Decodes photo data off the main thread at the size it is displayed,
/// instead of `UIImage(data:)` at full resolution on the main thread.
enum ImageDownsampler {
    /// Sticky thumbnails (~250pt @3x).
    static let stickyPixelSize = 800
    /// Full-width detail and editor previews.
    static let detailPixelSize = 1600

    static func image(from data: Data, maxPixelSize: Int) async -> UIImage? {
        let cgImage = await Task.detached(priority: .userInitiated) {
            guard let source = CGImageSourceCreateWithData(
                data as CFData,
                [kCGImageSourceShouldCache: false] as CFDictionary
            ) else { return nil as CGImage? }
            return PhotoSanitizer.thumbnail(source, maxPixelSize: maxPixelSize)
        }.value
        return cgImage.map { UIImage(cgImage: $0) }
    }
}
