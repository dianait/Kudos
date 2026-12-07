import SwiftUI

struct HeaderView: View {
    @Binding var mode: Mode
    @Binding var text: String
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(LocalizationManager.self) var languageManager

    var shouldShowEditHeader: Bool {
        mode == .edit && !text.isEmpty
    }

    var title: String {
        shouldShowEditHeader ? Copies.editTitle : Copies.viewTitle
    }

    var description: String {
        shouldShowEditHeader ? Copies.editDescription : Copies.viewDescription
    }

    var body: some View {
        VStack {
            Text(title)
                .font(.title2)
                .fontWeight(.bold)
                .foregroundStyle(Color("OrangeText"))
                .multilineTextAlignment(.center)
            Text(description)
                .font(.subheadline)
                .foregroundStyle(.primary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .padding()
        .background(
            RoundedRectangle(cornerRadius: Space.small)
                .fill(AccomplishmentColor.yellow.color.opacity(0.2))
                .overlay(
                    RoundedRectangle(cornerRadius: Space.small)
                        .stroke(Color.orange.opacity(0.5), lineWidth: 2)
                )
        )
        .fixedSize(horizontal: false, vertical: true)
        .lineLimit(dynamicTypeSize.isAccessibilitySize ? 3 : nil)
        .minimumScaleFactor(0.7)
        // Above this the header pushes the jar off the top of the screen.
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .localized()
    }
}

#if targetEnvironment(simulator)
    #Preview("✏️ Edit Mode") {
        HeaderView(mode: .constant(.edit), text: .constant(""))
            .environment(LocalizationManager.shared)
    }

    #Preview("👀 View Mode") {
        HeaderView(mode: .constant(.view), text: .constant(""))
            .environment(LocalizationManager.shared)
    }
#endif
