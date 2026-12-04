import SwiftUI

struct KudosJarImageView: View {
    let count: Int
    @Environment(\.accessibilityReduceTransparency) var reduceTransparency

    var body: some View {
        HStack {
            Spacer()
            ZStack(alignment: .top) {
                Image(.kudosjar)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: Dimensions.kudosJarWidth, height: Dimensions.kudosJarHeight)

                Text("\(count)")
                    .font(.headline)
                    // The badge sits on the jar image: grow, but not past it.
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .foregroundStyle(.white)
                    .padding(Dimensions.kudosJarBadgePadding)
                    .background(Color("PrimaryButtonBackground").opacity(reduceTransparency ? 1 : 0.9))
                    .clipShape(Circle())
                    .overlay(Circle().stroke(Color.white, lineWidth: Dimensions.kudosJarBadgeStrokeWidth))
                    .offset(x: Dimensions.kudosJarBadgeOffsetX, y: CGFloat(Size.mediumLarge.rawValue))
                    .shadow(color: reduceTransparency ? .clear : .gray.opacity(0.2), radius: Dimensions.kudosJarShadowRadius, x: 0, y: 2)
            }
            .padding(.trailing, Space.small)
        }
        .offset(x: CGFloat(Size.large.rawValue), y: .zero)
    }
}

struct KudosJarView: View {
    let accomplishments: [AccomplishmentItem]
    let onTap: () -> Void

    private var count: Int { accomplishments.count }

    var body: some View {
        Button(action: onTap) {
            KudosJarImageView(count: count)
        }
        .buttonStyle(.plain)
        .accessibilityElement()
        .accessibilityLabel(A11y.Jar.label(count: count))
        .accessibilityHint(A11y.Jar.hint)
        // accessibilityElement() replaces the Button's element, which drops its
        // button trait: VoiceOver did not say "button" and UI tests could not
        // find the jar in app.buttons. Add it back.
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier(A11y.Jar.identifier)
        .minimumScaleFactor(0.8)
        .frame(minWidth: Space.extraLarge, minHeight: Space.extraLarge)
    }
}
