import SwiftUI
import VPSButlerCore

struct CostsView: View {
    @Environment(AppState.self) private var state
    @State private var groupName = ""
    @State private var editingGroup: CostGroup?

    var body: some View {
        let servers = state.servers.filter { Domain.matchesQuery($0, query: state.searchText) }
        let summary = Domain.calculateCosts(servers, rates: state.rates)
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Panel {
                    HStack(spacing: 0) {
                        MetricTile(title: "折合月付", value: "¥ \(Domain.money(summary.monthlyTotal))", footnote: "计入 \(summary.includedCount) 台")
                        Divider().frame(height: 52)
                        MetricTile(title: "折合年付", value: "¥ \(Domain.money(summary.yearlyTotal))", footnote: "单期合计 ¥ \(Domain.money(summary.recordedTotal))")
                        Divider().frame(height: 52)
                        MetricTile(title: "未计入", value: "\(summary.excludedCount)", footnote: "手动排除 \(servers.filter(\.excludeFromCosts).count) 台")
                    }
                }

                Panel {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("按服务商折合月付").font(.headline)
                        ForEach(Domain.providerGroups(servers), id: \.name) { group in
                            let cost = Domain.calculateCosts(group.servers, rates: state.rates)
                            HStack {
                                Text(group.name)
                                Spacer()
                                Text("¥ \(Domain.money(cost.monthlyTotal))")
                                    .foregroundStyle(Color.butlerSecondary)
                            }
                        }
                    }
                }

                Panel {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("参与统计的服务器").font(.headline)
                        ForEach(servers) { server in
                            Toggle(isOn: Binding(
                                get: { !server.excludeFromCosts },
                                set: { included in
                                    var next = server
                                    next.excludeFromCosts = !included
                                    state.upsertServer(next)
                                }
                            )) {
                                HStack {
                                    Text(server.name)
                                    Spacer()
                                    if let monthly = Domain.monthlyCNY(server, rates: state.rates) {
                                        Text("¥ \(Domain.money(monthly))/月").foregroundStyle(Color.butlerSecondary)
                                    } else {
                                        Text("无有效价格").foregroundStyle(Color.butlerSecondary)
                                    }
                                }
                            }
                        }
                    }
                }

                Panel {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("自定义组合").font(.headline)
                        Text("组合按所选机器单独计算，不受上方“参与统计”开关影响。")
                            .font(.caption)
                            .foregroundStyle(Color.butlerSecondary)
                        HStack {
                            LabeledGlassField(title: "组合名称") { TextField("组合名称", text: $groupName) }
                            Button("新建组合") {
                                let name = groupName.trimmingCharacters(in: .whitespacesAndNewlines)
                                guard !name.isEmpty else { return }
                                state.upsertCostGroup(CostGroup(name: name, serverIds: servers.map(\.id)))
                                groupName = ""
                            }
                            .buttonStyle(GlassButtonStyle(prominent: true))
                        }
                        ForEach(state.vault.costGroups) { group in
                            let cost = Domain.calculateCustomMonthly(state.servers, serverIds: group.serverIds, rates: state.rates)
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Text(group.name).font(.body.weight(.medium))
                                    Spacer()
                                    Text("¥ \(Domain.money(cost.monthlyTotal))/月")
                                    Button("编辑") { editingGroup = group }
                                        .buttonStyle(GlassButtonStyle(compact: true))
                                    Button("删除", role: .destructive) { state.deleteCostGroup(group.id) }
                                        .buttonStyle(GlassButtonStyle(compact: true))
                                }
                                Text("已选 \(group.serverIds.count) 台，计入 \(cost.includedCount) 台")
                                    .font(.caption)
                                    .foregroundStyle(Color.butlerSecondary)
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }

                Panel {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("参考汇率（1 外币 = 多少人民币）").font(.headline)
                        Text("仅用于预算估算，不会发起付款。")
                            .font(.caption)
                            .foregroundStyle(Color.butlerSecondary)
                        ForEach(CurrencyCode.allCases, id: \.self) { currency in
                            HStack {
                                Text("\(currency.rawValue) \(currency.label)")
                                Spacer()
                                GlassField {
                                    TextField(
                                        "汇率",
                                        value: Binding(
                                            get: { state.rates[currency.rawValue] ?? Domain.defaultRates[currency.rawValue] ?? 1 },
                                            set: { value in
                                                state.updateSettings { $0.rates[currency.rawValue] = value }
                                            }
                                        ),
                                        format: .number
                                    )
                                }
                                .frame(width: 120)
                                .disabled(currency == .CNY)
                            }
                        }
                    }
                }
            }
            .padding(16)
        }
        .sheet(item: $editingGroup) { group in
            CostGroupEditor(group: group)
                .environment(state)
                .frame(width: 420, height: 480)
                .glassSheet()
        }
    }
}

struct CostGroupEditor: View {
    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss
    @State var group: CostGroup

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("编辑组合").font(.title2.weight(.semibold))
            LabeledGlassField(title: "名称") { TextField("名称", text: $group.name) }
            List(state.servers) { server in
                Toggle(server.name, isOn: Binding(
                    get: { group.serverIds.contains(server.id) },
                    set: { on in
                        if on { if !group.serverIds.contains(server.id) { group.serverIds.append(server.id) } }
                        else { group.serverIds.removeAll { $0 == server.id } }
                    }
                ))
            }
            HStack {
                Spacer()
                Button("取消") { dismiss() }
                Button("保存") {
                    state.upsertCostGroup(group)
                    dismiss()
                }
                .buttonStyle(GlassButtonStyle(prominent: true))
            }
        }
        .padding(20)
    }
}
