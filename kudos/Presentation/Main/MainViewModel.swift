import SwiftUI

enum Mode {
    case edit
    case view
}

@Observable
@MainActor
final class MainViewModel {
    var mode: Mode = .view
    var text: String = ""
    var showSavedMessage: Bool = false
    var showImportedMessage: Bool = false
    var lastImportResult: ImportBackupResult?
    var selectedPhotoData: Data?
    var showCamera: Bool = false
    var errorMessage: String?
    var accomplishments: [AccomplishmentItem] = []
    var accomplishmentsCount: Int { accomplishments.count }

    private let addAccomplishmentUseCase: AddAccomplishmentUseCase
    private let editAccomplishmentUseCase: EditAccomplishmentUseCaseProtocol
    private let repository: AccomplishmentRepositoryProtocol
    private let tagAreaUseCase: TagAccomplishmentAreaUseCase?

    /// True when kudos can be tagged by area (Apple Intelligence is ready).
    var canTagAreas: Bool { tagAreaUseCase?.isAvailable ?? false }

    init(
        addAccomplishmentUseCase: AddAccomplishmentUseCase,
        editAccomplishmentUseCase: EditAccomplishmentUseCaseProtocol,
        repository: AccomplishmentRepositoryProtocol,
        tagAreaUseCase: TagAccomplishmentAreaUseCase? = nil
    ) {
        self.tagAreaUseCase = tagAreaUseCase
        self.addAccomplishmentUseCase = addAccomplishmentUseCase
        self.editAccomplishmentUseCase = editAccomplishmentUseCase
        self.repository = repository
    }
    
    func loadAccomplishments() {
          do {
              accomplishments = try repository.fetchAllSortedByDateDescending()
          } catch {
              errorMessage = error.localizedDescription
          }
      }

    /// Tags kudos that have no area yet, then reloads. Safe to call often.
    func tagAreas() async {
        guard let tagAreaUseCase, tagAreaUseCase.isAvailable else { return }
        guard let tagged = try? await tagAreaUseCase.tagUntagged(), tagged > 0 else { return }
        loadAccomplishments()
    }

    func setArea(_ area: KudoArea?, for accomplishment: AccomplishmentItem) {
        do {
            try tagAreaUseCase?.setArea(area, for: accomplishment)
            loadAccomplishments()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func cancelEdit() {
        text = ""
        selectedPhotoData = nil
        mode = .view
    }

    func save() {
        let trimmedText = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedText.isEmpty || selectedPhotoData != nil else { return }

        do {
            try addAccomplishmentUseCase.execute(text: text, photoData: selectedPhotoData)
            errorMessage = nil
            showSavedMessage = true
            loadAccomplishments()
            text = ""
            selectedPhotoData = nil
            mode = .view
        } catch {
            errorMessage = error.localizedDescription
        }
    }
    
    /// Returns true when the new text was stored, so the editor can close.
    @discardableResult
    func edit(_ accomplishment: AccomplishmentItem, newText: String) -> Bool {
        do {
            try editAccomplishmentUseCase.execute(item: accomplishment, newText: newText)
            loadAccomplishments()
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    func delete(_ accomplishment: AccomplishmentItem) {
        do {
            try repository.delete(accomplishment)
            loadAccomplishments()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func hideSavedMessage() {
        showSavedMessage = false
    }

    func didImportBackup(_ result: ImportBackupResult) {
        lastImportResult = result
        showImportedMessage = true
        loadAccomplishments()
    }

    func hideImportedMessage() {
        showImportedMessage = false
        lastImportResult = nil
    }

    /// Photo picked from the library: downsampled and re-encoded off the main
    /// thread (also strips metadata such as GPS location).
    func photoPicked(_ data: Data) async {
        let sanitized = await Task.detached(priority: .userInitiated) {
            PhotoSanitizer.sanitize(data)
        }.value
        if let sanitized {
            selectedPhotoData = sanitized
        } else {
            errorMessage = Copies.Camera.photoLoadFailed
        }
    }

    /// Photo taken with the camera: goes through the same sanitizer as
    /// library photos, so both show the same error when it fails.
    func imageSelected(_ image: UIImage) async {
        let data = await Task.detached(priority: .userInitiated) {
            image.jpegData(compressionQuality: 0.9)
        }.value
        guard let data else {
            errorMessage = Copies.Camera.photoLoadFailed
            return
        }
        await photoPicked(data)
    }

}
