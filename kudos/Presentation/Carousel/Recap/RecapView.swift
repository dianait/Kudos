import SwiftUI

struct RecapView: View {
    @State private var viewModel: RecapViewModel
    @Environment(\.dismiss) private var dismiss
    /// VoiceOver moves to the result when the model is done.
    @AccessibilityFocusState private var resultFocused: Bool

    /// One-time seed: the sheet keeps the first model while it stays open.
    init(viewModel: RecapViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    /// In the app's language, not the system's.
    private var monthNames: [String] {
        var calendar = Calendar.current
        calendar.locale = LocalizationManager.shared.locale
        return calendar.monthSymbols
    }

    private var periodOptions: [ChipPicker<Int?>.Option] {
        [.init(value: nil, title: Copies.Recap.wholeYear(viewModel.year))]
            + (1...12).map { .init(value: $0, title: monthNames[$0 - 1].capitalized) }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                ChipPicker(
                    label: Copies.Recap.periodLabel,
                    options: periodOptions,
                    selection: $viewModel.month
                )
                .padding(.horizontal, -16)
                .accessibilityIdentifier(A11y.Recap.periodPicker)

                content
                    .accessibilityFocused($resultFocused)
                Spacer()
            }
            .padding()
            .navigationTitle(Copies.Recap.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(Copies.Recap.close) { dismiss() }
                }
            }
        }
        .task(id: viewModel.month) { await viewModel.generate() }
        .onChange(of: viewModel.state) { _, state in
            resultFocused = state != .loading
        }
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.state {
        case .idle, .loading:
            ProgressView(Copies.Recap.writing)
        case .done(let text):
            ScrollView {
                Text(text)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
                    .accessibilityIdentifier(A11y.Recap.text)
            }
        case .empty:
            Text(Copies.Recap.empty).foregroundStyle(.secondary)
        case .failed:
            Text(Copies.Recap.failed).foregroundStyle(.secondary)
        }
    }
}
