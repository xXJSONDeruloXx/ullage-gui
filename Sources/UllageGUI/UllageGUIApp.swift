import SwiftUI

@main
struct UllageGUIApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup("Ullage") {
            ContentView()
                .environmentObject(model)
                .frame(minWidth: 560, idealWidth: 600, maxWidth: 700, minHeight: 400, idealHeight: 460, maxHeight: 600)
        }
        .defaultSize(width: 600, height: 460)
        .windowResizability(.contentSize)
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
