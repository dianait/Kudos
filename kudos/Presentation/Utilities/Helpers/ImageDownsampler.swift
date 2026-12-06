import ImageIO
import SwiftData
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
            let interval = KudosStore.signposter.beginInterval("Decode photo")
            defer { KudosStore.signposter.endInterval("Decode photo", interval) }
            guard let source = CGImageSourceCreateWithData(
                data as CFData,
                [kCGImageSourceShouldCache: false] as CFDictionary
            ) else { return nil as CGImage? }
            return PhotoSanitizer.thumbnail(source, maxPixelSize: maxPixelSize)
        }.value
        return cgImage.map { UIImage(cgImage: $0) }
    }

    /// Photos never change, and the carousel shows the same cards again and again.
    /// NSCache is thread-safe.
    // swiftlint:disable:next unsafe_concurrency_escape - NSCache is thread-safe and the reference never changes
    nonisolated(unsafe) private static let cache = NSCache<NSString, UIImage>()

    /// Reads a stored kudo's photo off the main thread, then decodes it.
    static func image(id: String, in container: ModelContainer, maxPixelSize: Int) async -> UIImage? {
        let key = "\(id)@\(maxPixelSize)" as NSString
        if let cached = cache.object(forKey: key) { return cached }
        let data = await Task.detached(priority: .userInitiated) {
            var descriptor = FetchDescriptor<AccomplishmentEntity>(predicate: #Predicate { $0.id == id })
            descriptor.fetchLimit = 1
            return try? ModelContext(container).fetch(descriptor).first?.photoData
        }.value
        guard let data, let image = await image(from: data, maxPixelSize: maxPixelSize) else { return nil }
        cache.setObject(image, forKey: key)
        return image
    }
}
