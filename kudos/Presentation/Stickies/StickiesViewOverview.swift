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
    /// Created per presentation, so each dictation starts clean.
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
                        cameraButton
                        libraryButton
                        if viewModel.selectedPhotoData == nil {
                            dictateButton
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
            if newValue == .edit && oldValue == .view {
                Task {
                    try? await Task.sleep(for: .seconds(Timing.accessibilityNotificationDelay))
                    responseIsFocussed = true
                }
            }
        }
        .sheet(item: $dictation) { dictation in
            DictationSheet(viewModel: dictation) { text in
                viewModel.text = text
                performSave(delayed: false)
            }
        }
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

    // MARK: - Subviews

    @ViewBuilder
    private var textInputView: some View {
        VStack {
            ZStack(alignment: .topLeading) {
                if viewModel.text.isEmpty {
                    Text(Copies.StickiesViewOverView.textEditorPlaceHolder)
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
            }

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

    @ViewBuilder
    private var dictateButton: some View {
        Button {
            responseIsFocussed = false
            dictation = AppFactory.makeDictationViewModel()
        } label: {
            HStack(spacing: Space.small) {
                Image(systemName: Icon.mic.rawValue)
                Text(Copies.Dictation.button)
            }
            .font(.subheadline)
            .fontWeight(.medium)
            .foregroundStyle(.white)
            .padding(.horizontal, Space.medium)
            .padding(.vertical, Space.small)
            .background(Capsule().fill(Color.orange))
        }
        .padding(.top, Space.small)
        .accessibilityLabel(Copies.Dictation.buttonLabel)
        .accessibilityIdentifier(A11y.Dictation.dictateButton)
    }

    @ViewBuilder
    private var libraryButton: some View {
        PhotosPicker(selection: $libraryItem, matching: .images) {
            HStack(spacing: Space.small) {
                Image(systemName: Icon.photoLibrary.rawValue)
                Text(Copies.Camera.library)
            }
            .font(.subheadline)
            .fontWeight(.medium)
            .foregroundStyle(.white)
            .padding(.horizontal, Space.medium)
            .padding(.vertical, Space.small)
            .background(Capsule().fill(Color.orange))
        }
        .padding(.top, Space.small)
        .accessibilityLabel(Copies.Camera.libraryLabel)
    }

    @ViewBuilder
    private var cameraButton: some View {
        Button {
            viewModel.showCamera.toggle()
        } label: {
            HStack(spacing: Space.small) {
                Image(systemName: Icon.camera.rawValue)
                Text(viewModel.selectedPhotoData == nil ? Copies.Camera.addPhoto : Copies.Camera.changePhoto)
            }
            .font(.subheadline)
            .fontWeight(.medium)
            .foregroundStyle(.white)
            .padding(.horizontal, Space.medium)
            .padding(.vertical, Space.small)
            .background(Capsule().fill(Color.orange))
        }
        .padding(.top, Space.small)
        .accessibilityLabel(Copies.Camera.addPhoto)
        .accessibilityHint(Copies.Camera.addPhotoHint)
    }
}
