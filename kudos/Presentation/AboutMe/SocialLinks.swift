import SwiftUI

struct SocialLinks: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Side by side the names split mid-word ("git-Hub") at accessibility sizes.
    private var linksLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: Space.medium))
            : AnyLayout(HStackLayout(spacing: Space.mediumLarge))
    }

    var body: some View {
        VStack {
            Text(Copies.AboutMe.Footer.title)
                .font(.caption)
            Text(Copies.AboutMe.Footer.socialLinks)
                .font(.footnote)
                .foregroundStyle(Color("SecondaryText"))

            linksLayout {
                ForEach(socialLinks, id: \.name) { link in
                    Button(action: {
                        UIApplication.shared.open(link.url)
                    }) {
                        VStack {
                            Image(link.iconName)
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(width: Space.mediumLarge, height: Space.mediumLarge)

                            Text(link.name)
                                .font(.caption)
                                .foregroundStyle(Color("SecondaryText"))
                        }
                    }
                }
            }
            .padding()
            .background(Color.white.opacity(0.1))
            .clipShape(.rect(cornerRadius: Space.small))
        }
        .frame(maxWidth: .infinity, alignment: .center)
        .padding(.top)
        .background(Color("MainBackground"))
    }
}

#Preview {
    SocialLinks()
}
