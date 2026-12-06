import SwiftUI

/// The year in kudos, told as stories: swipe or tap the edges to move on.
/// No timer, so it waits for whoever is reading (and for VoiceOver).
struct WrappedView: View {
    let stats: WrappedStats

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var page: Page = .intro
    @State private var revealed = false

    enum Page: Hashable, CaseIterable {
        case intro, total, photos, month, areas, firstKudo, outro
    }

    private var pages: [Page] {
        Page.allCases.filter { page in
            switch page {
            case .photos: return !stats.photoIDs.isEmpty
            case .month: return stats.topMonth != nil
            case .areas: return !stats.areas.isEmpty
            case .firstKudo: return stats.firstText != nil
            default: return true
            }
        }
    }

    private var index: Int { pages.firstIndex(of: page) ?? 0 }

    private var monthName: String {
        guard let month = stats.topMonth else { return "" }
        var calendar = Calendar.current
        calendar.locale = LocalizationManager.shared.locale
        return calendar.monthSymbols[month - 1].capitalized
    }

    var body: some View {
        ZStack {
            background(for: page)
                .ignoresSafeArea()
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.5), value: page)

            GeometryReader { proxy in
                TabView(selection: $page) {
                    ForEach(pages, id: \.self) { page in
                        content(for: page)
                            .padding(.horizontal, Space.large)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .contentShape(Rectangle())
                            // Like stories: the left third goes back, the rest goes on.
                            // VoiceOver swipes page by page through the TabView instead.
                            // swiftlint:disable:next on_tap_gesture - VoiceOver pages with the TabView swipe
                            .onTapGesture { location in
                                move(by: location.x < proxy.size.width / 3 ? -1 : 1)
                            }
                            .tag(page)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
            }

            VStack {
                header
                Spacer()
            }
        }
        .foregroundStyle(.white)
        .statusBarHidden()
        .onChange(of: page, initial: true) { _, _ in
            revealed = false
            withAnimation(reduceMotion ? nil : .spring(duration: 0.8).delay(0.15)) { revealed = true }
        }
        .accessibilityIdentifier(A11y.Wrapped.view)
    }

    // MARK: - Chrome

