#if DEBUG
import SwiftData
import UIKit

/// A heavy, repeatable data set for profiling (#102): launch the app with
/// `-PerformanceSeed` and it opens an in-memory store filled with 500 kudos
/// over three years, 100 of them with a camera-sized photo. The real store is
/// never touched. Debug builds only.
enum PerformanceSeed {
    static let launchArgument = "-PerformanceSeed"
    static var isRequested: Bool { CommandLine.arguments.contains(launchArgument) }

    static let kudoCount = 500
    static let photoEvery = 5

    @MainActor
    static func fill(_ container: ModelContainer) throws {
        let photos = makePhotos()
        var random = SeededGenerator(seed: 42)
        let now = Date.now
        let threeYears: TimeInterval = 3 * 365 * 24 * 3600
        let texts = [
            "Ran 5 km without stopping",
            "Finished the report a day early and the team loved it",
            "Called grandma",
            "Fixed the bug that had been haunting us for two weeks, and wrote a test so it never comes back",
            "Cooked something new",
            "Said no to a meeting I didn't need",
        ]

        let items = (0..<kudoCount).map { index in
            AccomplishmentItem(
                id: "seed-\(index)",
                date: now.addingTimeInterval(-Double.random(in: 0..<threeYears, using: &random)),
                text: texts[index % texts.count],
                colorHex: AccomplishmentColor.allCases[index % AccomplishmentColor.allCases.count].rawValue,
                photoData: index.isMultiple(of: photoEvery) ? photos[index % photos.count] : nil,
                area: KudoArea.allCases.randomElement(using: &random)
            )
        }
        try SwiftDataAccomplishmentRepository(modelContext: container.mainContext).insert(items: items)
    }

    /// A few 2048 × 1536 JPEGs, the size the camera saves after `compressImage`.
    private static func makePhotos() -> [Data] {
        let size = CGSize(width: 2048, height: 1536)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        let palettes: [(UIColor, UIColor)] = [
            (.systemOrange, .systemPink), (.systemTeal, .systemBlue),
            (.systemGreen, .systemYellow), (.systemPurple, .systemRed),
        ]
        return palettes.map { top, bottom in
            renderer.jpegData(withCompressionQuality: 0.8) { context in
                let colors = [top.cgColor, bottom.cgColor] as CFArray
                guard let gradient = CGGradient(colorsSpace: nil, colors: colors, locations: nil) else { return }
                context.cgContext.drawLinearGradient(
                    gradient, start: .zero, end: CGPoint(x: size.width, y: size.height), options: [])
                // Some detail, so the JPEG isn't trivially small.
                for row in stride(from: 0, to: Int(size.height), by: 64) {
                    UIColor.white.withAlphaComponent(0.15).setFill()
                    context.fill(CGRect(x: 0, y: CGFloat(row), width: size.width, height: 8))
                }
            }
        }
    }
}

/// Same sequence on every launch, so runs can be compared.
private struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
#endif
