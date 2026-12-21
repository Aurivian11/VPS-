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
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(Domain.greeting())
                        .font(.largeTitle.weight(.semibold))
                    Text("本机资料库共 \(servers.count) 台服务器，费用按参考汇率折合人民币。")
                        .foregroundStyle(.secondary)
                }

                if servers.isEmpty {
                    EmptyState(
                        title: "还没有服务器",
                        detail: "添加第一台机器，或先载入示例数据查看总览、费用和到期提醒。",
                        actionTitle: "载入示例数据",
                        action: { state.loadSampleData() }
                    )
                    .frame(maxWidth: .infinity)
                } else {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 14) {
                        MetricTile(title: "每月开销", value: "¥ \(Domain.money(costs.monthlyTotal))", footnote: "计入 \(costs.includedCount) 台")
                        MetricTile(title: "每年开销", value: "¥ \(Domain.money(costs.yearlyTotal))", footnote: "外币 \(costs.foreignCurrencyCount) 台", tint: .indigo)
                        MetricTile(title: "30 天内到期", value: "\(dueSoon.filter { $0.1 >= 0 }.count)", footnote: "已过期 \(dueSoon.filter { $0.1 < 0 }.count) 台", tint: .orange)
                        MetricTile(title: "运行中", value: "\(counts[.online] ?? 0)", footnote: "维护 \(counts[.maintenance] ?? 0) · 闲置 \(counts[.idle] ?? 0)", tint: .green)
                    }

                    GlassCard {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("状态分布").font(.headline)
                            HStack(spacing: 16) {
                                ForEach(ServerStatus.allCases, id: \.self) { status in
                                    VStack(alignment: .leading) {
                                        Text("\(counts[status] ?? 0)").font(.title3.weight(.semibold))
                                        Text(status.label).foregroundStyle(.secondary)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                }
                            }
                        }
                    }

                    HStack(alignment: .top, spacing: 14) {
                        GlassCard {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("近期续费").font(.headline)
                                if dueSoon.isEmpty {
                                    Text("30 天内没有到期机器。").foregroundStyle(.secondary)
                                } else {
                                    ForEach(dueSoon.prefix(8), id: \.0.id) { server, _ in
                                        Button {
                                            state.selectedSidebar = .servers
                                            state.selectedServerID = server.id
                                        } label: {
                                            HStack {
                                                VStack(alignment: .leading) {
                                                    Text(server.name).font(.body.weight(.medium))
                                                    Text(server.provider.isEmpty ? "未填写服务商" : server.provider)
                                                        .font(.caption)
                                                        .foregroundStyle(.secondary)
                                                }
                                                Spacer()
                                                DueBadge(server: server)
                                            }
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }

                        GlassCard {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("最近续费记录").font(.headline)
                                if recentRenewals.isEmpty {
                                    Text("还没有续费记录。").foregroundStyle(.secondary)
                                } else {
                                    ForEach(recentRenewals.prefix(8), id: \.1.id) { server, record in
                                        HStack {
                                            VStack(alignment: .leading) {
                                                Text(server.name)
                                                Text("\(record.paidOn) · \(record.currency.rawValue) \(record.amount)")
                                                    .font(.caption)
                                                    .foregroundStyle(.secondary)
                                            }
                                            Spacer()
                                            Text(record.newExpiry).foregroundStyle(.secondary)
                                        }
                                    }
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
            }
            .padding(20)
        }
    }
}