    private var header: some View {
        VStack(spacing: Space.small) {
            HStack(spacing: Space.extraSmall) {
                ForEach(Array(pages.enumerated()), id: \.element) { i, _ in
                    Capsule()
                        .fill(.white.opacity(i <= index ? 0.95 : 0.3))
                        .frame(height: 4)
                }
            }
            .accessibilityHidden(true)

            HStack {
                Text("Kudos · \(String(stats.year))")
                    .font(.subheadline.weight(.semibold))
                    .opacity(0.9)
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .font(.body.weight(.bold))
                        .frame(width: 44, height: 44)
                        .background(.white.opacity(0.2), in: Circle())
                }
                .accessibilityLabel(Copies.Wrapped.close)
                .accessibilityIdentifier(A11y.Wrapped.close)
            }
        }
        .padding(.horizontal)
        .padding(.top, Space.small)
    }

    private func move(by step: Int) {
        let next = index + step
        guard pages.indices.contains(next) else {
            if step > 0 { dismiss() }
            return
        }
        withAnimation(reduceMotion ? nil : .easeInOut) { page = pages[next] }
    }

    private func background(for page: Page) -> some View {
        let colors: [Color] = switch page {
        case .intro: [Color(red: 0.70, green: 0.30, blue: 0.00), Color(red: 0.95, green: 0.55, blue: 0.20)]
        case .total: [Color(red: 0.20, green: 0.45, blue: 0.75), Color(red: 0.45, green: 0.70, blue: 0.90)]
        case .photos: [Color(red: 0.85, green: 0.35, blue: 0.30), Color(red: 0.95, green: 0.60, blue: 0.35)]
        case .month: [Color(red: 0.35, green: 0.55, blue: 0.35), Color(red: 0.55, green: 0.75, blue: 0.50)]
        case .areas: [Color(red: 0.55, green: 0.25, blue: 0.55), Color(red: 0.85, green: 0.45, blue: 0.60)]
        case .firstKudo: [Color(red: 0.75, green: 0.55, blue: 0.10), Color(red: 0.90, green: 0.75, blue: 0.30)]
        case .outro: [Color(red: 0.70, green: 0.30, blue: 0.00), Color(red: 0.55, green: 0.25, blue: 0.55)]
        }
        return LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
            .overlay {
                // A kudo's own photo behind its page, darkened so the white text stays readable.
                if let id = backgroundPhotoID(for: page) {
                    WrappedPhotoView(id: id)
                        .blur(radius: 4)
                        .overlay(
                            LinearGradient(
                                colors: [.black.opacity(0.35), .black.opacity(0.6)],
                                startPoint: .top, endPoint: .bottom))
                        .transition(.opacity)
                }
            }
            // Keeps white text readable on the light end of every gradient:
            // at the center ≥ 5:1, at the lightest corner ≥ 4:1 (big numbers need 3:1).
            .overlay(.black.opacity(0.35))
    }

    private func backgroundPhotoID(for page: Page) -> String? {
        switch page {
        case .month: stats.topMonthPhotoID
        case .firstKudo: stats.firstPhotoID
        default: nil
        }
    }

    // MARK: - Pages

    @ViewBuilder
    private func content(for page: Page) -> some View {
        switch page {
        case .intro:
            story(
                eyebrow: Copies.Wrapped.introEyebrow,
                big: String(stats.year),
                caption: Copies.Wrapped.introCaption
            )
        case .total:
            story(
                eyebrow: Copies.Wrapped.totalEyebrow,
                big: "\(revealed ? stats.total : 0)",
                spokenBig: "\(stats.total)",
                caption: Copies.Wrapped.totalCaption(days: stats.activeDays, photos: stats.withPhoto)
            )
        case .photos:
            photosPage
        case .month:
            story(
                eyebrow: Copies.Wrapped.monthEyebrow,
                big: monthName,
                caption: Copies.Wrapped.monthCaption(count: stats.topMonthCount)
            )
        case .areas:
            areasPage
        case .firstKudo:
            firstKudoPage
        case .outro:
            VStack(spacing: Space.mediumLarge) {
                story(eyebrow: nil, big: "✨", caption: Copies.Wrapped.outroCaption)
                Button { dismiss() } label: {
                    Text(Copies.Wrapped.outroButton)
                        .font(.headline)
                        .foregroundStyle(Color(red: 0.70, green: 0.30, blue: 0.00))
                        .padding(.horizontal, Space.large)
                        .frame(minHeight: 50)
                        .background(.white, in: Capsule())
                }
                .accessibilityIdentifier(A11y.Wrapped.done)
            }
        }
    }

    private func story(eyebrow: String?, big: String, spokenBig: String? = nil, caption: String) -> some View {
        VStack(spacing: Space.medium) {
            if let eyebrow {
                Text(eyebrow)
                    .font(.title3.weight(.semibold))
                    .opacity(0.9)
            }
            Text(big)
                .font(.system(size: 88, weight: .black, design: .rounded))
                .minimumScaleFactor(0.4)
                .lineLimit(1)
                .contentTransition(.numericText())
                .scaleEffect(revealed || reduceMotion ? 1 : 0.6)
                .opacity(revealed ? 1 : 0)
            Text(caption)
                .font(.title3)
                .opacity(revealed ? 0.95 : 0)
        }
        .multilineTextAlignment(.center)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([eyebrow, spokenBig ?? big, caption].compactMap { $0 }.joined(separator: ", "))
    }

    private var photosPage: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: Space.medium), count: 3)
        return VStack(spacing: Space.mediumLarge) {
            Text(Copies.Wrapped.photosEyebrow)
                .font(.title3.weight(.semibold))
                .opacity(0.9)
            LazyVGrid(columns: columns, spacing: Space.medium) {
                ForEach(Array(stats.photoIDs.enumerated()), id: \.element) { offset, id in
                    WrappedPhotoView(id: id)
                        .aspectRatio(1, contentMode: .fit)
                        .padding(4)
                        .background(.white)
                        .shadow(color: .black.opacity(0.25), radius: 6, y: 4)
                        // Polaroids tossed on a table, landing one after another.
                        .rotationEffect(.degrees(revealed || reduceMotion ? Self.tilts[offset % Self.tilts.count] : 0))
                        .scaleEffect(revealed || reduceMotion ? 1 : 0.4)
                        .opacity(revealed ? 1 : 0)
                        .animation(
                            reduceMotion ? nil : .spring(duration: 0.6).delay(Double(offset) * 0.07),
                            value: revealed)
                }
            }
            .frame(maxWidth: 360)
            Text(Copies.Wrapped.photosCaption(count: stats.withPhoto))
                .font(.title3)
                .opacity(revealed ? 0.95 : 0)
        }
        .multilineTextAlignment(.center)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Copies.Wrapped.photosEyebrow + ", " + Copies.Wrapped.photosCaption(count: stats.withPhoto))
    }

    private static let tilts: [Double] = [-4, 3, -2, 5, -3, 2, -5, 4, -1]

    private var areasPage: some View {
        let top = stats.areas.first?.count ?? 1
        return VStack(alignment: .leading, spacing: Space.medium) {
            Text(Copies.Wrapped.areasEyebrow)
                .font(.title3.weight(.semibold))
                .opacity(0.9)
            Text(Copies.Area.title(stats.areas[0].area))
                .font(.system(size: 56, weight: .black, design: .rounded))
                .minimumScaleFactor(0.5)
                .lineLimit(1)
            VStack(alignment: .leading, spacing: Space.small) {
                ForEach(Array(stats.areas.prefix(4).enumerated()), id: \.element.area) { offset, entry in
                    VStack(alignment: .leading, spacing: Space.extraSmall) {
                        HStack {
                            Text(Copies.Area.title(entry.area))
                            Spacer()
                            Text("\(entry.count)").monospacedDigit()
                        }
                        .font(.headline)
                        GeometryReader { proxy in
                            Capsule()
                                .fill(.white.opacity(offset == 0 ? 0.95 : 0.6))
                                .frame(width: proxy.size.width * (revealed ? CGFloat(entry.count) / CGFloat(top) : 0.02))
                        }
                        .frame(height: 12)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(Copies.Area.title(entry.area)), \(entry.count)")
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var firstKudoPage: some View {
        VStack(spacing: Space.mediumLarge) {
            Text(Copies.Wrapped.firstEyebrow)
                .font(.title3.weight(.semibold))
                .opacity(0.9)
            Text(stats.firstText ?? "")
                .font(.title2.weight(.semibold))
                .foregroundStyle(.black.opacity(0.85))
                .padding(Space.large)
                .frame(maxWidth: 300, minHeight: 220)
                .background(Color(red: 1, green: 0.93, blue: 0.55), in: Rectangle())
                .shadow(color: .black.opacity(0.25), radius: 12, y: 8)
                .rotationEffect(.degrees(revealed || reduceMotion ? -3 : -12))
                .opacity(revealed ? 1 : 0)
        }
        .multilineTextAlignment(.center)
        .accessibilityElement(children: .combine)
    }
}
