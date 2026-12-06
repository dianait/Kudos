import SwiftUI

/// Continues the static launch screen (Info.plist `UILaunchScreen`: the
/// `LaunchBackground` color with the `LaunchIcon` image centered at its
/// natural size), so the hand-off is invisible. Then the jar squashes, pops
/// with a burst of sparkles and zooms away, revealing the app.
struct SplashView: View {
    let onFinished: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var iconScale: CGFloat = 1
    @State private var iconRotation: Double = 0
    @State private var sparklesOut = false
    @State private var sparklesGone = false
    @State private var leaving = false

    private static let sparkleCount = 10
    private static let sparkleRadius: CGFloat = 190
    private static let orange = Color(red: 0.96, green: 0.65, blue: 0.14)

    var body: some View {
        ZStack {
            Color("LaunchBackground")
                .opacity(leaving ? 0 : 1)

            ForEach(0..<Self.sparkleCount, id: \.self) { index in
                sparkle(index)
            }

            Image(CustomImage.launchIcon.rawValue)
                .scaleEffect(iconScale)
                .rotationEffect(.degrees(iconRotation))
                .opacity(leaving ? 0 : 1)
        }
        .ignoresSafeArea()
        .allowsHitTesting(!leaving)
        .accessibilityHidden(true)
        .task { await play() }
    }

    private func sparkle(_ index: Int) -> some View {
        let angle = Double(index) / Double(Self.sparkleCount) * 2 * .pi - .pi / 2
        let isBig = index.isMultiple(of: 2)
        let distance = Self.sparkleRadius * (sparklesGone ? 1.15 : (sparklesOut ? 0.75 : 0.2))
        return Image(systemName: "sparkle")
            .font(.system(size: isBig ? 30 : 18, weight: .bold))
            .foregroundStyle(isBig ? Self.orange : .white)
            .scaleEffect(sparklesOut && !sparklesGone ? 1 : 0.3)
            .offset(x: cos(angle) * distance, y: sin(angle) * distance)
            .opacity(sparklesOut && !sparklesGone ? 1 : 0)
    }

    private func play() async {
        if reduceMotion {
            try? await Task.sleep(for: .milliseconds(300))
            withAnimation(.easeOut(duration: 0.25)) { leaving = true }
            try? await Task.sleep(for: .milliseconds(250))
            onFinished()
            return
        }

        // Anticipation: the jar squashes a little.
        withAnimation(.easeIn(duration: 0.15)) { iconScale = 0.88 }
        try? await Task.sleep(for: .milliseconds(150))

        // Pop with a wiggle, sparkles burst out of the lid.
        withAnimation(.spring(response: 0.28, dampingFraction: 0.45)) {
            iconScale = 1.12
            iconRotation = -6
            sparklesOut = true
        }
        try? await Task.sleep(for: .milliseconds(180))
        withAnimation(.spring(response: 0.25, dampingFraction: 0.5)) { iconRotation = 4 }
        try? await Task.sleep(for: .milliseconds(140))
        withAnimation(.spring(response: 0.25, dampingFraction: 0.6)) {
            iconRotation = 0
            iconScale = 1
        }
        withAnimation(.easeOut(duration: 0.35)) { sparklesGone = true }
        try? await Task.sleep(for: .milliseconds(200))

        // Zoom through the jar into the app.
        withAnimation(.easeIn(duration: 0.3)) {
            iconScale = 5
            leaving = true
        }
        try? await Task.sleep(for: .milliseconds(300))
        onFinished()
    }
}

#Preview {
    SplashView(onFinished: {})
}
