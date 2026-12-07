import AppIntents
import SwiftUI
import WidgetKit

/// Control Center, Lock Screen and Action button: opens Kudos ready to write.
struct NewKudoControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "dev.dianait.kudosapp.widget.NewKudo") {
            ControlWidgetButton(action: NewKudoIntent()) {
                Label("control_new_kudo_title", systemImage: "star.fill")
            }
        }
        .displayName("control_new_kudo_title")
        .description("control_new_kudo_description")
    }
}
