import Foundation
import SwiftUI

extension String {
    var localized: String {
        return LocalizationManager.localizedString(for: self)
    }
}

enum Copies {
    static var homeTab: String { "home_tab".localized }
    static var carouselTab: String { "carousel_tab".localized }

    static var viewTitle: String { "celebrate_title_long".localized }
    static var viewDescription: String { "view_description_long".localized }
    static var editDescription: String { "edit_description_long".localized }

    static var editTitle: String {
        return "edit_title".localized
    }

    static var aboutTitle: String {
        return "about_title".localized
    }

    static var settingsTitle: String {
        return "settings_title".localized
    }

    enum LanguageSettingsView {
        static var title: String {
            return "select_language".localized
        }
    }

    enum Onboarding {
        static var skip: String { "onboarding_button_skip".localized }
    }

    enum SettingsView {
        static var generalSection: String { "settings_general_section".localized }
        static var appearanceSection: String { "settings_appearance_section".localized }
        static var colorSchemeLabel: String { "settings_color_scheme_label".localized }
        static var colorSchemeSystem: String { "settings_color_scheme_system".localized }
        static var colorSchemeLight: String { "settings_color_scheme_light".localized }
        static var colorSchemeDark: String { "settings_color_scheme_dark".localized }
        static var showOnboarding: String { "settings_show_onboarding".localized }
        static var sendFeedback: String { "settings_send_feedback".localized }
        static var dataSection: String { "settings_data_section".localized }
        static var dataSectionFooter: String { "settings_data_section_footer".localized }
        static var exportBackup: String { "settings_export_backup".localized }
        static var importBackup: String { "settings_import_backup".localized }
        static var icloudSync: String { "settings_icloud_sync".localized }
        static func icloudStatus(_ status: ICloudSyncStatus) -> String {
            switch status {
            case .on: "settings_icloud_on".localized
            case .signedOut: "settings_icloud_signed_out".localized
            case .unavailable: "settings_icloud_unavailable".localized
            }
        }
    }

    enum Backup {
        static var defaultFilename: String { "backup_default_filename".localized }
        static var importErrorInvalid: String { "backup_import_error_invalid".localized }
        static var importErrorUnsupported: String { "backup_import_error_unsupported".localized }
        static var importErrorTooLarge: String { "backup_import_error_too_large".localized }
        static var importSuccessTitle: String { "backup_import_success_title".localized }
        static func importSuccessMessage(imported: Int, skipped: Int) -> String {
            String(format: "backup_import_success_message".localized, imported, skipped)
        }
        static var importedConfirmationTitle: String { "backup_imported_confirmation_title".localized }
        static func importedConfirmationDescription(imported: Int, skipped: Int) -> String {
            if skipped > 0 {
                return String(format: "backup_imported_confirmation_description_with_skipped".localized, imported, skipped)
            } else {
                return String(format: "backup_imported_confirmation_description".localized, imported)
            }
        }
        static var actionOK: String { "backup_action_ok".localized }
    }

    enum ConfirmationView {
        static var title: String {
            return "confirmation_title".localized
        }

        static var description: String {
            return "confirmation_description".localized
        }

        static var button: String {
            return "confirmation_button".localized
        }
    }

    enum StickiesView {
        static var accomplishmentExample1: String {
            return "accomplishment_example1".localized
        }

        static var accomplishmentExample2: String {
            return "accomplishment_example2".localized
        }

        static var accomplishmentExample3: String {
            return "accomplishment_example3".localized
        }
    }

    enum StickiesViewOverView {
        static var textEditorPlaceHolder: String {
            return "text_editor_placeholder".localized
        }

        static var cancelButton: String {
            return "stickies_overview_cancel_button".localized
        }

        static func textTruncated(max: Int) -> String {
            String(format: "stickies_overview_text_truncated".localized, max)
        }
    }

    enum Carousel {
        enum EmptyState {
            static var title: String {
                return "carousel_empty_title".localized
            }

            static var description: String {
                return "carousel_empty_description".localized
            }

            static var benefit1: String {
                return "carousel_empty_benefit1".localized
            }

            static var benefit2: String {
                return "carousel_empty_benefit2".localized
            }

            static var benefit3: String {
                return "carousel_empty_benefit3".localized
            }

            static var addNewButton: String {
                return "carousel_empty_add_button".localized
            }
        }
    }

    enum AboutMe {
        static var title: String {
            return "about_me_title".localized
        }

        static var description: String {
            return "about_me_description".localized
        }

        enum Privacy {
            static var title: String {
                return "privacy_title".localized
            }

            static var description: String {
                return "privacy_description".localized
            }
        }

        enum Landing {
            static var title: String { "landing_title".localized }
            static var description: String { "landing_description".localized }
        }

        enum Footer {
            static var title: String {
                return "footer_title".localized
            }

            static var socialLinks: String {
                return "footer_social_links".localized
            }
        }
    }

    enum ErrorAlert {
        static var title: String { "error_alert_title".localized }
        static var dismiss: String { "error_alert_dismiss".localized }
    }

    enum ErrorView {
        static var title: String {
            return "error_view_title".localized
        }

        static var message: String {
            return "error_view_message".localized
        }

        static var description: String {
            return "error_view_description".localized
        }
    }

    enum InMemoryWarning {
        static var title: String {
            return "in_memory_warning_title".localized
        }

        static var message: String {
            return "in_memory_warning_message".localized
        }

