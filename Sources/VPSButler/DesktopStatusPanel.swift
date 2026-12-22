import AppKit
import SwiftUI
import VPSButlerCore

@MainActor
final class DesktopStatusPanelController {
    static let shared = DesktopStatusPanelController()

    private var panel: NSPanel?
    private var refreshTimer: Timer?

    func show() {
        if panel == nil {
            panel = makePanel()
        }
        refresh()
        panel?.orderFrontRegardless()
        if refreshTimer == nil {
            refreshTimer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
                Task { @MainActor in
                    self?.refresh()
                }
            }
        }
    }

    func refresh() {
        guard let panel else { return }
        let view = DesktopStatusView(snapshot: WidgetSnapshotStore.read())
        let hosting = NSHostingView(rootView: view)
        hosting.frame = NSRect(origin: .zero, size: panel.frame.size)
        panel.contentView = hosting
    }

    private func makePanel() -> NSPanel {
        let size = NSSize(width: 340, height: 168)
        let screen = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1280, height: 800)
        let origin = NSPoint(x: screen.minX + 28, y: screen.maxY - size.height - 28)
        let panel = NSPanel(
            contentRect: NSRect(origin: origin, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        panel.isMovableByWindowBackground = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        return panel
    }
}

struct DesktopStatusView: View {
    let snapshot: WidgetSnapshot?

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            if let snapshot {
                if snapshot.locked {
                    Text("VPS 管家")
                        .font(.headline)
                    Text("已开启锁定，桌面不显示服务器资料。")
                        .font(.caption)
                        .foregroundStyle(Color.butlerSecondary)
                } else {
                    HStack {
                        Text("VPS 管家")
                            .font(.headline)
                        Spacer()
                        Text("\(snapshot.serverCount) 台")
                            .font(.caption)
                            .foregroundStyle(Color.butlerSecondary)
                    }
                    Text("本月 ¥ \(Domain.money(snapshot.monthlyCNY))")
                        .font(.title2.weight(.semibold))
                        .monospacedDigit()
                    if snapshot.dueSoon.isEmpty {
                        Text("没有已设置到期日的服务器。")
                            .font(.caption)
                            .foregroundStyle(Color.butlerSecondary)
                    } else {
                        ForEach(snapshot.dueSoon.prefix(3)) { item in
                            HStack {
                                Text(item.name)
                                    .lineLimit(1)
                                Spacer()
                                Text(dueText(item))
                                    .foregroundStyle(dueColor(item))
                                    .monospacedDigit()
                            }
                            .font(.caption)
                        }
                    }
                }
            } else {
                Text("VPS 管家")
                    .font(.headline)
                Text("打开应用后会同步到期和开销。")
                    .font(.caption)
                    .foregroundStyle(Color.butlerSecondary)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background {
            ZStack {
                VisualEffectView(material: .hudWindow, blendingMode: .behindWindow)
                Color(nsColor: .windowBackgroundColor).opacity(0.34)
            }
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.12), lineWidth: 1)
        }
    }

    private func dueText(_ item: WidgetDueItem) -> String {
        let days = Domain.parseDate(item.renewalDate).map { Domain.daysUntil($0) }
        return Domain.dueLabel(days: days, server: ServerRecord(name: item.name, renewalDate: item.renewalDate))
    }

    private func dueColor(_ item: WidgetDueItem) -> Color {
        guard let date = Domain.parseDate(item.renewalDate) else { return Color.butlerSecondary }
        let days = Domain.daysUntil(date)
        if days < 0 { return Color(nsColor: .systemRed) }
        if days <= 7 { return Color(nsColor: .systemOrange) }
        return Color.butlerSecondary
    }
}
