import SwiftUI
import VPSButlerCore

struct RenewalsView: View {
    @Environment(AppState.self) private var state

    var body: some View {
        let rows = state.servers
            .filter { Domain.matchesQuery($0, query: state.searchText) }
            .flatMap { server in server.renewalHistory.map { (server, $0) } }
            .sorted { $0.1.createdAt > $1.1.createdAt }
        let upcoming = Domain.sortServers(
            state.servers.filter { Domain.matchesQuery($0, query: state.searchText) },
            mode: .due,
            rates: state.rates
        )

        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Panel {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("到期一览").font(.headline)
                        if upcoming.isEmpty {
                            Text("还没有服务器。").foregroundStyle(Color.butlerSecondary)
                        } else {
                            ForEach(upcoming) { server in
                                HStack {
                                    VStack(alignment: .leading) {
                                        Text(server.name)
                                        Text(server.renewalDate.isEmpty ? "未设置到期日" : server.renewalDate)
                                            .font(.caption)
                                            .foregroundStyle(Color.butlerSecondary)
                                    }
                                    Spacer()
                                    DueBadge(server: server)
                                    Button("记录续费") {
                                        state.renewalServerID = server.id
                                        state.showingRenewal = true
                                    }
                                    .buttonStyle(GlassButtonStyle(compact: true))
                                }
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                Panel {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("续费历史").font(.headline)
                        if rows.isEmpty {
                            Text("还没有续费记录。记录后会自动顺延到期日。")
                                .foregroundStyle(Color.butlerSecondary)
                        } else {
                            ForEach(rows, id: \.1.id) { server, record in
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text(server.name).font(.body.weight(.medium))
                                        Spacer()
                                        Text("\(record.currency.rawValue) \(record.amount)")
                                    }
                                    Text("\(record.paidOn) · \(record.cycle.label) × \(record.periods) · \(record.previousExpiry ?? "无") → \(record.newExpiry)")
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
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(16)
        }
    }
}
