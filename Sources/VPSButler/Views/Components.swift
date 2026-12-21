import SwiftUI
import VPSButlerCore

struct GlassCard<Content: View>: View {
    var padding: CGFloat = 16
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(.white.opacity(0.18), lineWidth: 1)
            )
    }
}

struct StatusBadge: View {
    let status: ServerStatus

    var body: some View {
        Text(status.label)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(color.opacity(0.16), in: Capsule())
            .foregroundStyle(color)
    }

    private var color: Color {
        switch status {
        case .online: .green
        case .maintenance: .orange
        case .idle: .secondary
        case .expired: .red
        }
    }
}

struct DueBadge: View {
    let server: ServerRecord

    var body: some View {
        let days = Domain.daysLeft(server)
        Text(Domain.dueLabel(days: days, server: server))
            .font(.caption.weight(.medium))
            .foregroundStyle(tone(days))
    }

    private func tone(_ days: Int?) -> Color {
        guard let days else { return .secondary }
        if days < 0 { return .red }
        if days <= 7 { return .orange }
        if days <= 30 { return .yellow }
        return .secondary
    }
}

struct MetricTile: View {
    let title: String
    let value: String
    let footnote: String
    var tint: Color = .accentColor

    var body: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 8) {
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(tint)
                Text(footnote)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct EmptyState: View {
    let title: String
    let detail: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "tray")
                .font(.system(size: 36))
                .foregroundStyle(.secondary)
            Text(title).font(.title3.weight(.semibold))
            Text(detail)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(.borderedProminent)
            }
        }
        .frame(maxWidth: 420)
        .padding(32)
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
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.headline)
            HStack {
                Text(username.isEmpty ? "未填写账号" : username)
                    .textSelection(.enabled)
                Spacer()
                Button("复制账号", action: onCopyUser)
                    .disabled(username.isEmpty)
            }
            HStack {
                Text(revealed ? (secret.isEmpty ? "未填写密码" : secret) : (secret.isEmpty ? "未填写密码" : "••••••••"))
                    .font(.body.monospaced())
                    .textSelection(.enabled)
                Spacer()
                Button(revealed ? "已显示" : "显示", action: onReveal)
                    .disabled(secret.isEmpty)
                Button("复制密码", action: onCopySecret)
                    .disabled(secret.isEmpty)
            }
        }
    }
}

extension View {
    func butlerBackground() -> some View {
        background(
            LinearGradient(
                colors: [
                    Color(nsColor: .windowBackgroundColor),
                    Color.accentColor.opacity(0.08),
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
    }
}
