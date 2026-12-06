import SwiftUI

struct CarouselView: View {
    let accomplishments: [AccomplishmentItem]
    let onDelete: (AccomplishmentItem) -> Void
    var onEdit: ((AccomplishmentItem, String) -> Bool)? = nil
    var onAddNew: (() -> Void)? = nil
    /// Manual area change; nil hides the menu (no Apple Intelligence).
    var onSetArea: ((AccomplishmentItem, KudoArea?) -> Void)? = nil
    /// Shown only when Apple Intelligence is ready and some kudo has an area.
    var showsAreaFilter: Bool = false
    /// Set from outside (Siri, Shortcuts) to show one kudo; cleared once shown.
    var openKudoId: Binding<String?> = .constant(nil)

    @State private var selectedYear: Int? = nil
    @State private var selectedArea: KudoArea? = nil
    @State private var recapYear: Int?
    @State private var wrappedYear: Int?
    /// Static: a stored property would be rebuilt on every parent re-render.
    private static let recapGenerator = RecapGenerator(
        writer: OnDeviceRecapWriter(),
        languageCode: { LocalizationManager.shared.currentLanguage }
    )
    @State private var currentIndex: Int = 0
    @State private var translation: CGFloat = 0
    @State private var selectedItem: AccomplishmentItem? = nil
    @State private var itemToDelete: AccomplishmentItem? = nil
    @State private var dragSessionId: UUID?
    @State private var lastDragEndTime: Date = .distantPast
    @State private var dragResetTask: Task<Void, Never>?

    private var isDragging: Bool {
        dragSessionId != nil
    }

    private var canTap: Bool {
        Date().timeIntervalSince(lastDragEndTime) > Timing.carouselTapDelay
    }

    private var isShowingDeleteAlert: Binding<Bool> {
        Binding(
            get: { itemToDelete != nil },
            set: { if !$0 { itemToDelete = nil } }
        )
    }

    private var availableYears: [Int] {
        let years = Set(accomplishments.map { Calendar.current.component(.year, from: $0.date) })
        return years.sorted()
    }

    private func count(for year: Int) -> Int {
        accomplishments.filter { Calendar.current.component(.year, from: $0.date) == year }.count
    }

    private var availableAreas: [KudoArea] {
        let used = Set(accomplishments.compactMap(\.area))
        return KudoArea.allCases.filter(used.contains)
    }

    private var areaOptions: [ChipPicker<KudoArea?>.Option] {
        [.init(value: nil, title: Copies.CarouselFilter.all)]
            + availableAreas.map { .init(value: $0, title: Copies.Area.title($0), count: count(for: $0)) }
    }

    private func count(for area: KudoArea) -> Int {
        accomplishments.filter { $0.area == area }.count
    }

    private func matches(_ item: AccomplishmentItem, year: Int?, area: KudoArea?) -> Bool {
        if let year, Calendar.current.component(.year, from: item.date) != year { return false }
        if let area, item.area != area { return false }
        return true
    }

    private var filteredAccomplishments: [AccomplishmentItem] {
        accomplishments.filter { matches($0, year: selectedYear, area: selectedArea) }
    }

    private func visibleItems(of filtered: [AccomplishmentItem]) -> [(index: Int, item: AccomplishmentItem)] {
        let start = max(0, currentIndex - Limits.carouselWindowSize / 2)
        let end = min(filtered.count, start + Limits.carouselWindowSize)
        return (start..<max(start, end)).map { ($0, filtered[$0]) }
    }

    private var showsAreaPicker: Bool {
        showsAreaFilter && !accomplishments.isEmpty && !availableAreas.isEmpty
    }

    var body: some View {
        carousel
            .onAppear(perform: showRequestedKudo)
            .onChange(of: openKudoId.wrappedValue) { showRequestedKudo() }
            .onChange(of: accomplishments) { showRequestedKudo() }
    }

    private func showRequestedKudo() {
        guard let id = openKudoId.wrappedValue,
            let item = accomplishments.first(where: { $0.id == id })
        else { return }
        openKudoId.wrappedValue = nil
        selectedItem = item
    }

