import AppIntents
import SwiftUI
import WidgetKit

/// Control Center, Lock Screen and Action button: opens the app on the editor.
/// `ContentView` handles kudos://add.
struct AddKudoControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "AddKudoControl") {
            ControlWidgetButton(action: OpenURLIntent(URL(string: "kudos://add")!)) {
                Label("control_add_kudo", systemImage: "star.fill")
            }
        }
        .displayName("control_add_kudo")
        .description("control_add_kudo_description")
    }
}
