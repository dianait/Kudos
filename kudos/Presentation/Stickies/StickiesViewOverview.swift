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
                VStack {
                    ZStack {
                        if let previewImage {
                            photoPreviewView(image: previewImage)
                        } else if viewModel.selectedPhotoData == nil {
                            StickiesView(lastItem: lastItem, mode: $viewModel.mode)
                        }
                        if viewModel.selectedPhotoData == nil {
                            textInputView
                        }
                    }
                    HStack(spacing: Space.medium) {
                        cancelButton
                        saveButton
                    }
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
            previewImage = await ImageDownsampler.image(from: data, maxPixelSize: ImageDownsampler.detailPixelSize)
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

    // MARK: - Subviews

    @ViewBuilder
    private var textInputView: some View {
        VStack {
            ZStack(alignment: .topLeading) {
                if viewModel.text.isEmpty {
                    Text(isListening ? Copies.Dictation.listeningHint : Copies.StickiesViewOverView.textEditorPlaceHolder)
                        .foregroundStyle(.gray)
                        .font(.body)
                        .padding([.leading, .trailing])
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
                    .padding([.leading, .trailing])
                    .frame(width: Dimensions.textEditorWidth, height: Dimensions.textEditorHeight)
                    .accessibilityLabel(A11y.StickiesViewOverview.textEditorLabel)
                    .accessibilityHint(A11y.StickiesViewOverview.textEditorHint)
                    .accessibilityIdentifier(A11y.StickiesViewOverview.textEditorIdentifer)
                    .accessibilityAddTraits(isListening ? .updatesFrequently : [])
            }

            stickyTools
                .frame(width: Dimensions.counterFrameWidth, alignment: .trailing)
                .padding(.trailing)

            Text(wasTruncated
                 ? Copies.StickiesViewOverView.textTruncated(max: maxCharacters)
                 : "\(characterCount)/\(maxCharacters)")
                .font(.caption)
                .foregroundStyle(wasTruncated ? .red : .gray)
                .frame(width: Dimensions.counterFrameWidth, alignment: .trailing)
                .padding(.trailing)
                .accessibilityLabel(
                    A11y.StickiesViewOverview.charCounterLabel(
                        count: characterCount,
                        max: maxCharacters
                    )
                )
        }
    }

    @ViewBuilder
    private func photoPreviewView(image: UIImage) -> some View {
        ZStack(alignment: .topTrailing) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: Dimensions.stickyWidth, height: Dimensions.stickyHeight)
                .clipShape(RoundedRectangle(cornerRadius: CGFloat(Size.small.rawValue)))
                .shadow(color: .black.opacity(0.2), radius: 5, x: 0, y: 3)

            Button {
                withAnimation {
                    viewModel.selectedPhotoData = nil
                }
            } label: {
                Image(systemName: Icon.xmark.rawValue)
                    .font(.title2)
                    .foregroundStyle(.white)
                    .background(Circle().fill(Color.black.opacity(0.6)).frame(width: 30, height: 30))
            }
            .padding(8)
            .accessibilityLabel(Copies.Camera.removePhoto)
        }
        .overlay(alignment: .bottomTrailing) {
            HStack(spacing: Space.small) {
                cameraButton
                libraryButton
            }
            .padding(Space.small)
        }
    }

    @ViewBuilder
    private var cancelButton: some View {
        Button {
            responseIsFocussed = false
            viewModel.cancelEdit()
        } label: {
            HStack(spacing: Space.small) {
                Image(systemName: Icon.xmark.rawValue)
                Text(Copies.StickiesViewOverView.cancelButton)
            }
            .font(.subheadline)
            .fontWeight(.medium)
            .foregroundStyle(.white)
            .padding(.horizontal, Space.medium)
            .padding(.vertical, Space.small)
            .background(Capsule().fill(Color.gray.opacity(0.7)))
        }
        .padding(.top, Space.extraSmall)
        .accessibilityIdentifier(A11y.StickiesViewOverview.cancelButtonIdentifier)
    }

    @ViewBuilder
    private var saveButton: some View {
        Button {
            performSave()
        } label: {
            HStack(spacing: Space.small) {
                Image(systemName: Icon.checkmark.rawValue)
                Text(Copies.StickiesViewOverView.saveButton)
            }
            .font(.subheadline)
            .fontWeight(.medium)
            .foregroundStyle(.white)
            .padding(.horizontal, Space.medium)
            .padding(.vertical, Space.small)
            .background(Capsule().fill(hasContent ? Color.green : Color.gray))
        }
        .disabled(!hasContent || isSaving)
        .padding(.top, Space.extraSmall)
        .accessibilityLabel(A11y.StickiesViewOverview.saveButtonLabel)
        .accessibilityHint(A11y.StickiesViewOverview.saveButtonHint)
        .accessibilityIdentifier(A11y.StickiesViewOverview.saveButtonIdentifier)
    }

    // MARK: - Sticky tools

    /// Icons in the sticky's corner. After dictating: undo and the chispa
    /// chip; otherwise photo and mic. Only Cancel and Save stay outside.
    @ViewBuilder
    private var stickyTools: some View {
        HStack(spacing: Space.small) {
            if let dictation, dictation.showsSpark {
                if dictation.canUndo {
                    undoButton(dictation)
                }
                sparkChip(dictation)
            } else if !isListening {
                cameraButton
                libraryButton
            }
            micButton
        }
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
        .accessibilityLabel(isListening ? Copies.Dictation.finishLabel : Copies.Dictation.buttonLabel)
        .accessibilityIdentifier(A11y.Dictation.dictateButton)
    }

    private func undoButton(_ dictation: DictationViewModel) -> some View {
        Button {
            dictation.undo()
        } label: {
            Image(systemName: Icon.undo.rawValue)
                .stickyIcon(fill: .white.opacity(0.7))
        }
        .accessibilityLabel(Copies.Dictation.undo)
        .accessibilityIdentifier(A11y.Dictation.undoButton)
    }

    /// One tap, one level more (Un toque → Con chispa → A tope → Un toque).
    /// The dots show the current level.
    private func sparkChip(_ dictation: DictationViewModel) -> some View {
        Button {
            dictation.sparkTapped()
        } label: {
            HStack(spacing: Space.small) {
                if dictation.isRewriting {
                    ProgressView().tint(.black)
                } else {
                    Image(systemName: Icon.sparkles.rawValue)
                }
                Text(Copies.Dictation.sparkLabel)
                HStack(spacing: 3) {
                    ForEach(1...3, id: \.self) { dot in
                        Circle()
                            .fill(.black.opacity(dot <= dictation.level.rawValue ? 1 : 0.25))
                            .frame(width: 6, height: 6)
                    }
                }
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.black)
            .padding(.horizontal, Space.medium)
            .frame(minHeight: 44)
            .background(Capsule().fill(Color.orange))
        }
        .disabled(dictation.isRewriting)
        .accessibilityLabel(Copies.Dictation.sparkLabel)
        .accessibilityValue(dictation.isRewriting ? Copies.Dictation.rewriting : Self.levelName(dictation.level))
        .accessibilityHint(Copies.Dictation.sparkHint)
        .accessibilityIdentifier(A11y.Dictation.sparkChip)
    }

    private static func levelName(_ level: SparkLevel) -> String {
        switch level {
        case .asIs: return Copies.Dictation.levelAsIs
        case .touch: return Copies.Dictation.levelTouch
        case .spark: return Copies.Dictation.levelSpark
        case .allOut: return Copies.Dictation.levelAllOut
        }
    }

    private var libraryButton: some View {
        PhotosPicker(selection: $libraryItem, matching: .images) {
            Image(systemName: Icon.photoLibrary.rawValue)
                .stickyIcon(fill: .white.opacity(0.7))
        }
        .accessibilityLabel(Copies.Camera.libraryLabel)
    }

    private var cameraButton: some View {
        Button {
            viewModel.showCamera.toggle()
        } label: {
            Image(systemName: Icon.camera.rawValue)
                .stickyIcon(fill: .white.opacity(0.7))
        }
        .accessibilityLabel(viewModel.selectedPhotoData == nil ? Copies.Camera.addPhoto : Copies.Camera.changePhoto)
        .accessibilityHint(Copies.Camera.addPhotoHint)
    }
}

/// A 44pt round icon button face, as in the sticky's corner.
private struct StickyIcon: ViewModifier {
    let fill: Color

    func body(content: Content) -> some View {
        content
            .font(.system(size: 18, weight: .semibold))
            .foregroundStyle(.black)
            .frame(width: 44, height: 44)
            .background(Circle().fill(fill))
    }
}

private extension View {
    func stickyIcon(fill: Color) -> some View {
        modifier(StickyIcon(fill: fill))
    }
}
