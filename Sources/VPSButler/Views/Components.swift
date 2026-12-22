import AppKit
import SwiftUI
import VPSButlerCore

struct VisualEffectView: NSViewRepresentable {
    var material: NSVisualEffectView.Material
    var blendingMode: NSVisualEffectView.BlendingMode = .behindWindow
    var emphasized: Bool = false

    var alpha: CGFloat = 1

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .followsWindowActiveState
        view.isEmphasized = emphasized
        view.alphaValue = alpha
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {
        view.material = material
        view.blendingMode = blendingMode
        view.state = .followsWindowActiveState
        view.isEmphasized = emphasized
        view.alphaValue = alpha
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

extension Color {
    static var butlerSecondary: Color {
        Color(nsColor: .labelColor).opacity(0.82)
    }
}

struct GlassFill: View {
    enum Role {
        case panel
        case control
    }

    var radius: CGFloat = 8
    var emphasized: Bool = false
    var role: Role = .panel

    var body: some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(fillColor)
            .background {
                if role == .panel {
                    VisualEffectView(material: .hudWindow, blendingMode: .withinWindow, alpha: 0.55)
                        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
                }
            }
            .overlay {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(Color.primary.opacity(emphasized ? 0.22 : 0.16), lineWidth: 1)
            }
    }

    private var fillColor: Color {
        if role == .control {
            return Color.primary.opacity(emphasized ? 0.06 : 0.015)
        }
        return Color(nsColor: .windowBackgroundColor).opacity(emphasized ? 0.22 : 0.12)
    }
}

struct GlassButtonStyle: ButtonStyle {
    var prominent: Bool = false
    var compact: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(compact ? .caption : .callout)
            .foregroundStyle(prominent ? Color.accentColor : Color.primary)
            .padding(.horizontal, compact ? 8 : 10)
            .padding(.vertical, compact ? 4 : 6)
            .background {
                GlassFill(radius: 7, emphasized: prominent || configuration.isPressed, role: .control)
            }
            .opacity(configuration.isPressed ? 0.82 : 1)
    }
}

struct GlassSearchField: View {
    var placeholder: String
    @Binding var text: String
    var width: CGFloat? = nil

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.caption)
                .foregroundStyle(Color.butlerSecondary)
            TextField(placeholder, text: $text)
                .textFieldStyle(.plain)
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .frame(width: width)
        .background { GlassFill(radius: 8, role: .control) }
    }
}

struct GlassSegmented<Value: Hashable>: View {
    let items: [(Value, String)]
    @Binding var selection: Value

    var body: some View {
        HStack(spacing: 2) {
            ForEach(items, id: \.0) { item in
                Button {
                    selection = item.0
                } label: {
                    Text(item.1)
                        .font(.callout)
                        .foregroundStyle(selection == item.0 ? Color.primary : Color.butlerSecondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background {
                            if selection == item.0 {
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(Color.accentColor.opacity(0.28))
                            }
                        }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background { GlassFill(radius: 8, role: .control) }
    }
}

struct GlassMenuPicker<Value: Hashable>: View {
    let items: [(Value, String)]
    @Binding var selection: Value

    var body: some View {
        Menu {
            ForEach(items, id: \.0) { item in
                Button(item.1) { selection = item.0 }
            }
        } label: {
            HStack(spacing: 6) {
                Text(items.first(where: { $0.0 == selection })?.1 ?? "")
                    .foregroundStyle(.primary)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption2)
                    .foregroundStyle(Color.butlerSecondary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background { GlassFill(radius: 8, role: .control) }
        }
        .menuStyle(.borderlessButton)
        .buttonStyle(.plain)
        .fixedSize()
    }
}

struct GlassField<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        content
            .textFieldStyle(.plain)
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .background { GlassFill(radius: 8, role: .control) }
    }
}

struct LabeledGlassField<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(Color.butlerSecondary)
            GlassField { content }
        }
    }
}