    private var carousel: some View {
        // Once per body: dragging re-runs it on every frame.
        let filtered = filteredAccomplishments
        return VStack(spacing: 0) {
            if !accomplishments.isEmpty {
                Picker(A11y.CarouselView.yearFilterLabel, selection: $selectedYear) {
                    Text(Copies.CarouselFilter.all).tag(Int?.none)
                    ForEach(availableYears, id: \.self) { year in
                        Text("\(year) (\(count(for: year)))").tag(Int?.some(year))
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.top, Space.small)
                .padding(.bottom, showsAreaPicker ? Space.small : Space.medium)
            }

            if showsAreaPicker {
                ChipPicker(
                    label: A11y.CarouselView.areaFilterLabel,
                    options: areaOptions,
                    selection: $selectedArea
                )
                .accessibilityIdentifier("carousel_area_filter")
                .padding(.bottom, Space.medium)
            }

            if filtered.isEmpty {
                EmptyStateView(onAddNew: onAddNew)
            } else {
                ZStack {
                    Color("MainBackground")
                        .ignoresSafeArea()

                    ForEach(visibleItems(of: filtered), id: \.item.id) { index, item in
                        cardView(for: item, at: index, of: filtered.count)
                    }
                }
                .highPriorityGesture(dragGesture)
                .accessibilityElement(children: .contain)
            }
        }
        .background(Color("MainBackground").ignoresSafeArea())
        .toolbar {
            if let year = selectedYear ?? availableYears.last {
                ToolbarItem(placement: .topBarLeading) {
                    Button { wrappedYear = year } label: {
                        Label(Copies.Wrapped.button, systemImage: "gift")
                    }
                    .accessibilityIdentifier(A11y.Wrapped.button)
                }
            }
            if Self.recapGenerator.isAvailable, let year = selectedYear ?? availableYears.last {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { recapYear = year } label: {
                        Label(Copies.Recap.button, systemImage: Icon.sparkles.rawValue)
                    }
                    .accessibilityIdentifier(A11y.Recap.button)
                }
            }
        }
        .sheet(isPresented: Binding(get: { recapYear != nil }, set: { if !$0 { recapYear = nil } })) {
            if let year = recapYear {
                RecapView(viewModel: RecapViewModel(generator: Self.recapGenerator, items: accomplishments, year: year))
            }
        }
        .fullScreenCover(isPresented: Binding(get: { wrappedYear != nil }, set: { if !$0 { wrappedYear = nil } })) {
            if let year = wrappedYear {
                WrappedView(stats: WrappedStats(items: accomplishments, year: year))
            }
        }
        .navigationDestination(item: $selectedItem) { item in
            AccomplishmentDetailView(accomplishment: item, onDelete: onDelete, onEdit: onEdit, onSetArea: onSetArea)
        }
        .onChange(of: selectedYear) { _, _ in
            currentIndex = 0
        }
        .onChange(of: selectedArea) { _, _ in
            currentIndex = 0
        }
        .onChange(of: accomplishments) { _, newItems in
            if let selectedItem, !newItems.contains(where: { $0.id == selectedItem.id }) {
                self.selectedItem = nil
            }
            let newFiltered = newItems.filter { matches($0, year: selectedYear, area: selectedArea) }
            // Deleting the last kudo of the filtered year would leave the
            // picker on a year that no longer exists and show the empty state
            // while other years still have kudos: fall back to "All".
            if (selectedYear != nil || selectedArea != nil), newFiltered.isEmpty, !newItems.isEmpty {
                selectedYear = nil
                selectedArea = nil
                return
            }
            currentIndex = min(currentIndex, max(0, newFiltered.count - 1))
        }
        .onDisappear {
            dragResetTask?.cancel()
            dragResetTask = nil
        }
        .alert(
            Copies.AccomplishmentDetail.deleteConfirmationTitle,
            isPresented: isShowingDeleteAlert,
            presenting: itemToDelete
        ) { item in
            Button(Copies.AccomplishmentDetail.deleteConfirm, role: .destructive) {
                onDelete(item)
            }
            Button(Copies.AccomplishmentDetail.deleteCancel, role: .cancel) {
                itemToDelete = nil
            }
        } message: { _ in
            Text(Copies.AccomplishmentDetail.deleteConfirmationMessage)
        }
    }

