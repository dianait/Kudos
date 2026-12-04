import Foundation
import SwiftUI

struct AboutView: View {
    var body: some View {
        ZStack {
            Color("MainBackground")
                .ignoresSafeArea()
            ScrollView {
                LazyVStack(alignment: .center, spacing: Space.medium) {
                    Headline()
                    
                    SectionCard(
                        title: Copies.AboutMe.Privacy.title,
                        icon: Icon.lock.rawValue,
                        content: {
                            Text(Copies.AboutMe.Privacy.description)
                        }
                    )
                    LandingLinkCard()
                    SocialLinks()
                }
                .padding()
                .background(Color("MainBackground"))
            }
        }
        .localized()
    }
}

struct Headline: View {
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: Space.small) {
                Text(Copies.AboutMe.title)
                    .font(.system(
                        size: CGFloat(Size.extraLarge.rawValue),
                        design: .rounded
                    ))
                    .foregroundStyle(Color("OrangeText"))
                    .accessibilityIdentifier(A11y.MainView.titleIdentifier)
                    .accessibilityAddTraits(.isHeader)

                Text(Copies.AboutMe.description)
                    .font(.system(.subheadline, design: .rounded))
                    .fontWeight(.medium)
                    .foregroundStyle(.gray)
            }

            Spacer()

            Image(systemName: Icon.sparkles.rawValue)
                .font(.system(size: CGFloat(Size.extraLarge.rawValue)))
                .foregroundStyle(.orange)
                .accessibilityHidden(true)
        }
        .padding(.bottom, Space.small)
    }
}

struct LandingLinkCard: View {
    @Environment(LocalizationManager.self) private var languageManager

    private var landingURL: URL {
        Links.landing(for: languageManager.currentLanguage)
    }

    var body: some View {
        Button {
            UIApplication.shared.open(landingURL)
        } label: {
            SectionCard(title: Copies.AboutMe.Landing.title, icon: Icon.globe.rawValue) {
                VStack(alignment: .leading, spacing: Space.extraSmall) {
                    Text(Copies.AboutMe.Landing.description)
                    Text(landingURL.absoluteString)
                        .fontWeight(.semibold)
                        .foregroundStyle(Color("OrangeText"))
                }
            }
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
    }
}

struct SectionCard<Content: View>: View {
    let title: String
    let icon: String
    let content: Content

    init(title: String, icon: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.icon = icon
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.small) {
            HStack {
                Image(systemName: icon)
                    .font(.title2)
                    .foregroundStyle(.orange)
                    .accessibilityHidden(true)

                Text(title)
                    .font(.system(.title3, design: .rounded))
                    .fontWeight(.bold)
                    .foregroundStyle(.primary)
            }

            content
                .font(.body)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(
            RoundedRectangle(cornerRadius: Space.medium)
                .fill(Color(.systemBackground))
                .shadow(color: Color.black.opacity(0.1), radius: 5, x: 0, y: 2)
        )
    }
}

#if targetEnvironment(simulator)
    #Preview {
        AboutView()
    }
#endif
