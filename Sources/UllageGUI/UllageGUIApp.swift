import SwiftUI

@main
struct UllageGUIApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup("Ullage") {
            ContentView()
                .environmentObject(model)
                .frame(minWidth: 900, minHeight: 580)
        }
        .commands {
            CommandGroup(after: .newItem) {
                Button("Refresh Steam Library") { model.refresh() }
                    .keyboardShortcut("r", modifiers: [.command])
            }
        }

        Settings {
            SettingsView()
                .environmentObject(model)
        }
    }
}
