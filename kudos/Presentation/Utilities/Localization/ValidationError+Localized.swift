import Foundation

extension ValidationError: LocalizedError {
    var errorDescription: String? {
        switch self {
        case .emptyText:
            return "validation_error_empty_text".localized
        case .textTooLong(let maxLength):
            return "validation_error_text_too_long".localized.replacingOccurrences(of: "{max}", with: "\(maxLength)")
        }
    }
}
