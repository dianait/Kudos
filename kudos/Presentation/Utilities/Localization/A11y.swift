import Foundation

enum A11y {
    enum Jar {
        static let identifier = "Jar Button"
        static func label(count: Int) -> String {
            "jar_button_label".localized.replacingOccurrences(of: "{count}", with: "\(count)").replacingOccurrences(of: "{plural}", with: count == 1 ? "jar_singular".localized : "jar_plural".localized)
        }
        static var hint: String { "jar_button_hint".localized }
    }

    enum StickiesView {
        static let stickie = "Main Stickie"
        static var hint: String { "stickies_view_hint".localized }
        static func label(lastMessage: String) -> String {
            lastMessage.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "stickies_view_label_empty".localized : lastMessage
        }
    }

    enum MainView {
        static let titleIdentifier = "About me Title"
    }

    enum SettingsView {
        static var sendFeedbackHint: String { "settings_send_feedback_hint".localized }
    }

    enum ConfirmationView {
        static var label: String { "confirmation_view_label".localized }
        static var hint: String { "confirmation_view_hint".localized }
        static var noti: String { "confirmation_view_notification".localized }
        static let view = "Confirmation Pop-Up"
        static let button = "Continue Button"
    }

    enum Dictation {
        static let dictateButton = "Dictate button"
        static let sparkMenu = "Spark menu"
    }

    enum StickiesViewOverview {
        static var editModeNotification: String { "stickies_overview_edit_mode".localized }
        static var textEditorLabel: String { "stickies_overview_text_editor_label".localized }
        static var textEditorHint: String { "stickies_overview_text_editor_hint".localized }
        static let textEditorIdentifer = "Text Editor"
        static let cancelButtonIdentifier = "Cancel button"
        static let photoMenuIdentifier = "Photo menu"
        static func charCounterLabel(count: Int, max: Int) -> String {
            "stickies_overview_char_counter".localized.replacingOccurrences(of: "{count}", with: "\(count)").replacingOccurrences(of: "{max}", with: "\(max)")
        }
        static var readyToSaveNotification: String { "stickies_overview_ready_to_save".localized }
        static var saveAction: String { "stickies_overview_save_action".localized }
        static var saveButtonLabel: String { "stickies_overview_save_button".localized }
        static var saveButtonHint: String { "stickies_overview_save_button_hint".localized }
        static let saveButtonIdentifier = "Save Button"
    }
    
    enum Recap {
        static let button = "Recap Button"
        static let periodPicker = "Recap Period Picker"
        static let text = "Recap Text"
    }

    enum Wrapped {
        static let button = "Wrapped Button"
        static let view = "Wrapped View"
        static let close = "Wrapped Close"
        static let done = "Wrapped Done"
    }

    enum CarouselView {
        static var label: String { "carousel_view_label".localized }
        static var hint: String { "carousel_view_hint".localized }
        static var yearFilterLabel: String { "carousel_view_year_filter_label".localized }
        static var areaFilterLabel: String { "carousel_area_filter_label".localized }
        static func itemLabel(index: Int, total: Int) -> String {
            "carousel_view_item_label".localized
                .replacingOccurrences(of: "{index}", with: "\(index + 1)")
                .replacingOccurrences(of: "{total}", with: "\(total)")
        }
        static func itemIdentifier(index: Int) -> String { "Achievement \(index) Button" }
        static var deleteLabel: String { "carousel_view_delete_label".localized }
        static var deleteHint: String { "carousel_view_delete_hint".localized }
    }

    enum AccomplishmentDetail {
        static let deleteAlertConfirmIdentifier = "Delete Alert Button"
        static let deleteButtonIdentifier = "Delete achievement"
        static let editButtonIdentifier = "Edit achievement"
        static let editSaveIdentifier = "Edit Save Button"
    }

    enum EmptyStateView {
        static let addButtonIdentifier = "Add Achievement Carousel Empty State Button"
    }
    
    enum StickyView {
        static var label: String { "sticky_view_label".localized }
        static var photoOnly: String { "sticky_view_photo_only".localized }
        static var photoWithCaption: String { "sticky_view_photo_with_caption".localized }
        /// In the app's language, like the rest of what VoiceOver reads.
        @MainActor static func dateLabel(date: Date) -> String {
            let day = date.formatted(.dateTime.day().month().year().locale(LocalizationManager.shared.locale))
            return "sticky_view_date_label".localized.replacingOccurrences(of: "{date}", with: day)
        }
    }
}
