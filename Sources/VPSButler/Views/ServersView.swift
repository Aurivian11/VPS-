import SwiftUI
import VPSButlerCore

struct ServersView: View {
    @Environment(AppState.self) private var state
    @State private var viewMode: ServerViewMode = .cards
    @State private var sortMode: ServerSort = .smart
    @State private var selecting = false
    @State private var selected: Set<UUID> = []
    @State private var confirmDelete = false

    var body: some View {
        let servers = Domain.sortServers(
            state.servers.filter { Domain.matchesQuery($0, query: state.searchText) },
            mode: sortMode,
            rates: state.rates
        )

        HSplitView {
            VStack(spacing: 0) {
                controls
                Divider()
                if servers.isEmpty {
                    EmptyState(
                        title: "没有匹配的服务器",
                        detail: "调整搜索条件，或添加一台新机器。",
                        actionTitle: "添加服务器",
                        action: { state.openNewServer() }
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView {
                        content(servers)
                            .padding(16)
                    }
                }
                if selecting {
                    batchBar
                }
            }
            .frame(minWidth: 520)

            if let id = state.selectedServerID, let server = state.servers.first(where: { $0.id == id }) {
                ServerDetailView(server: server)
                    .frame(minWidth: 360, idealWidth: 420)
            } else {
                EmptyState(title: "选择一台服务器", detail: "右侧会显示连接、账单、域名和备注。")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .alert("删除所选服务器？", isPresented: $confirmDelete) {
            Button("删除", role: .destructive) {
                state.deleteServers(selected)
                selected.removeAll()
                selecting = false
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("将删除 \(selected.count) 台服务器及其续费记录。")
        }
    }

    private var controls: some View {
        HStack {
            Picker("视图", selection: $viewMode) {
                ForEach(ServerViewMode.allCases, id: \.self) { mode in
                    Text(mode.label).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .frame(width: 240)

            Picker("排序", selection: $sortMode) {
                ForEach(ServerSort.allCases, id: \.self) { mode in
                    Text(mode.label).tag(mode)
                }
            }
            .frame(width: 140)

            Spacer()
            Button(selecting ? "完成多选" : "多选") {
                selecting.toggle()
                if !selecting { selected.removeAll() }
            }
        }
        .padding(12)
    }

    @ViewBuilder
    private func content(_ servers: [ServerRecord]) -> some View {
        switch viewMode {
        case .cards:
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 230), spacing: 12)], spacing: 12) {
                ForEach(servers) { server in
                    serverCard(server)
                }
            }
        case .list:
            VStack(spacing: 8) {
                ForEach(servers) { server in
                    serverRow(server)
                }
            }
        case .provider:
            VStack(alignment: .leading, spacing: 16) {
                ForEach(Domain.providerGroups(servers), id: \.name) { group in
                    VStack(alignment: .leading, spacing: 8) {
                        Text("\(group.name) · \(group.servers.count)")
                            .font(.headline)
                        ForEach(group.servers) { server in
                            serverRow(server)
                        }
                    }
                }
            }
        }
    }

    private func serverCard(_ server: ServerRecord) -> some View {
        Button {
            tap(server)
        } label: {
            GlassCard {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        if selecting {
                            Image(systemName: selected.contains(server.id) ? "checkmark.circle.fill" : "circle")
                        }
                        Text(server.name).font(.headline)
                        if server.isPinned { Image(systemName: "pin.fill").foregroundStyle(.orange) }
                        Spacer()
                        StatusBadge(status: server.status)
                    }
                    Text(server.ipAddress.isEmpty ? "未填写地址" : server.ipAddress)
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                    HStack {
                        Text(server.provider.isEmpty ? "未填写服务商" : server.provider)
                        Spacer()
                        DueBadge(server: server)
                    }
                    .font(.caption)
                    if Domain.hasPrice(server) {
                        Text("\(server.monthlyCostCurrency.rawValue) \(server.monthlyCostAmount) / \(server.monthlyCostCycle.unit)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .overlay(
                RoundedRectangle(cornerRadius: 18)
                    .strokeBorder(state.selectedServerID == server.id ? Color.accentColor : .clear, lineWidth: 2)
            )
        }
        .buttonStyle(.plain)
    }

    private func serverRow(_ server: ServerRecord) -> some View {
        Button {
            tap(server)
        } label: {
            HStack {
                if selecting {
                    Image(systemName: selected.contains(server.id) ? "checkmark.circle.fill" : "circle")
                }
                VStack(alignment: .leading) {
                    HStack {
                        Text(server.name).font(.body.weight(.medium))
                        if server.isPinned { Image(systemName: "pin.fill").foregroundStyle(.orange).font(.caption) }
                    }
                    Text("\(server.provider.isEmpty ? "未填写服务商" : server.provider) · \(server.ipAddress.isEmpty ? "无地址" : server.ipAddress)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                StatusBadge(status: server.status)
                DueBadge(server: server)
            }
            .padding(12)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var batchBar: some View {
        HStack {
            Text("已选 \(selected.count) 台")
            Spacer()
            Menu("改状态") {
                ForEach(ServerStatus.allCases, id: \.self) { status in
                    Button(status.label) {
                        state.batchUpdate(ids: selected) { $0.status = status }
                    }
                }
            }
            Button("开启提醒") { state.batchUpdate(ids: selected) { $0.expiryReminder = true } }
            Button("关闭提醒") { state.batchUpdate(ids: selected) { $0.expiryReminder = false } }
            Button("计入费用") { state.batchUpdate(ids: selected) { $0.excludeFromCosts = false } }
            Button("排除费用") { state.batchUpdate(ids: selected) { $0.excludeFromCosts = true } }
            Button("删除", role: .destructive) { confirmDelete = true }
                .disabled(selected.isEmpty)
        }
        .padding(12)
        .background(.bar)
    }

    private func tap(_ server: ServerRecord) {
        if selecting {
            if selected.contains(server.id) { selected.remove(server.id) }
            else { selected.insert(server.id) }
        } else {
            state.selectedServerID = server.id
            state.hideSecrets()
        }
    }
}
