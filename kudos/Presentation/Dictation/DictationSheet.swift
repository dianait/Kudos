import SwiftUI
import UIKit

/// Dictate a kudo: privacy intro (first time), listening, then "chispa".
/// `onSave` gets the final text; the caller stores it as a kudo.
struct DictationSheet: View {
    /// Owned by the presenter (created per presentation), not seeded into @State.
    let viewModel: DictationViewModel
    let onSave: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    var body: some View {
        NavigationStack {
            Group {
                switch viewModel.step {
                case .privacy:
                    DictationPrivacyView(
                        onEnable: { viewModel.acceptPrivacy() },
                        onNotNow: { dismiss() }
                    )
                case .listening:
                    DictationListeningView(
                        transcript: viewModel.transcript,
                        onFinish: { viewModel.finishListening() }
                    )
                case .spark:
                    DictationSparkView(viewModel: viewModel) {
                        let text = viewModel.trimmedResult
                        guard !text.isEmpty else { return }
                        onSave(text)
                        dismiss()
                    }
                case .failed(let error):
                    messageView(Self.message(for: error), showsSettings: error == .microphoneDenied)
                case .nothingHeard:
                    messageView(Copies.Dictation.nothingHeard, showsSettings: false)
                }
            }
            .padding(Space.medium)
            .animation(.default, value: viewModel.step)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(Copies.Dictation.close, systemImage: Icon.xmark.rawValue) { dismiss() }
                        .labelStyle(.iconOnly)
                }
            }
        }
        .task { viewModel.begin() }
        .onDisappear { viewModel.cancel() }
        .localized()
    }

    private static func message(for error: DictationError) -> String {
        switch error {
        case .microphoneDenied: return Copies.Dictation.errorDenied
        case .unavailable: return Copies.Dictation.errorUnavailable
        case .failed: return Copies.Dictation.errorFailed
        }
    }

    @ViewBuilder
    private func messageView(_ message: String, showsSettings: Bool) -> some View {
        VStack(spacing: Space.mediumLarge) {
            Spacer()
            Image(systemName: Icon.mic.rawValue)
                .font(.system(size: 44))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Text(message)
                .font(.title3)
                .multilineTextAlignment(.center)
            Spacer()
            if showsSettings, let url = URL(string: UIApplication.openSettingsURLString) {
                DictationPrimaryButton(title: Copies.Dictation.openSettings) { openURL(url) }
            } else {
                DictationPrimaryButton(title: Copies.Dictation.tryAgain) { viewModel.acceptPrivacy() }
            }
        }
    }
}

// MARK: - Privacy intro

