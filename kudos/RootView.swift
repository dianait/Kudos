import SwiftUI

struct RootView: View {
    @Environment(AppSettings.self) private var appSettings
    @State private var onboardingViewModel: OnboardingViewModel?
    /// Cold launch only: this view lives as long as the scene, so coming back
    /// from the background doesn't show it again. UI tests skip it.
    @State private var showsSplash = !CommandLine.arguments.contains("-UITesting")

    var body: some View {
        ZStack {
            ContentView()

            if !appSettings.hasCompletedOnboarding, let vm = onboardingViewModel {
                OnboardingView(viewModel: vm)
                    .transition(.opacity)
            }

            if showsSplash {
                SplashView { showsSplash = false }
                    .zIndex(1)
            }
        }
        .animation(.easeInOut, value: appSettings.hasCompletedOnboarding)
        .task {
            if onboardingViewModel == nil {
                onboardingViewModel = OnboardingViewModel { [appSettings] in
                    appSettings.hasCompletedOnboarding = true
                }
            }
        }
    }
}

#Preview {
    RootView()
        .modelContainer(for: AccomplishmentEntity.self, inMemory: true)
        .environment(LocalizationManager.shared)
        .environment(AppSettings.shared)
}
