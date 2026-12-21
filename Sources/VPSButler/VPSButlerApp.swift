import SwiftUI
import VPSButlerCore

@main
struct VPSButlerApp: App {
    @State private var state = AppState()

    var body: some Scene {
        WindowGroup("VPS 管家") {
            RootView()
                .environment(state)
                .frame(minWidth: 1080, minHeight: 720)
                .onAppear { state.start() }
        }
        .defaultSize(width: 1280, height: 840)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("添加服务器") { state.openNewServer() }
                    .keyboardShortcut("n", modifiers: [.command])
            }
        }

        Settings {
            SettingsView()
                .environment(state)
                .frame(width: 560, height: 640)
        }
    }
}
