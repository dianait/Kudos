import ImagePlayground
import PhotosUI
import SwiftUI

struct StickiesViewOverview: View {
    @Bindable var viewModel: MainViewModel
    @Environment(LocalizationManager.self) var languageManager
    @FocusState private var responseIsFocussed: Bool
    @State private var dragOffset: CGSize = .zero
    @State private var showSaveIndicator: Bool = false
    @State private var isSaving: Bool = false
    /// Set when typed/pasted text went over the limit and was cut, so the
    /// user is told instead of silently losing the end of a paste.
    @State private var wasTruncated: Bool = false
    @State private var libraryItem: PhotosPickerItem?
    @State private var showsLibrary = false
    @State private var showsIllustration = false
    @State private var showsSparkLevels = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.supportsImagePlayground) private var supportsImagePlayground
    /// Created on first appearance; reset after every save or cancel.
    @State private var dictation: DictationViewModel?
    private let maxCharacters: Int = Limits.maxCharacters
    private var characterCount: Int { viewModel.text.count }

    private var textBinding: Binding<String> {
        Binding(
            get: { viewModel.text },
            set: { newValue in
                var candidate = newValue
                if candidate.last == "\n" {
                    responseIsFocussed = false
                    candidate.removeLast()
                }
                let truncated = candidate.count > maxCharacters
                viewModel.text = String(candidate.prefix(maxCharacters))
                if truncated && !wasTruncated {
                    UINotificationFeedbackGenerator().notificationOccurred(.warning)
                    UIAccessibility.post(
                        notification: .announcement,
                        argument: Copies.StickiesViewOverView.textTruncated(max: maxCharacters)
                    )
                }
                wasTruncated = truncated || (wasTruncated && viewModel.text.count == maxCharacters)
                dictation?.textEdited(viewModel.text)
            }
        )
    }
    private var lastItem: AccomplishmentItem? {
        viewModel.accomplishments.first
    }
    
    /// Decoded once per selected photo (not on every body pass while dragging).
    @State private var previewImage: UIImage?

    private var hasContent: Bool {
        !viewModel.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || viewModel.selectedPhotoData != nil
    }

    var body: some View {
        ZStack {
            if viewModel.mode == .edit {
                ZStack {
                    StickiesView(lastItem: lastItem, mode: $viewModel.mode)
                    stickyEditor
                }
                .offset(dragOffset)
                .simultaneousGesture(
                    DragGesture(minimumDistance: CGFloat(Size.extraSmall.rawValue))
                        .onChanged { gesture in
                            if hasContent {
                                let dragAmount = gesture.translation.height
                                let dampedAmount = min(0, dragAmount * Limits.dragDampingFactor)
                                dragOffset = CGSize(width: 0, height: dampedAmount)
                                let isInSaveZone = dragAmount < Limits.saveIndicatorThreshold
                                if isInSaveZone && !showSaveIndicator {
                                    UIAccessibility.post(
                                        notification: .announcement,
                                        argument: A11y.StickiesViewOverview.readyToSaveNotification
                                    )
                                }
                                showSaveIndicator = isInSaveZone
                            }
                        }
                        .onEnded { gesture in
                            if gesture.translation.height < Limits.saveDragThreshold, hasContent {
                                performSave()
                            } else if !isSaving {
                                withAnimation(.spring(response: AnimationConstants.springResponse, dampingFraction: AnimationConstants.springDampingFraction)) {
                                    dragOffset = .zero
                                    showSaveIndicator = false
                                }
                            }
                        }
                )
                .accessibilityAction(named: A11y.StickiesViewOverview.saveAction) {
                    performSave(delayed: false)
                }
            } else {
                StickiesView(lastItem: lastItem, mode: $viewModel.mode)
            }
        }
        .onChange(of: viewModel.mode) { oldValue, newValue in
            if newValue == .view {
                dictation?.reset()
            }
            if newValue == .edit && oldValue == .view {
                Task {
                    try? await Task.sleep(for: .seconds(Timing.accessibilityNotificationDelay))
                    responseIsFocussed = true
                }
            }
        }
        .photosPicker(isPresented: $showsLibrary, selection: $libraryItem, matching: .images)
        .imagePlaygroundSheet(
            isPresented: $showsIllustration,
            concept: String(viewModel.text.prefix(Limits.maxCharacters))
        ) { url in
            Task {
                // Same path as a library photo: downsized and stripped by `photoPicked`.
                if let data = try? Data(contentsOf: url) {
                    await viewModel.photoPicked(data)
                } else {
                    viewModel.errorMessage = Copies.Camera.photoLoadFailed
                }
                try? FileManager.default.removeItem(at: url)
            }
        }
        .onAppear(perform: setUpDictation)
        .onDisappear { dictation?.reset() }
        .onChange(of: libraryItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self) {
                    await viewModel.photoPicked(data)
                } else {
                    viewModel.errorMessage = Copies.Camera.photoLoadFailed
                }
                libraryItem = nil
            }
        }
        .task(id: viewModel.selectedPhotoData) {
            guard let data = viewModel.selectedPhotoData else {
                previewImage = nil
                return
            }
            previewImage = await ImageDownsampler.image(from: data, maxPixelSize: ImageDownsampler.stickyPixelSize)
        }
        .localized()
    }

    // MARK: - Actions

    /// Single entry point for every save trigger (button, drag, VoiceOver).
    /// `isSaving` blocks re-entry while the delayed save is in flight, so a
    /// double tap or drag + tap can't store the same kudo twice.
    private func performSave(delayed: Bool = true) {
        guard hasContent, !isSaving else { return }
        isSaving = true
        dictation?.reset()
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        Task {
            if delayed {
                try? await Task.sleep(for: .seconds(Timing.saveActionDelay))
            }
            viewModel.save()
            withAnimation(.spring(response: AnimationConstants.springResponse, dampingFraction: AnimationConstants.springDampingFraction)) {
                dragOffset = .zero
                showSaveIndicator = false
            }
            isSaving = false
        }
    }

    private func setUpDictation() {
        guard dictation == nil else { return }
        let model = AppFactory.makeDictationViewModel()
        model.onText = { [viewModel] text in
            viewModel.text = text
        }
        model.onProblem = { [viewModel] problem in
            viewModel.errorMessage = Self.message(for: problem)
        }
        dictation = model
    }

    private static func message(for problem: DictationViewModel.Problem) -> String {
        switch problem {
        case .failed(.microphoneDenied): return Copies.Dictation.errorDenied
        case .failed(.unavailable): return Copies.Dictation.errorUnavailable
        case .failed(.failed): return Copies.Dictation.errorFailed
        case .nothingHeard: return Copies.Dictation.nothingHeard
        case .rewriteFailed: return Copies.Dictation.rewriteFailed
        }
    }

    private var isListening: Bool { dictation?.state == .listening }
    private var isRewriting: Bool { dictation?.isRewriting == true }

    // MARK: - Sticky editor

    /// Everything happens on the sticky: ✨ top left, close top right, the
    /// text in the middle, and mic, photo and done at the bottom right.
    private var stickyEditor: some View {
        VStack(spacing: Space.extraSmall) {
            HStack {
                if let dictation, dictation.showsSpark {
                    sparkMenu(dictation)
                }
                Spacer()
                closeButton
            }
            textEditor
                .overlay(alignment: .top) {
                    if showsSparkLevels, let dictation, dictation.showsSpark {
                        sparkLevels(dictation)
                            .transition(reduceMotion ? .opacity : .scale(scale: 0.9, anchor: .topLeading).combined(with: .opacity))
                    }
                }
            HStack(alignment: .bottom, spacing: Space.small) {
                if let previewImage {
                    photoThumbnail(previewImage)
                }
                Spacer()
                counter
                micButton
                photoMenu
                doneButton
            }
        }
        .frame(width: Dimensions.stickyEditorSize, height: Dimensions.stickyEditorSize)
    }

    private var textEditor: some View {
        // The note has a fixed size: past this the placeholder and the text get cut.
        ZStack(alignment: .topLeading) {
            if viewModel.text.isEmpty {
                Text(isListening ? Copies.Dictation.listeningHint : Copies.StickiesViewOverView.textEditorPlaceHolder)
                    .foregroundStyle(.black.opacity(0.7))
                    .font(.body)
                    .padding(.horizontal, Space.extraSmall)
                    .padding(.top, 8)
                    .accessibilityHidden(true)
            }

            TextEditor(text: textBinding)
                .focused($responseIsFocussed)
                .scrollContentBackground(.hidden)
                .background(Color.clear)
                .foregroundStyle(.black)
                .font(.body)
                .opacity(isRewriting ? 0.4 : 1)
                .disabled(isListening || isRewriting)
                .task {
                    try? await Task.sleep(for: .seconds(Timing.focusDelay))
                    responseIsFocussed = true
                    try? await Task.sleep(for: .seconds(Timing.accessibilityNotificationDelay))
                    UIAccessibility.post(
                        notification: .screenChanged,
                        argument: A11y.StickiesViewOverview.editModeNotification
                    )
                }
                .accessibilityLabel(A11y.StickiesViewOverview.textEditorLabel)
                .accessibilityHint(A11y.StickiesViewOverview.textEditorHint)
                .accessibilityIdentifier(A11y.StickiesViewOverview.textEditorIdentifer)
                .accessibilityAddTraits(isListening ? .updatesFrequently : [])
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .frame(maxHeight: .infinity)
    }

    private var counter: some View {
        Text(wasTruncated
             ? Copies.StickiesViewOverView.textTruncated(max: maxCharacters)
             : "\(characterCount)/\(maxCharacters)")
            .font(.caption2)
            // Dark red and 70% black keep ≥ 4.5:1 on every sticky color
            // (system red was 1.8:1 on orange).
            .foregroundStyle(wasTruncated ? Color(red: 0.55, green: 0, blue: 0) : .black.opacity(0.7))
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .accessibilityLabel(
                A11y.StickiesViewOverview.charCounterLabel(
                    count: characterCount,
                    max: maxCharacters
                )
            )
    }

    private var closeButton: some View {
        Button {
            responseIsFocussed = false
            dictation?.reset()
            viewModel.cancelEdit()
        } label: {
            Image(systemName: Icon.close.rawValue)
                .stickyIcon(fill: .white.opacity(0.7), size: 36)
        }
        .frame(width: 44, height: 44)
        .accessibilityShowsLargeContentViewer()
        .accessibilityLabel(Copies.StickiesViewOverView.cancelButton)
        .accessibilityIdentifier(A11y.StickiesViewOverview.cancelButtonIdentifier)
    }

    private var doneButton: some View {
        Button {
            performSave()
        } label: {
            Image(systemName: Icon.checkmark.rawValue)
                .stickyIcon(fill: hasContent ? .green : .gray.opacity(0.5))
        }
        .disabled(!hasContent || isSaving || isListening || isRewriting)
        .accessibilityShowsLargeContentViewer()
        .accessibilityLabel(A11y.StickiesViewOverview.saveButtonLabel)
        .accessibilityHint(A11y.StickiesViewOverview.saveButtonHint)
        .accessibilityIdentifier(A11y.StickiesViewOverview.saveButtonIdentifier)
    }

    private var micButton: some View {
        Button {
            guard let dictation else { return }
            responseIsFocussed = false
            dictation.micTapped(currentText: viewModel.text)
        } label: {
            Image(systemName: isListening ? Icon.waveform.rawValue : Icon.mic.rawValue)
                .symbolEffect(.variableColor.iterative, isActive: isListening)
                .stickyIcon(fill: .orange)
        }
        .disabled(isRewriting)
        .accessibilityShowsLargeContentViewer()
        .accessibilityLabel(isListening ? Copies.Dictation.finishLabel : Copies.Dictation.buttonLabel)
        .accessibilityIdentifier(A11y.Dictation.dictateButton)
    }

    /// Camera or library, from one icon.
    private var photoMenu: some View {
        Menu {
            Button(Copies.Camera.takePhoto, systemImage: Icon.camera.rawValue) {
                responseIsFocussed = false
                viewModel.showCamera = true
            }
            Button(Copies.Camera.library, systemImage: Icon.photoLibrary.rawValue) {
                responseIsFocussed = false
                showsLibrary = true
            }
            if supportsImagePlayground {
                Button(Copies.Camera.illustration, systemImage: Icon.illustration.rawValue) {
                    responseIsFocussed = false
                    showsIllustration = true
                }
            }
        } label: {
            Image(systemName: Icon.camera.rawValue)
                .stickyIcon(fill: .white.opacity(0.7))
        }
        .disabled(isListening)
        .accessibilityShowsLargeContentViewer()
        .accessibilityLabel(viewModel.selectedPhotoData == nil ? Copies.Camera.addPhoto : Copies.Camera.changePhoto)
        .accessibilityIdentifier(A11y.StickiesViewOverview.photoMenuIdentifier)
    }

    private func photoThumbnail(_ image: UIImage) -> some View {
        Image(uiImage: image)
            .resizable()
            .scaledToFill()
            .frame(width: 56, height: 56)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(alignment: .topTrailing) {
                Button {
                    withAnimation { viewModel.selectedPhotoData = nil }
                } label: {
                    Image(systemName: Icon.xmark.rawValue)
                        .font(.body)
                        .foregroundStyle(.white, .black.opacity(0.6))
                }
                .offset(x: 8, y: -8)
                .accessibilityLabel(Copies.Camera.removePhoto)
            }
            .accessibilityElement(children: .contain)
    }

    /// ✨ in the corner: opens the levels on the sticky itself.
    private func sparkMenu(_ dictation: DictationViewModel) -> some View {
        Button {
            withAnimation(reduceMotion ? nil : .snappy) { showsSparkLevels.toggle() }
        } label: {
            Group {
                if dictation.isRewriting {
                    ProgressView().tint(.black)
                } else {
                    Text("✨").font(.system(size: 20))
                }
            }
            .stickyIcon(fill: .white.opacity(showsSparkLevels ? 1 : 0.7), size: 36)
        }
        .frame(width: 44, height: 44)
        .disabled(dictation.isRewriting || isListening)
        .accessibilityShowsLargeContentViewer()
        .accessibilityLabel(Copies.Dictation.sparkLabel)
        .accessibilityValue(dictation.isRewriting ? Copies.Dictation.rewriting : Self.levelName(dictation.level))
        .accessibilityIdentifier(A11y.Dictation.sparkMenu)
    }

    /// The four levels as pills in a 2×2 grid over the text; the current one filled.
    private func sparkLevels(_ dictation: DictationViewModel) -> some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: Space.extraSmall) {
            ForEach(SparkLevel.allCases, id: \.self) { level in
                let isSelected = dictation.level == level
                Button {
                    withAnimation(reduceMotion ? nil : .snappy) { showsSparkLevels = false }
                    dictation.selectLevel(level)
                } label: {
                    Text(Self.levelName(level))
                        .font(.subheadline.weight(isSelected ? .semibold : .regular))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .foregroundStyle(isSelected ? .white : .black)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(Capsule().fill(isSelected ? Self.sparkAccent : .white.opacity(0.8)))
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(Space.small)
        .background(RoundedRectangle(cornerRadius: 18).fill(Color(red: 1, green: 0.96, blue: 0.78)))
        .shadow(color: .black.opacity(0.12), radius: 6, y: 3)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Copies.Dictation.sparkLabel)
        .accessibilityAction(.escape) { showsSparkLevels = false }
    }

    /// Fixed, not the asset: the sticky is always light, even in dark mode.
    private static let sparkAccent = Color(red: 0.70, green: 0.30, blue: 0)

    private static func levelName(_ level: SparkLevel) -> String {
        switch level {
        case .asIs: return Copies.Dictation.levelAsIs
        case .touch: return Copies.Dictation.levelTouch
        case .spark: return Copies.Dictation.levelSpark
        case .allOut: return Copies.Dictation.levelAllOut
        }
    }
}

/// A round icon button face, as in the sticky's corners.
private struct StickyIcon: ViewModifier {
    let fill: Color
    let size: CGFloat

    func body(content: Content) -> some View {
        content
            .font(.system(size: size * 0.4, weight: .semibold))
            .foregroundStyle(.black)
            .frame(width: size, height: size)
            .background(Circle().fill(fill))
    }
}

private extension View {
    func stickyIcon(fill: Color, size: CGFloat = 44) -> some View {
        modifier(StickyIcon(fill: fill, size: size))
    }
}
