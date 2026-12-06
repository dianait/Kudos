import SwiftUI

/// The app's own picker: pill-shaped options in a row that scrolls sideways,
/// instead of the system menu. Each chip is a button, and VoiceOver reads the
/// chosen one as selected.
struct ChipPicker<Value: Hashable>: View {
    struct Option: Identifiable {
        let value: Value
        let title: String
        var count: Int? = nil
        var id: Value { value }
    }

    let label: String
    let options: [Option]
    @Binding var selection: Value

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var namespace

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Space.small) {
                    ForEach(options) { option in
                        chip(option).id(option.value)
                    }
                }
                .padding(.horizontal)
                .padding(.vertical, 2)
            }
            .onAppear { proxy.scrollTo(selection, anchor: .center) }
            .onChange(of: selection) { _, value in
                withAnimation(reduceMotion ? nil : .snappy) {
                    proxy.scrollTo(value, anchor: .center)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }

    private func chip(_ option: Option) -> some View {
        let isSelected = option.value == selection
        return Button {
            withAnimation(reduceMotion ? nil : .snappy) { selection = option.value }
        } label: {
            HStack(spacing: 6) {
                Text(option.title)
                if let count = option.count {
                    Text("\(count)")
                        .font(.caption.weight(.semibold))
                        .monospacedDigit()
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1)
                        .background(
                            Capsule().fill(isSelected ? Color(.systemBackground).opacity(0.25) : Color.primary.opacity(0.08))
                        )
                }
            }
            .font(.subheadline.weight(isSelected ? .semibold : .regular))
            .foregroundStyle(isSelected ? Color(.systemBackground) : Color.primary)
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .background {
                if isSelected {
                    Capsule()
                        .fill(Color("OrangeText"))
                        .matchedGeometryEffect(id: "selection", in: namespace)
                } else {
                    Capsule().strokeBorder(Color.primary.opacity(0.15))
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(option.count.map { "\(option.title), \($0)" } ?? option.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
