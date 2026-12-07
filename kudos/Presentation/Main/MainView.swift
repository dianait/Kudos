import StoreKit
import SwiftUI
import UIKit

struct MainView: View {
    @Bindable var viewModel: MainViewModel
    @Environment(LocalizationManager.self) var languageManager
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.requestReview) private var requestReview
    @AppStorage("reviewPromptVersion") private var reviewPromptVersion = ""
    @State private var selectedImage: UIImage?
    @State private var confettiCounter: Int = 0
    let onShowMyKudos: () -> Void
    private static let isUITesting = CommandLine.arguments.contains("-UITesting")

    init(viewModel: MainViewModel, onShowMyKudos: @escaping () -> Void) {
        self.viewModel = viewModel
        self.onShowMyKudos = onShowMyKudos
    }

    var body: some View {
        NavigationStack {
            // Accessibility text sizes: less air, so the jar stays on screen.
            VStack(spacing: dynamicTypeSize.isAccessibilitySize ? Space.extraLarge : Space.extraLarge + Space.medium) {
                KudosJarView(
                    accomplishments: viewModel.accomplishments,
                    onTap: onShowMyKudos
                )
                HeaderView(mode: $viewModel.mode, text: $viewModel.text)
                    .padding(.top, dynamicTypeSize.isAccessibilitySize ? 0 : Space.mediumLarge)

                StickiesViewOverview(viewModel: viewModel)
                Spacer()
            }
            .savedConfirmation(
                isPresented: $viewModel.showSavedMessage,
                onDismiss: { viewModel.hideSavedMessage() }
            )
            .importedConfirmation(
                isPresented: $viewModel.showImportedMessage,
                title: Copies.Backup.importedConfirmationTitle,
                description: Copies.Backup.importedConfirmationDescription(
                    imported: viewModel.lastImportResult?.imported ?? 0,
                    skipped: viewModel.lastImportResult?.skipped ?? 0
                ),
                onDismiss: { viewModel.hideImportedMessage() }
            )
            .confettiCannon(counter: $confettiCounter)
            .padding(.horizontal)
            .sheet(isPresented: $viewModel.showCamera) {
                if CameraHelpers.isCameraAvailable() {
                    CameraPickerView(selectedImage: $selectedImage)
                } else {
                    Text(Copies.Camera.notAvailable)
                        .padding()
                }
            }
            .onChange(of: selectedImage) { _, newImage in
                if let image = newImage {
                    Task { await viewModel.imageSelected(image) }
                    selectedImage = nil
                }
            }
            .onChange(of: viewModel.showSavedMessage) { _, saved in
                // Only for a kudo saved here, not for ones from iCloud, a backup or Siri.
                // Confetti uses a repeatForever animation, which keeps the app
                // from going idle and blocks XCUITest queries: skip it in UI tests.
                if saved && !reduceMotion && !Self.isUITesting {
                    confettiCounter += 1
                }
                if saved && !Self.isUITesting {
                    askForReviewIfDue()
                }
            }
            .alert(Copies.ErrorAlert.title, isPresented: Binding(
                get: { viewModel.errorMessage != nil },
                set: { if !$0 { viewModel.errorMessage = nil } }
            )) {
                Button(Copies.ErrorAlert.dismiss) { viewModel.errorMessage = nil }
            } message: {
                Text(viewModel.errorMessage ?? "")
            }
            .background(Color("MainBackground"))
        }
    }

    /// A happy moment: a kudo was just saved here. See ReviewPrompt for the rules.
    private func askForReviewIfDue() {
        let version = ReviewPrompt.currentVersion
        guard ReviewPrompt.shouldAsk(
            kudoCount: viewModel.accomplishments.count,
            lastAskedVersion: reviewPromptVersion,
            currentVersion: version
        ) else { return }
        reviewPromptVersion = version
        Task {
            // After the confetti and the saved message, not on top of them.
            try? await Task.sleep(for: .seconds(2))
            requestReview()
        }
    }
}