    @ViewBuilder
    private func cardView(for item: AccomplishmentItem, at index: Int, of totalCount: Int) -> some View {
        StickyView(item: item, delete: index == currentIndex ? { itemToDelete = item } : nil)
        .modifier(CarouselCardModifier(
            index: index,
            date: item.date,
            currentIndex: currentIndex,
            totalCount: totalCount,
            translation: translation,
            isDragging: isDragging,
            canTap: canTap,
            onTap: {
                selectedItem = item
            },
            onAdjust: adjust
        ))
    }

    private struct CarouselCardModifier: ViewModifier {
        let index: Int
        let date: Date
        let currentIndex: Int
        let totalCount: Int
        let translation: CGFloat
        let isDragging: Bool
        let canTap: Bool
        let onTap: () -> Void
        let onAdjust: (AccessibilityAdjustmentDirection) -> Void
        @Environment(\.accessibilityReduceMotion) private var reduceMotion

        func body(content: Content) -> some View {
            content
                .rotation3DEffect(
                    .degrees(Double(cardRotation)),
                    axis: (x: 0, y: 1, z: 0),
                    anchor: .center,
                    perspective: AnimationConstants.carouselPerspective
                )
                .offset(x: cardOffset)
                .opacity(cardOpacity)
                .accessibilityElement(children: .combine)
                // Label comes from the combined sticky (it includes the kudo text);
                // date and position go in the value: "<text>, Saved on 4 Dec 2026, 2 of 5".
                .accessibilityValue(
                    A11y.StickyView.dateLabel(date: date) + ", "
                        + A11y.CarouselView.itemLabel(index: index, total: totalCount))
                .accessibilityIdentifier(A11y.CarouselView.itemIdentifier(index: index + 1))
                .accessibilityAddTraits(index == currentIndex ? .isButton : [])
                // VoiceOver: only the front card is focusable; swipe up/down
                // on it moves to the next/previous kudo.
                .accessibilityHidden(index != currentIndex)
                .accessibilityAdjustableAction(onAdjust)
                .onTapGesture {
                    if index == currentIndex && !isDragging && canTap {
                        onTap()
                    }
                }
        }

        private var cardRotation: CGFloat {
            guard !reduceMotion else { return 0 }
            let offset = CGFloat(index - currentIndex)
            return offset * AnimationConstants.carouselRotationDegrees
        }

        private var cardOffset: CGFloat {
            let offset = CGFloat(index - currentIndex)
            return offset * AnimationConstants.carouselOffsetMultiplier + translation
        }

        private var cardOpacity: Double {
            abs(index - currentIndex) > Limits.carouselVisibilityThreshold ? 0 : 1
        }
    }

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: Limits.carouselDragMinimumDistance)
            .onChanged { gesture in
                if dragSessionId == nil {
                    dragSessionId = UUID()
                }

                if abs(gesture.translation.width) > Limits.carouselTranslationActivationThreshold {
                    translation = gesture.translation.width
                }
            }
            .onEnded { gesture in
                handleDragEnd(gesture: gesture)
                lastDragEndTime = Date()

                dragResetTask?.cancel()
                let sessionId = dragSessionId

                dragResetTask = Task {
                    try? await Task.sleep(for: .seconds(Timing.carouselTapDelay))
                    guard !Task.isCancelled, dragSessionId == sessionId else { return }
                    dragSessionId = nil
                    dragResetTask = nil
                }
            }
    }

    private func adjust(_ direction: AccessibilityAdjustmentDirection) {
        switch direction {
        case .increment where currentIndex < filteredAccomplishments.count - 1:
            currentIndex += 1
        case .decrement where currentIndex > 0:
            currentIndex -= 1
        default:
            break
        }
    }

    private func handleDragEnd(gesture: DragGesture.Value) {
        let threshold = Limits.carouselSwipeThreshold

        withAnimation(.spring(response: AnimationConstants.springResponse, dampingFraction: AnimationConstants.springDampingFraction)) {
            if gesture.translation.width < -threshold, currentIndex < filteredAccomplishments.count - 1 {
                currentIndex += 1
            } else if gesture.translation.width > threshold, currentIndex > 0 {
                currentIndex -= 1
            }
            translation = 0
        }
    }
}
