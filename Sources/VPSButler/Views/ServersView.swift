import SwiftUI
import VPSButlerCore

struct ServersView: View {
    @Environment(AppState.self) private var state
    @AppStorage("servers.viewMode") private var viewModeRaw = ServerViewMode.list.rawValue

    private var viewMode: Binding<ServerViewMode> {
        Binding(
            get: { ServerViewMode(rawValue: viewModeRaw) ?? .list },
            set: { viewModeRaw = $0.rawValue }
        )
    }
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
                Hairline()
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
                            .padding(12)
                    }
                }
                if selecting {
                    Hairline()
                    batchBar
                }
            }
            .frame(minWidth: 520)

            if let id = state.selectedServerID, let server = state.servers.first(where: { $0.id == id }) {
                ServerDetailView(server: server)
                    .frame(minWidth: 340, idealWidth: 400)
            } else {
                EmptyState(title: "选择一台服务器", detail: "右侧会显示连接、账单、域名和备注。")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .inspectorBackground()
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
        HStack(spacing: 10) {
            Picker("视图", selection: viewMode) {
                ForEach(ServerViewMode.allCases, id: \.self) { mode in
                    Text(mode.label).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .frame(width: 220)

            Picker("排序", selection: $sortMode) {
                ForEach(ServerSort.allCases, id: \.self) { mode in
                    Text(mode.label).tag(mode)
                }
            }
            .labelsHidden()
            .frame(width: 120)

            Spacer()
            Button(selecting ? "完成" : "多选") {
                selecting.toggle()
                if !selecting { selected.removeAll() }
            }
            .controlSize(.small)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    @ViewBuilder
    private func content(_ servers: [ServerRecord]) -> some View {
        switch viewMode.wrappedValue {
        case .cards:
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 10)], spacing: 10) {
                ForEach(servers) { server in
                    serverCard(server)
                }
            }
        case .list:
            VStack(spacing: 0) {
                ForEach(servers) { server in
                    serverRow(server)
                    if server.id != servers.last?.id { Hairline() }
                }
            }
            .background {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color(nsColor: .controlBackgroundColor).opacity(0.38))
            }
            .overlay {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Color(nsColor: .separatorColor).opacity(0.7), lineWidth: 1)
            }
        case .provider:
            VStack(alignment: .leading, spacing: 14) {
                ForEach(Domain.providerGroups(servers), id: \.name) { group in
                    VStack(alignment: .leading, spacing: 6) {
                        Text("\(group.name)  \(group.servers.count)")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 4)
                        VStack(spacing: 0) {
                            ForEach(group.servers) { server in
                                serverRow(server)
                                if server.id != group.servers.last?.id { Hairline() }
                            }
                        }
                        .background {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(Color(nsColor: .controlBackgroundColor).opacity(0.38))
                        }
                        .overlay {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(Color(nsColor: .separatorColor).opacity(0.7), lineWidth: 1)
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
            Panel(padding: 12) {
                VStack(alignment: .leading, spacing: 7) {
                    HStack {
                        if selecting {
                            Image(systemName: selected.contains(server.id) ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(.secondary)
                        }
                        Text(server.name).font(.headline)
                        if server.isPinned {
                            Image(systemName: "pin.fill")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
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
            .overlay {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(state.selectedServerID == server.id ? Color.accentColor.opacity(0.8) : .clear, lineWidth: 1.5)
            }
        }
        .buttonStyle(.plain)
    }

    private func serverRow(_ server: ServerRecord) -> some View {
        Button {
            tap(server)
        } label: {
            HStack(spacing: 10) {
                if selecting {
                    Image(systemName: selected.contains(server.id) ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(.secondary)
                }
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(server.name)
                        if server.isPinned {
                            Image(systemName: "pin.fill")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Text("\(server.provider.isEmpty ? "未填写服务商" : server.provider) · \(server.ipAddress.isEmpty ? "无地址" : server.ipAddress)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                StatusBadge(status: server.status)
                DueBadge(server: server)
                    .frame(width: 92, alignment: .trailing)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(state.selectedServerID == server.id ? Color.accentColor.opacity(0.14) : Color.clear)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var batchBar: some View {
        HStack {
            Text("已选 \(selected.count) 台")
                .foregroundStyle(.secondary)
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
        .controlSize(.small)
        .padding(10)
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
