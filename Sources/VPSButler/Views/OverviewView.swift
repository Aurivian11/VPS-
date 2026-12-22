import SwiftUI
import VPSButlerCore

struct OverviewView: View {
    @Environment(AppState.self) private var state

    var body: some View {
        let servers = state.servers.filter { Domain.matchesQuery($0, query: state.searchText) }
        let costs = Domain.calculateCosts(servers, rates: state.rates)
        let counts = Domain.statusCounts(servers)
        let dueSoon = servers.compactMap { server -> (ServerRecord, Int)? in
            guard let days = Domain.daysLeft(server), days <= 30 else { return nil }
            return (server, days)
        }.sorted { $0.1 < $1.1 }
        let recentRenewals = servers.flatMap { server in
            server.renewalHistory.map { (server, $0) }
        }.sorted { $0.1.createdAt > $1.1.createdAt }

        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if servers.isEmpty {
                    EmptyState(
                        title: "还没有服务器",
                        detail: "添加第一台机器，或先载入示例数据查看总览、费用和到期提醒。",
                        actionTitle: "载入示例数据",
                        action: { state.loadSampleData() }
                    )
                    .frame(maxWidth: .infinity, minHeight: 360)
                } else {
                    Panel {
                        HStack(spacing: 0) {
                            MetricTile(title: "每月开销", value: "¥ \(Domain.money(costs.monthlyTotal))", footnote: "计入 \(costs.includedCount) 台")
                            Divider().frame(height: 52)
                            MetricTile(title: "每年开销", value: "¥ \(Domain.money(costs.yearlyTotal))", footnote: "外币 \(costs.foreignCurrencyCount) 台")
                            Divider().frame(height: 52)
                            MetricTile(title: "30 天内到期", value: "\(dueSoon.filter { $0.1 >= 0 }.count)", footnote: "已过期 \(dueSoon.filter { $0.1 < 0 }.count) 台")
                            Divider().frame(height: 52)
                            MetricTile(title: "运行中", value: "\(counts[.online] ?? 0)", footnote: "维护 \(counts[.maintenance] ?? 0) · 闲置 \(counts[.idle] ?? 0)")
                        }
                    }

                    Panel {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("状态")
                                .font(.subheadline.weight(.semibold))
                            HStack(spacing: 18) {
                                ForEach(ServerStatus.allCases, id: \.self) { status in
                                    HStack(spacing: 6) {
                                        StatusBadge(status: status)
                                        Text("\(counts[status] ?? 0)")
                                            .font(.body.monospacedDigit())
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                }
                            }
                        }
                    }

                    HStack(alignment: .top, spacing: 12) {
                        Panel {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("近期到期")
                                    .font(.subheadline.weight(.semibold))
                                if dueSoon.isEmpty {
                                    Text("30 天内没有到期机器。")
                                        .foregroundStyle(Color.butlerSecondary)
                                } else {
                                    ForEach(dueSoon.prefix(8), id: \.0.id) { server, _ in
                                        Button {
                                            state.selectedSidebar = .servers
                                            state.selectedServerID = server.id
                                        } label: {
                                            HStack {
                                                VStack(alignment: .leading, spacing: 2) {
                                                    Text(server.name)
                                                    Text(server.provider.isEmpty ? "未填写服务商" : server.provider)
                                                        .font(.caption)
                                                        .foregroundStyle(Color.butlerSecondary)
                                                }
                                                Spacer()
                                                DueBadge(server: server)
                                            }
                                            .contentShape(Rectangle())
                                        }
                                        .buttonStyle(.plain)
                                        if server.id != dueSoon.prefix(8).last?.0.id {
                                            Hairline()
                                        }
                                    }
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }

                        Panel {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("最近续费")
                                    .font(.subheadline.weight(.semibold))
                                if recentRenewals.isEmpty {
                                    Text("还没有续费记录。")
                                        .foregroundStyle(Color.butlerSecondary)
                                } else {
                                    ForEach(recentRenewals.prefix(8), id: \.1.id) { server, record in
                                        HStack {
                                            VStack(alignment: .leading, spacing: 2) {
                                                Text(server.name)
                                                Text("\(record.paidOn) · \(record.currency.rawValue) \(record.amount)")
                                                    .font(.caption)
                                                    .foregroundStyle(Color.butlerSecondary)
                                            }
                                            Spacer()
                                            Text(record.newExpiry)
                                                .foregroundStyle(Color.butlerSecondary)
                                                .monospacedDigit()
                                        }
                                    }
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
            }
            .padding(16)
        }
    }
}