        static var okButton: String {
            return "in_memory_warning_ok".localized
        }
    }

    enum Camera {
        static var addPhoto: String {
            return "camera_add_photo".localized
        }

        static var changePhoto: String {
            return "camera_change_photo".localized
        }

        static var removePhoto: String {
            return "camera_remove_photo".localized
        }

        static var takePhoto: String {
            return "camera_take_photo".localized
        }

        static var notAvailable: String {
            return "camera_not_available".localized
        }

        static var library: String { "camera_library".localized }
        static var photoLoadFailed: String { "camera_photo_load_failed".localized }
        static var illustration: String { "camera_illustration".localized }
    }
    
    enum Dictation {
        static var buttonLabel: String { "dictation_button_label".localized }
        static var listeningHint: String { "dictation_listening_hint".localized }
        static var finishLabel: String { "dictation_finish_label".localized }
        static var sparkLabel: String { "dictation_spark_label".localized }
        static var levelAsIs: String { "dictation_level_as_is".localized }
        static var levelTouch: String { "dictation_level_touch".localized }
        static var levelSpark: String { "dictation_level_spark".localized }
        static var levelAllOut: String { "dictation_level_all_out".localized }
        static var rewriting: String { "dictation_rewriting".localized }
        static var rewriteFailed: String { "dictation_rewrite_failed".localized }
        static var errorDenied: String { "dictation_error_denied".localized }
        static var errorUnavailable: String { "dictation_error_unavailable".localized }
        static var errorFailed: String { "dictation_error_failed".localized }
        static var nothingHeard: String { "dictation_nothing_heard".localized }
    }

    enum Reminder {
        static var toggle: String { "reminder_toggle".localized }
        static var title: String { "reminder_title".localized }
        static var body: String { "reminder_body".localized }
        static var deniedTitle: String { "reminder_denied_title".localized }
        static var deniedMessage: String { "reminder_denied_message".localized }
    }

    enum Area {
        static func title(_ area: KudoArea) -> String { "area_\(area.rawValue)".localized }
        static var none: String { "area_none".localized }
        static var menuLabel: String { "area_menu_label".localized }
    }

    enum Recap {
        static var title: String { "recap_title".localized }
        static var button: String { "recap_button".localized }
        static var periodLabel: String { "recap_period_label".localized }
        static func wholeYear(_ year: Int) -> String {
            "recap_whole_year".localized.replacingOccurrences(of: "{year}", with: "\(year)")
        }
        static var writing: String { "recap_writing".localized }
        static var empty: String { "recap_empty".localized }
        static var failed: String { "recap_failed".localized }
        static var close: String { "recap_close".localized }
    }

    enum Wrapped {
        static var button: String { "wrapped_button".localized }
        static var close: String { "wrapped_close".localized }
        static var introEyebrow: String { "wrapped_intro_eyebrow".localized }
        static var introCaption: String { "wrapped_intro_caption".localized }
        static var totalEyebrow: String { "wrapped_total_eyebrow".localized }
        static func totalCaption(days: Int, photos: Int) -> String {
            let key = photos > 0 ? "wrapped_total_caption_photos" : "wrapped_total_caption"
            return key.localized
                .replacingOccurrences(of: "{days}", with: "\(days)")
                .replacingOccurrences(of: "{photos}", with: "\(photos)")
        }
        static var photosEyebrow: String { "wrapped_photos_eyebrow".localized }
        static func photosCaption(count: Int) -> String {
            "wrapped_photos_caption".localized.replacingOccurrences(of: "{count}", with: "\(count)")
        }
        static var monthEyebrow: String { "wrapped_month_eyebrow".localized }
        static func monthCaption(count: Int) -> String {
            "wrapped_month_caption".localized.replacingOccurrences(of: "{count}", with: "\(count)")
        }
        static var areasEyebrow: String { "wrapped_areas_eyebrow".localized }
        static var firstEyebrow: String { "wrapped_first_eyebrow".localized }
        static var outroCaption: String { "wrapped_outro_caption".localized }
        static var outroButton: String { "wrapped_outro_button".localized }
    }

    enum CarouselFilter {
        static var all: String { "carousel_filter_all".localized }
    }

    enum AccomplishmentDetail {
        static var dateLabel: String {
            return "accomplishment_detail_date_label".localized
        }
        
        static var deleteButton: String {
            return "accomplishment_detail_delete_button".localized
        }
        
        static var deleteHint: String {
            return "accomplishment_detail_delete_hint".localized
        }
        
        static var closeButton: String {
            return "accomplishment_detail_close_button".localized
        }
        
        static var deleteConfirmationTitle: String {
            return "accomplishment_detail_delete_confirmation_title".localized
        }
        
        static var deleteConfirmationMessage: String {
            return "accomplishment_detail_delete_confirmation_message".localized
        }
        
        static var deleteCancel: String {
            return "accomplishment_detail_delete_cancel".localized
        }
        
        static var deleteConfirm: String {
            return "accomplishment_detail_delete_confirm".localized
        }

        static var editButton: String { "accomplishment_detail_edit_button".localized }
        static var shareButton: String { "accomplishment_detail_share_button".localized }
        static var shareTitle: String { "accomplishment_detail_share_title".localized }
        static var editTitle: String { "accomplishment_detail_edit_title".localized }
        static var editSave: String { "accomplishment_detail_edit_save".localized }
        static var editCancel: String { "accomplishment_detail_edit_cancel".localized }
    }
}
