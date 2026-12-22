import SwiftUI
import VPSButlerCore

struct ServerDetailView: View {
    @Environment(AppState.self) private var state
    let server: ServerRecord
    @State private var tab = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(server.name).font(.title2.weight(.semibold))
                        if server.isPinned { Image(systemName: "pin.fill").foregroundStyle(.orange) }
                    }
                    Text(server.purpose.isEmpty ? "未填写用途" : server.purpose)
                        .foregroundStyle(Color.butlerSecondary)
                }
                Spacer()
                StatusBadge(status: server.status)
            }
            .padding(14)

            HStack(spacing: 8) {
                Button("编辑") { state.openEditor(server) }
                Button("记录续费") {
                    state.renewalServerID = server.id
                    state.showingRenewal = true
                }
                Button(server.isPinned ? "取消置顶" : "置顶") {
                    var next = server
                    next.isPinned.toggle()
                    state.upsertServer(next)
                }
                Spacer()
            }
            .buttonStyle(GlassButtonStyle(compact: true))
            .padding(.horizontal, 14)
            .padding(.bottom, 8)

            GlassSegmented(
                items: [(0, "连接"), (1, "账单"), (2, "资料"), (3, "域名与备注")],
                selection: $tab
            )
            .padding(.horizontal, 14)
            .padding(.bottom, 8)

            Hairline()

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    switch tab {
                    case 0: connection
                    case 1: billing
                    case 2: info
                    default: domains
                    }
                }
                .padding(16)
            }
        }
        .inspectorBackground()
        .onDisappear { state.hideSecrets() }
    }

    private var connection: some View {
        VStack(alignment: .leading, spacing: 16) {
            labeled("地址", server.ipAddress.isEmpty ? "未填写" : "\(server.username)@\(server.ipAddress):\(server.sshPort)")
            labeled("地区 / 套餐", [server.region, server.plan].filter { !$0.isEmpty }.joined(separator: " · ").ifEmpty("未填写"))
            HStack(spacing: 8) {
                Button("复制 SSH 命令") {
                    do { state.copy(try Domain.sshCommand(server), label: " SSH 命令") }
                    catch { state.errorMessage = error.localizedDescription }
                }
                Button("在终端打开") { state.openSSH(server) }
            }
            .buttonStyle(GlassButtonStyle(compact: true))
            SecretRow(
                title: "SSH",
                username: server.username,
                secret: server.sshPassword,
                revealed: state.isSecretRevealed(serverID: server.id, field: "ssh"),
                onReveal: { state.revealSecret(serverID: server.id, field: "ssh") },
                onCopyUser: { state.copy(server.username, label: " SSH 账号") },
                onCopySecret: { state.copy(server.sshPassword, label: " SSH 密码") }
            )
            SecretRow(
                title: "服务商控制台",
                username: server.serverURLUsername,
                secret: server.serverURLPassword,
                revealed: state.isSecretRevealed(serverID: server.id, field: "provider"),
                onReveal: { state.revealSecret(serverID: server.id, field: "provider") },
                onCopyUser: { state.copy(server.serverURLUsername, label: "服务商账号") },
                onCopySecret: { state.copy(server.serverURLPassword, label: "服务商密码") }
            )
            if !server.serverURL.isEmpty {
                Button("打开服务商控制台") { state.openURL(server.serverURL) }
                    .buttonStyle(GlassButtonStyle(compact: true))
            }
            SecretRow(
                title: "面板",
                username: server.panelUsername,
                secret: server.panelPassword,
                revealed: state.isSecretRevealed(serverID: server.id, field: "panel"),
                onReveal: { state.revealSecret(serverID: server.id, field: "panel") },
                onCopyUser: { state.copy(server.panelUsername, label: "面板账号") },
                onCopySecret: { state.copy(server.panelPassword, label: "面板密码") }
            )
            if !server.panelURL.isEmpty {
                Button("打开面板") { state.openURL(server.panelURL) }
                    .buttonStyle(GlassButtonStyle(compact: true))
            }
            Text("密码显示约 45 秒后自动隐藏，离开页面也会清空。")
                .font(.caption)
                .foregroundStyle(Color.butlerSecondary)
        }
    }

    private var billing: some View {
        VStack(alignment: .leading, spacing: 12) {
            labeled("价格", Domain.hasPrice(server) ? "\(server.monthlyCostCurrency.rawValue) \(server.monthlyCostAmount) / \(server.monthlyCostCycle.unit)" : "未填写")
            if let monthly = Domain.monthlyCNY(server, rates: state.rates) {
                labeled("折合月付", "¥ \(Domain.money(monthly))")
            }
            labeled("到期日", server.renewalDate.isEmpty ? "未设置" : server.renewalDate)
            DueBadge(server: server)
            labeled("自动续费", server.autoRenew ? "是（仅记录，不会付款）" : "否")
            labeled("到期提醒", server.expiryReminder ? "开启" : "关闭")
            labeled("费用统计", server.excludeFromCosts ? "不计入" : "计入")
            labeled("流量 / 带宽", [server.monthlyTraffic, server.bandwidth].filter { !$0.isEmpty }.joined(separator: " · ").ifEmpty("未填写"))
            Divider()
            Text("续费历史").font(.headline)
            if server.renewalHistory.isEmpty {
                Text("还没有续费记录。").foregroundStyle(Color.butlerSecondary)
            } else {
                ForEach(server.renewalHistory.reversed()) { record in
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(record.paidOn) 支付 \(record.currency.rawValue) \(record.amount)")
                        Text("到期日 \(record.previousExpiry ?? "无") → \(record.newExpiry) · \(record.cycle.label) × \(record.periods)")
                            .font(.caption)
                            .foregroundStyle(Color.butlerSecondary)
                        if !record.note.isEmpty {
                            Text(record.note).font(.caption)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        }
    }

    private var info: some View {
        VStack(alignment: .leading, spacing: 12) {
            labeled("标签", server.tags.isEmpty ? "无" : server.tags.joined(separator: "、"))
            Text("用途记录").font(.headline)
            if server.usages.isEmpty {
                Text("还没有用途记录。").foregroundStyle(Color.butlerSecondary)
            } else {
                ForEach(server.usages) { usage in
                    VStack(alignment: .leading) {
                        Text("\(usage.date) · \(usage.kind.label) · \(usage.title)")
                        if !usage.detail.isEmpty {
                            Text(usage.detail).font(.caption).foregroundStyle(Color.butlerSecondary)
                        }
                    }
                }
            }
        }
    }

    private var domains: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("域名").font(.headline)
            if server.domains.isEmpty {
                Text("还没有域名记录。").foregroundStyle(Color.butlerSecondary)
            } else {
                ForEach(server.domains) { domain in
                    VStack(alignment: .leading) {
                        Text("\(domain.domain)  \(domain.recordType)")
                        Text(domain.target.isEmpty ? "未填写指向" : domain.target)
                            .font(.caption)
                            .foregroundStyle(Color.butlerSecondary)
                        if !domain.sslNote.isEmpty || !domain.remark.isEmpty {
                            Text([domain.sslNote, domain.remark].filter { !$0.isEmpty }.joined(separator: " · "))
                                .font(.caption)
                        }
                    }
                }
            }
            Divider()
            Text("备注").font(.headline)
            Text(server.notes.isEmpty ? "无" : server.notes)
                .textSelection(.enabled)
        }
    }

    private func labeled(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundStyle(Color.butlerSecondary)
            Text(value)
        }
    }
}

private extension String {
    func ifEmpty(_ fallback: String) -> String { isEmpty ? fallback : self }
}
