import AppKit
import SwiftUI
import VPSButlerCore

@main
struct VPSButlerApp: App {
    @State private var state = AppState()

    var body: some Scene {
        WindowGroup("VPS 管家") {
            RootView()
                .environment(state)
                .frame(minWidth: 980, minHeight: 620)
                .onAppear {
                    state.start()
                    fitMainWindow()
                }
        }
        .defaultSize(width: 1180, height: 700)
        .windowResizability(.contentMinSize)
        .windowToolbarStyle(.unified)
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

    private func fitMainWindow() {
        DispatchQueue.main.async {
            guard let window = NSApplication.shared.windows.first(where: { $0.isVisible }) ?? NSApplication.shared.windows.first,
                  let screen = window.screen ?? NSScreen.main else { return }
            let visible = screen.visibleFrame.insetBy(dx: 24, dy: 24)
            var frame = window.frame
            frame.size.width = min(max(frame.size.width, 980), visible.width)
            frame.size.height = min(max(frame.size.height, 620), visible.height)
            frame.origin.x = visible.midX - frame.size.width / 2
            frame.origin.y = visible.midY - frame.size.height / 2
            window.setFrame(frame, display: true)
        }
    }
}
