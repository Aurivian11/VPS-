import SwiftUI
import VPSButlerCore

struct ServerEditorView: View {
    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss
    @State private var tab = 0
    @State private var tagsText = ""
    @State private var confirmClose = false

    var body: some View {
        @Bindable var state = state
        VStack(spacing: 0) {
            HStack {
                Text(state.editorOriginal?.name.isEmpty == false ? "编辑服务器" : "添加服务器")
                    .font(.title2.weight(.semibold))
                Spacer()
                Button("取消") { attemptClose() }
                Button("保存") { state.saveEditor() }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
            }
            .padding(16)

            Picker("编辑分区", selection: $tab) {
                Text("连接").tag(0)
                Text("账单").tag(1)
                Text("资料").tag(2)
                Text("域名与备注").tag(3)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 16)

            if state.editorDraft != nil {
                Form {
                    switch tab {
                    case 0: connectionFields
                    case 1: billingFields
                    case 2: infoFields
                    default: domainFields
                    }
                }
                .formStyle(.grouped)
            }
        }
        .onAppear {
            tagsText = state.editorDraft?.tags.joined(separator: "，") ?? ""
        }
        .alert("放弃未保存的修改？", isPresented: $confirmClose) {
            Button("放弃", role: .destructive) {
                state.showingEditor = false
                dismiss()
            }
            Button("继续编辑", role: .cancel) {}
        }
    }

    @ViewBuilder
    private var connectionFields: some View {
        @Bindable var state = state
        if state.editorDraft != nil {
            TextField("名称", text: binding(\.name))
            TextField("服务商", text: binding(\.provider))
            TextField("IP 或主机", text: binding(\.ipAddress))
            TextField("SSH 端口", text: binding(\.sshPort))
            TextField("SSH 用户", text: binding(\.username))
            SecureField("SSH 密码", text: binding(\.sshPassword))
            Picker("状态", selection: binding(\.status)) {
                ForEach(ServerStatus.allCases, id: \.self) { Text($0.label).tag($0) }
            }
            TextField("地区", text: binding(\.region))
            TextField("套餐", text: binding(\.plan))
            TextField("服务商网址", text: binding(\.serverURL))
            TextField("服务商账号", text: binding(\.serverURLUsername))
            SecureField("服务商密码", text: binding(\.serverURLPassword))
            TextField("面板网址", text: binding(\.panelURL))
            TextField("面板账号", text: binding(\.panelUsername))
            SecureField("面板密码", text: binding(\.panelPassword))
            Toggle("置顶", isOn: binding(\.isPinned))
        }
    }

    @ViewBuilder
    private var billingFields: some View {
        TextField("账单金额", text: binding(\.monthlyCostAmount))
        Picker("币种", selection: binding(\.monthlyCostCurrency)) {
            ForEach(CurrencyCode.allCases, id: \.self) { Text("\($0.rawValue) \($0.label)").tag($0) }
        }
        Picker("周期", selection: binding(\.monthlyCostCycle)) {
            ForEach(BillingCycle.allCases, id: \.self) { Text($0.label).tag($0) }
        }
        TextField("到期日 YYYY-MM-DD", text: binding(\.renewalDate))
        Toggle("自动续费（仅记录）", isOn: binding(\.autoRenew))
        Toggle("到期提醒", isOn: binding(\.expiryReminder))
        Toggle("不计入费用统计", isOn: binding(\.excludeFromCosts))
        TextField("月流量", text: binding(\.monthlyTraffic))
        TextField("带宽", text: binding(\.bandwidth))
    }

    @ViewBuilder
    private var infoFields: some View {
        TextField("用途", text: binding(\.purpose), axis: .vertical)
        TextField("标签，用逗号分隔", text: $tagsText)
            .onChange(of: tagsText) { _, value in
                state.editorDraft?.tags = Domain.tags(from: value)
            }
        if let usages = state.editorDraft?.usages {
            ForEach(usages) { usage in
                VStack(alignment: .leading) {
                    TextField("用途标题", text: usageBinding(usage.id, \.title))
                    TextField("日期", text: usageBinding(usage.id, \.date))
                    Picker("类型", selection: usageBinding(usage.id, \.kind)) {
                        ForEach(UsageKind.allCases, id: \.self) { Text($0.label).tag($0) }
                    }
                    TextField("详情", text: usageBinding(usage.id, \.detail), axis: .vertical)
                    Button("删除这条用途", role: .destructive) {
                        state.editorDraft?.usages.removeAll { $0.id == usage.id }
                    }
                }
            }
        }
        Button("添加用途记录") {
            state.editorDraft?.usages.append(UsageRecord(title: "新用途"))
        }
    }

    @ViewBuilder
    private var domainFields: some View {
        if let domains = state.editorDraft?.domains {
            ForEach(domains) { domain in
                VStack(alignment: .leading) {
                    TextField("域名", text: domainBinding(domain.id, \.domain))
                    TextField("记录类型", text: domainBinding(domain.id, \.recordType))
                    TextField("指向", text: domainBinding(domain.id, \.target))
                    TextField("证书备注", text: domainBinding(domain.id, \.sslNote))
                    TextField("备注", text: domainBinding(domain.id, \.remark))
                    Button("删除域名", role: .destructive) {
                        state.editorDraft?.domains.removeAll { $0.id == domain.id }
                    }
                }
            }
        }
        Button("添加域名") {
            state.editorDraft?.domains.append(DomainRecord())
        }
        TextField("备注", text: binding(\.notes), axis: .vertical)
            .lineLimit(4...10)
    }

    private func binding<T>(_ keyPath: WritableKeyPath<ServerRecord, T>) -> Binding<T> {
        Binding(
            get: { state.editorDraft![keyPath: keyPath] },
            set: { state.editorDraft![keyPath: keyPath] = $0 }
        )
    }

    private func usageBinding<T>(_ id: UUID, _ keyPath: WritableKeyPath<UsageRecord, T>) -> Binding<T> {
        Binding(
            get: { state.editorDraft?.usages.first(where: { $0.id == id })?[keyPath: keyPath] ?? UsageRecord()[keyPath: keyPath] },
            set: { value in
                if let index = state.editorDraft?.usages.firstIndex(where: { $0.id == id }) {
                    state.editorDraft?.usages[index][keyPath: keyPath] = value
                }
            }
        )
    }

    private func domainBinding<T>(_ id: UUID, _ keyPath: WritableKeyPath<DomainRecord, T>) -> Binding<T> {
        Binding(
            get: { state.editorDraft?.domains.first(where: { $0.id == id })?[keyPath: keyPath] ?? DomainRecord()[keyPath: keyPath] },
            set: { value in
                if let index = state.editorDraft?.domains.firstIndex(where: { $0.id == id }) {
                    state.editorDraft?.domains[index][keyPath: keyPath] = value
                }
            }
        )
    }

    private func attemptClose() {
        if state.editorHasChanges() {
            confirmClose = true
        } else {
            state.showingEditor = false
            dismiss()
        }
    }
}