private struct DictationPrivacyView: View {
    let onEnable: () -> Void
    let onNotNow: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Space.mediumLarge) {
            Image(systemName: Icon.mic.rawValue)
                .font(.system(size: 32))
                .foregroundStyle(.black)
                .frame(width: 64, height: 64)
                .background(Circle().fill(Color.orange))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Space.small) {
                Text(Copies.Dictation.introTitle)
                    .font(.largeTitle.bold())
                    .accessibilityAddTraits(.isHeader)
                Text(Copies.Dictation.introSubtitle)
                    .foregroundStyle(.secondary)
            }
            row(Icon.lockShield, Copies.Dictation.introNoRecordingTitle, Copies.Dictation.introNoRecordingBody)
            row(Icon.iphoneLock, Copies.Dictation.introOnDeviceTitle, Copies.Dictation.introOnDeviceBody)
            row(Icon.pencil, Copies.Dictation.introYouDecideTitle, Copies.Dictation.introYouDecideBody)
            Spacer()
            Text(Copies.Dictation.introPermissionNote)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
                .multilineTextAlignment(.center)
            DictationPrimaryButton(title: Copies.Dictation.introEnable, action: onEnable)
            Button(Copies.Dictation.introNotNow, action: onNotNow)
                .frame(maxWidth: .infinity)
                .foregroundStyle(.primary)
        }
    }

    private func row(_ icon: Icon, _ title: String, _ body: String) -> some View {
        HStack(alignment: .top, spacing: Space.medium) {
            Image(systemName: icon.rawValue)
                .font(.title3)
                .frame(width: 28)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Space.extraSmall) {
                Text(title).font(.headline)
                Text(body).font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Listening

private struct DictationListeningView: View {
    let transcript: String
    let onFinish: () -> Void

    var body: some View {
        VStack(spacing: Space.mediumLarge) {
            Text(Copies.Dictation.listeningTitle)
                .font(.title2.bold())
                .accessibilityAddTraits(.isHeader)
            DictationSticky {
                Text(transcript.isEmpty ? Copies.Dictation.listeningHint : transcript)
                    .font(.title3)
                    .foregroundStyle(transcript.isEmpty ? .black.opacity(0.4) : .black)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .accessibilityAddTraits(.updatesFrequently)
            }
            Label(Copies.Dictation.privacyNote, systemImage: Icon.lockShield.rawValue)
                .font(.footnote)
                .foregroundStyle(.secondary)
            Spacer()
            Button(action: onFinish) {
                Image(systemName: Icon.waveform.rawValue)
                    .font(.system(size: 32, weight: .semibold))
                    .symbolEffect(.variableColor.iterative, isActive: true)
                    .foregroundStyle(.black)
                    .frame(width: 88, height: 88)
                    .background(Circle().fill(Color.orange))
                    .shadow(color: .orange.opacity(0.35), radius: 12, y: 6)
            }
            .accessibilityLabel(Copies.Dictation.finishLabel)
            .accessibilityIdentifier(A11y.Dictation.finishButton)
            Text(Copies.Dictation.tapToFinish)
                .font(.subheadline.weight(.semibold))
                .accessibilityHidden(true)
        }
    }
}

// MARK: - Chispa

private struct DictationSparkView: View {
    @Bindable var viewModel: DictationViewModel
    let onSave: () -> Void

    private var levelBinding: Binding<Double> {
        Binding(
            get: { Double(viewModel.level.rawValue) },
            set: { viewModel.selectLevel(SparkLevel(rawValue: Int($0.rounded())) ?? .asIs) }
        )
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.mediumLarge) {
                Text(Copies.Dictation.sparkTitle)
                    .font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)

                if viewModel.canSpark {
                    levelPicker
                } else {
                    Text(Copies.Dictation.sparkUnavailable)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                DictationSticky {
                    ZStack {
                        TextEditor(text: $viewModel.result)
                            .scrollContentBackground(.hidden)
                            .font(.title3)
                            .foregroundStyle(.black)
                            .opacity(viewModel.isRewriting ? 0.3 : 1)
                            .disabled(viewModel.isRewriting)
                            .accessibilityLabel(Copies.Dictation.resultLabel)
                            .accessibilityIdentifier(A11y.Dictation.resultEditor)
                        if viewModel.isRewriting {
                            ProgressView(Copies.Dictation.rewriting)
                                .tint(.black)
                                .foregroundStyle(.black)
                        }
                    }
                }

                Text("\(viewModel.result.count)/\(Limits.maxCharacters)")
                    .font(.caption)
                    .foregroundStyle(viewModel.result.count > Limits.maxCharacters ? .red : .secondary)
                    .frame(maxWidth: .infinity, alignment: .trailing)

                if viewModel.rewriteFailed {
                    Text(Copies.Dictation.rewriteFailed)
                        .font(.footnote)
                        .foregroundStyle(.red)
                }

                if viewModel.level.rewrites {
                    VStack(alignment: .leading, spacing: Space.extraSmall) {
                        Text(Copies.Dictation.youSaid)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Text(viewModel.transcript)
                            .font(.subheadline)
                    }
                    .padding(Space.medium)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Color.secondary.opacity(0.12)))
                    .accessibilityElement(children: .combine)
                }

                HStack(spacing: Space.medium) {
                    if viewModel.level.rewrites {
                        Button {
                            viewModel.anotherVersion()
                        } label: {
                            Label(Copies.Dictation.anotherVersion, systemImage: Icon.shuffle.rawValue)
                                .font(.headline)
                                .frame(maxWidth: .infinity, minHeight: 52)
                                .overlay(Capsule().stroke(Color.secondary.opacity(0.4), lineWidth: 1.5))
                        }
                        .foregroundStyle(.primary)
                        .disabled(viewModel.isRewriting)
                    }
                    DictationPrimaryButton(title: Copies.Dictation.save, action: onSave)
                        .disabled(viewModel.isRewriting || viewModel.trimmedResult.isEmpty)
                        .accessibilityIdentifier(A11y.Dictation.saveButton)
                }

                if viewModel.level.rewrites {
                    Text(Copies.Dictation.rewrittenFooter)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .multilineTextAlignment(.center)
                }
            }
        }
    }

    private var levelPicker: some View {
        VStack(spacing: Space.small) {
            HStack {
                Text(Copies.Dictation.sparkLabel).font(.headline)
                Spacer()
                Text(Self.name(viewModel.level))
                    .font(.headline)
                    .foregroundStyle(.orange)
            }
            .accessibilityHidden(true)
            Slider(value: levelBinding, in: 0...Double(SparkLevel.allCases.count - 1), step: 1)
                .tint(.orange)
                .disabled(viewModel.isRewriting)
                .accessibilityLabel(Copies.Dictation.sparkLabel)
                .accessibilityValue(Self.name(viewModel.level))
                .accessibilityIdentifier(A11y.Dictation.sparkSlider)
            HStack {
                ForEach(SparkLevel.allCases, id: \.self) { level in
                    Text(Self.name(level))
                        .font(.caption2)
                        .foregroundStyle(level == viewModel.level ? .primary : .secondary)
                        .frame(maxWidth: .infinity)
                }
            }
            .accessibilityHidden(true)
        }
    }

    static func name(_ level: SparkLevel) -> String {
        switch level {
        case .asIs: return Copies.Dictation.levelAsIs
        case .touch: return Copies.Dictation.levelTouch
        case .spark: return Copies.Dictation.levelSpark
        case .allOut: return Copies.Dictation.levelAllOut
        }
    }
}

// MARK: - Shared pieces

private struct DictationSticky<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        content
            .padding(Space.medium)
            .frame(maxWidth: .infinity, minHeight: 180, maxHeight: 220)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color.fromString(Copies.Colors.yellow.rawValue))
                    .shadow(color: .black.opacity(0.15), radius: 6, y: 4)
            )
    }
}

private struct DictationPrimaryButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .foregroundStyle(.black)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(Capsule().fill(Color.orange))
        }
    }
}
