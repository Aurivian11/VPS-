import AppKit
import SwiftUI
import VPSButlerCore

struct VisualEffectView: NSViewRepresentable {
    var material: NSVisualEffectView.Material
    var blendingMode: NSVisualEffectView.BlendingMode = .behindWindow
    var emphasized: Bool = false

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .followsWindowActiveState
        view.isEmphasized = emphasized
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {
        view.material = material
        view.blendingMode = blendingMode
        view.state = .followsWindowActiveState
        view.isEmphasized = emphasized
    }
}

struct WindowChrome: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async { configure(view.window) }
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {
        DispatchQueue.main.async { configure(view.window) }
    }

    private func configure(_ window: NSWindow?) {
        guard let window else { return }
        window.isOpaque = false
        window.backgroundColor = .clear
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .visible
        window.styleMask.insert(.fullSizeContentView)
        window.isMovableByWindowBackground = true
        window.toolbarStyle = .unified
        window.titlebarSeparatorStyle = .none
    }
}

struct Hairline: View {
    var body: some View {
        Rectangle()
            .fill(Color(nsColor: .separatorColor))
            .frame(height: 1)
    }
}

struct Panel<Content: View>: View {
    var padding: CGFloat = 14
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .background {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color(nsColor: .controlBackgroundColor).opacity(0.38))
                    .background {
                        VisualEffectView(material: .contentBackground, blendingMode: .withinWindow)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
            }
            .overlay {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Color(nsColor: .separatorColor).opacity(0.7), lineWidth: 1)
            }
    }
}

struct StatusBadge: View {
    let status: ServerStatus

    var body: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(color)
                .frame(width: 7, height: 7)
            Text(status.label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var color: Color {
        switch status {
        case .online: Color(nsColor: .systemGreen)
        case .maintenance: Color(nsColor: .systemOrange)
        case .idle: Color(nsColor: .tertiaryLabelColor)
        case .expired: Color(nsColor: .systemRed)
        }
    }
}

struct DueBadge: View {
    let server: ServerRecord

    var body: some View {
        let days = Domain.daysLeft(server)
        Text(Domain.dueLabel(days: days, server: server))
            .font(.caption)
            .foregroundStyle(tone(days))
    }

    private func tone(_ days: Int?) -> Color {
        guard let days else { return Color(nsColor: .secondaryLabelColor) }
        if days < 0 { return Color(nsColor: .systemRed) }
        if days <= 7 { return Color(nsColor: .systemOrange) }
        return Color(nsColor: .secondaryLabelColor)
    }
}

struct MetricTile: View {
    let title: String
    let value: String
    let footnote: String
    var tint: Color = .primary

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title3.weight(.semibold))
                .foregroundStyle(tint)
                .monospacedDigit()
            Text(footnote)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 4)
    }
}

struct EmptyState: View {
    let title: String
    let detail: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "tray")
                .font(.system(size: 28, weight: .regular))
                .foregroundStyle(.tertiary)
            Text(title)
                .font(.headline)
            Text(detail)
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(.borderedProminent)
                    .controlSize(.regular)
            }
        }
        .frame(maxWidth: 380)
        .padding(28)
    }
}

struct SecretRow: View {
    let title: String
    let username: String
    let secret: String
    let revealed: Bool
    var onReveal: () -> Void
    var onCopyUser: () -> Void
    var onCopySecret: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.subheadline.weight(.semibold))
            HStack {
                Text(username.isEmpty ? "未填写账号" : username)
                    .textSelection(.enabled)
                Spacer()
                Button("复制账号", action: onCopyUser)
                    .disabled(username.isEmpty)
                    .controlSize(.small)
            }
            HStack {
                Text(revealed ? (secret.isEmpty ? "未填写密码" : secret) : (secret.isEmpty ? "未填写密码" : "••••••••"))
                    .font(.body.monospaced())
                    .textSelection(.enabled)
                Spacer()
                Button(revealed ? "已显示" : "显示", action: onReveal)
                    .disabled(secret.isEmpty)
                    .controlSize(.small)
                Button("复制密码", action: onCopySecret)
                    .disabled(secret.isEmpty)
                    .controlSize(.small)
            }
        }
        .padding(.vertical, 4)
    }
}

extension View {
    func butlerBackground() -> some View {
        background {
            VisualEffectView(material: .underWindowBackground, blendingMode: .behindWindow)
                .ignoresSafeArea()
        }
    }

    func inspectorBackground() -> some View {
        background {
            VisualEffectView(material: .sidebar, blendingMode: .behindWindow)
                .ignoresSafeArea()
        }
    }
}