struct SheetChrome: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        schedule(view)
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {
        schedule(view)
    }

    private func schedule(_ view: NSView) {
        for delay in [0.0, 0.05, 0.2, 0.45] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                configure(view.window ?? NSApp.windows.first(where: \.isSheet))
            }
        }
    }

    private func configure(_ window: NSWindow?) {
        let target = window?.isSheet == true ? window : (NSApp.mainWindow?.attachedSheet ?? window)
        guard let target else { return }
        target.isOpaque = false
        target.backgroundColor = .clear
        target.titlebarAppearsTransparent = true
        target.titleVisibility = .hidden
        target.isMovableByWindowBackground = true
        clearOpaqueBackgrounds(target.contentView)
        styleSheetBackground(target.contentView?.superview)
    }

    private func styleSheetBackground(_ view: NSView?) {
        guard let view else { return }
        for subview in view.subviews {
            guard let effect = subview as? NSVisualEffectView else { continue }
            effect.isHidden = false
            effect.material = .hudWindow
            effect.blendingMode = .behindWindow
            effect.state = .active
            effect.isEmphasized = true
        }
    }

    private func clearOpaqueBackgrounds(_ view: NSView?) {
        guard let view else { return }
        if view is NSVisualEffectView { return }
        view.wantsLayer = true
        view.layer?.backgroundColor = NSColor.clear.cgColor
        view.subviews.forEach(clearOpaqueBackgrounds)
    }
}

extension View {
    func glassSheet() -> some View {
        self
            .buttonStyle(GlassButtonStyle())
            .background {
                ZStack {
                    VisualEffectView(material: .hudWindow, blendingMode: .behindWindow)
                    Color(nsColor: .windowBackgroundColor).opacity(0.38)
                }
                .ignoresSafeArea()
            }
            .background(SheetChrome())
            .presentationBackground(.clear)
    }
}

struct Panel<Content: View>: View {
    var padding: CGFloat = 14
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .background { GlassFill(radius: 12) }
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
                .foregroundStyle(Color.butlerSecondary)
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
        guard let days else { return Color.butlerSecondary }
        if days < 0 { return Color(nsColor: .systemRed) }
        if days <= 7 { return Color(nsColor: .systemOrange) }
        return Color.butlerSecondary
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
                .foregroundStyle(Color.butlerSecondary)
            Text(value)
                .font(.title3.weight(.semibold))
                .foregroundStyle(tint)
                .monospacedDigit()
            Text(footnote)
                .font(.caption)
                .foregroundStyle(Color.butlerSecondary)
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
                .foregroundStyle(Color.butlerSecondary)
                .multilineTextAlignment(.center)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(GlassButtonStyle(prominent: true))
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
                    .buttonStyle(GlassButtonStyle(compact: true))
            }
            HStack {
                Text(revealed ? (secret.isEmpty ? "未填写密码" : secret) : (secret.isEmpty ? "未填写密码" : "••••••••"))
                    .font(.body.monospaced())
                    .textSelection(.enabled)
                Spacer()
                Button(revealed ? "已显示" : "显示", action: onReveal)
                    .disabled(secret.isEmpty)
                    .buttonStyle(GlassButtonStyle(compact: true))
                Button("复制密码", action: onCopySecret)
                    .disabled(secret.isEmpty)
                    .buttonStyle(GlassButtonStyle(compact: true))
            }
        }
        .padding(.vertical, 4)
    }
}

extension View {
    func butlerBackground() -> some View {
        background {
            ZStack {
                VisualEffectView(material: .underWindowBackground, blendingMode: .behindWindow)
                Color(nsColor: .windowBackgroundColor).opacity(0.28)
            }
            .ignoresSafeArea()
        }
    }

    func inspectorBackground() -> some View {
        background {
            ZStack {
                VisualEffectView(material: .sidebar, blendingMode: .behindWindow)
                Color(nsColor: .windowBackgroundColor).opacity(0.22)
            }
            .ignoresSafeArea()
        }
    }
}
