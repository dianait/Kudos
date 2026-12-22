import SwiftUI

struct EmptyStateView: View {
    var onAddNew: (() -> Void)? = nil
    @Environment(\.dismiss) private var dismiss
    private let iconSize: CGFloat = .init(Size.extraExtraLarge.rawValue)
    /// Picked once: random values in `body` move the circles on every redraw.
    @State private var circleOffsets = (0 ..< Dimensions.emptyStateBackgroundCircleCount).map { _ in
        CGSize(
            width: CGFloat.random(in: Dimensions.emptyStateBackgroundCircleRangeX),
            height: CGFloat.random(in: Dimensions.emptyStateBackgroundCircleRangeY)
        )
    }

    var body: some View {
        GeometryReader { geometry in
            // Scrolls at large text sizes; centred when it fits.
            ScrollView {
                cardView(width: min(geometry.size.width * Dimensions.emptyStateCardWidthRatio, Dimensions.emptyStateCardMaxWidth))
                    .frame(maxWidth: .infinity, minHeight: geometry.size.height)
            }
            .background(Color("MainBackground"))
        }
    }

    private func cardView(width: CGFloat) -> some View {
        ZStack(alignment: .top) {
            RoundedRectangle(cornerRadius: CGFloat(Size.extraLarge.rawValue))
                .fill(Color("PrimaryButtonBackground"))
                .overlay(backgroundCircles())
                .shadow(color: Color.black.opacity(0.2), radius: 15, x: 0, y: 10)
                .frame(width: width)

            VStack(alignment: .center, spacing: CGFloat(Size.mediumSmall.rawValue)) {
                Spacer().frame(height: CGFloat(Size.extraExtraLarge.rawValue))

                cardHeaderContent()
                benefitsContent()
                addButton()
            }
            .padding(.vertical, CGFloat(Size.extraExtraLarge.rawValue))
            .padding(.horizontal, CGFloat(Size.large.rawValue))
            topCircleWithStar()
                .offset(y: Dimensions.emptyStateCircleOffset)
        }
    }

    private func backgroundCircles() -> some View {
        // swiftlint:disable:next foreach_indices - fixed set of decorative circles, never changes
        ForEach(circleOffsets.indices, id: \.self) { index in
            Circle()
                // Dark, not white: a light circle behind the white text dropped it under 4.5:1.
                .fill(Color.black.opacity(0.1))
                .frame(width: Dimensions.emptyStateBackgroundCircleSize, height: Dimensions.emptyStateBackgroundCircleSize)
                .offset(circleOffsets[index])
        }
    }

    private func cardHeaderContent() -> some View {
        VStack(spacing: CGFloat(Size.extraSmall.rawValue)) {
            Image(systemName: Icon.chart.rawValue)
                .font(.system(size: iconSize))
                .foregroundStyle(.white.opacity(0.8))
                .padding(.bottom, CGFloat(Size.extraSmall.rawValue))
                .accessibilityHidden(true)

            Text(Copies.Carousel.EmptyState.title)
                .font(.title2.bold())
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                // Larger sizes split "achievements" in two, as in ConfirmationView.
                .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                .accessibilityAddTraits(.isHeader)

            Text(Copies.Carousel.EmptyState.description)
                .font(.body)
                .multilineTextAlignment(.center)
                .foregroundStyle(.white)
                .padding(.horizontal, CGFloat(Size.extraSmall.rawValue))
                .padding(.bottom, CGFloat(Size.extraSmall.rawValue))
        }
    }

    private func benefitsContent() -> some View {
        VStack(alignment: .leading, spacing: CGFloat(Size.extraSmall.rawValue)) {
            benefitRow(icon: Icon.check.rawValue, text: Copies.Carousel.EmptyState.benefit1)
            benefitRow(icon: Icon.chartGrowth.rawValue, text: Copies.Carousel.EmptyState.benefit2)
            benefitRow(icon: Icon.trophy.rawValue, text: Copies.Carousel.EmptyState.benefit3)
        }
        .padding(.vertical, CGFloat(Size.extraSmall.rawValue))
    }

    private func benefitRow(icon: String, text: String) -> some View {
        HStack(spacing: CGFloat(Size.small.rawValue)) {
            Image(systemName: icon)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.white)
                .accessibilityHidden(true)

            Text(text)
                .font(.callout)
                .foregroundStyle(.white)
        }
    }

    private func addButton() -> some View {
        Button(action: { onAddNew?(); dismiss() }) {
            HStack {
                Image(systemName: Icon.plus.rawValue)
                    .font(.title3)

                Text(Copies.Carousel.EmptyState.addNewButton)
                    .fontWeight(.bold)
            }
            .padding(.horizontal, CGFloat(Size.extraExtraLarge.rawValue))
            .padding(.vertical, CGFloat(Size.mediumSmall.rawValue))
            .background(Capsule().fill(Color.white))
            .foregroundStyle(Color("PrimaryButtonBackground"))
            .shadow(color: Color.black.opacity(0.15), radius: 8, x: 0, y: 4)
        }
        .padding(.top, CGFloat(Size.mediumSmall.rawValue))
        .accessibilityIdentifier(A11y.EmptyStateView.addButtonIdentifier)
    }

    private func topCircleWithStar() -> some View {
        ZStack {
            Circle()
                .fill(
                    LinearGradient(
                        gradient: Gradient(colors: [Color.white, Color.white.opacity(0.9)]),
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: Dimensions.emptyStateCircleSize, height: Dimensions.emptyStateCircleSize)
                .shadow(color: Color.black.opacity(0.3), radius: 8, x: 0, y: 4)

            Image(systemName: Icon.star.rawValue)
                .font(.system(size: iconSize, weight: .bold))
                .foregroundStyle(.orange)
                .shadow(color: Color.orange.opacity(0.5), radius: 2, x: 0, y: 0)
                .accessibilityHidden(true)
        }
    }
}

#if targetEnvironment(simulator)
    #Preview {
        EmptyStateView()
            .preferredColorScheme(.dark)
    }
#endif
