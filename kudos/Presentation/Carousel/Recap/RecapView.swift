import SwiftUI

struct RecapView: View {
    @State var viewModel: RecapViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Picker(Copies.Recap.periodLabel, selection: $viewModel.month) {
                    Text(Copies.Recap.wholeYear(viewModel.year)).tag(Int?.none)
                    ForEach(1...12, id: \.self) { month in
                        Text(Calendar.current.monthSymbols[month - 1].capitalized).tag(Int?.some(month))
                    }
                }
                .pickerStyle(.menu)
                .accessibilityIdentifier(A11y.Recap.periodPicker)

                content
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
