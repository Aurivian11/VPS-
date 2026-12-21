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
                    .buttonStyle(GlassButtonStyle(prominent: true))
                    .keyboardShortcut(.defaultAction)
            }
            .padding(16)

            GlassSegmented(
                items: [(0, "连接"), (1, "账单"), (2, "资料"), (3, "域名与备注")],
                selection: $tab
            )
            .padding(.horizontal, 16)
            .padding(.bottom, 8)

            if state.editorDraft != nil {
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        switch tab {
                        case 0: connectionFields
                        case 1: billingFields
                        case 2: infoFields
                        default: domainFields
                        }
                    }
                    .padding(16)
                }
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
            LabeledGlassField(title: "名称") { TextField("名称", text: binding(\.name)) }
            LabeledGlassField(title: "服务商") { TextField("服务商", text: binding(\.provider)) }
            LabeledGlassField(title: "IP 或主机") { TextField("IP 或主机", text: binding(\.ipAddress)) }
            LabeledGlassField(title: "SSH 端口") { TextField("SSH 端口", text: binding(\.sshPort)) }
            LabeledGlassField(title: "SSH 用户") { TextField("SSH 用户", text: binding(\.username)) }
            LabeledGlassField(title: "SSH 密码") { SecureField("SSH 密码", text: binding(\.sshPassword)) }
            HStack {
                Text("状态")
                Spacer()
                GlassMenuPicker(
                    items: ServerStatus.allCases.map { ($0, $0.label) },
                    selection: binding(\.status)
                )
            }
            LabeledGlassField(title: "地区") { TextField("地区", text: binding(\.region)) }
            LabeledGlassField(title: "套餐") { TextField("套餐", text: binding(\.plan)) }
            LabeledGlassField(title: "服务商网址") { TextField("服务商网址", text: binding(\.serverURL)) }
            LabeledGlassField(title: "服务商账号") { TextField("服务商账号", text: binding(\.serverURLUsername)) }
            LabeledGlassField(title: "服务商密码") { SecureField("服务商密码", text: binding(\.serverURLPassword)) }
            LabeledGlassField(title: "面板网址") { TextField("面板网址", text: binding(\.panelURL)) }
            LabeledGlassField(title: "面板账号") { TextField("面板账号", text: binding(\.panelUsername)) }
            LabeledGlassField(title: "面板密码") { SecureField("面板密码", text: binding(\.panelPassword)) }
            Toggle("置顶", isOn: binding(\.isPinned))
        }
    }

    @ViewBuilder
    private var billingFields: some View {
        LabeledGlassField(title: "账单金额") { TextField("账单金额", text: binding(\.monthlyCostAmount)) }
        HStack {
            Text("币种")
            Spacer()
            GlassMenuPicker(
                items: CurrencyCode.allCases.map { ($0, "\($0.rawValue) \($0.label)") },
                selection: binding(\.monthlyCostCurrency)
            )
        }
        HStack {
            Text("周期")
            Spacer()
            GlassMenuPicker(
                items: BillingCycle.allCases.map { ($0, $0.label) },
                selection: binding(\.monthlyCostCycle)
            )
        }
        LabeledGlassField(title: "到期日") { TextField("YYYY-MM-DD", text: binding(\.renewalDate)) }
        Toggle("自动续费（仅记录）", isOn: binding(\.autoRenew))
        Toggle("到期提醒", isOn: binding(\.expiryReminder))
        Toggle("不计入费用统计", isOn: binding(\.excludeFromCosts))
        LabeledGlassField(title: "月流量") { TextField("月流量", text: binding(\.monthlyTraffic)) }
        LabeledGlassField(title: "带宽") { TextField("带宽", text: binding(\.bandwidth)) }
    }

    @ViewBuilder
    private var infoFields: some View {
        LabeledGlassField(title: "用途") { TextField("用途", text: binding(\.purpose), axis: .vertical) }
        LabeledGlassField(title: "标签") { TextField("用逗号分隔", text: $tagsText) }
            .onChange(of: tagsText) { _, value in
                state.editorDraft?.tags = Domain.tags(from: value)
            }
        if let usages = state.editorDraft?.usages {
            ForEach(usages) { usage in
                VStack(alignment: .leading, spacing: 8) {
                    LabeledGlassField(title: "用途标题") { TextField("用途标题", text: usageBinding(usage.id, \.title)) }
                    LabeledGlassField(title: "日期") { TextField("日期", text: usageBinding(usage.id, \.date)) }
                    HStack {
                        Text("类型")
                        Spacer()
                        GlassMenuPicker(
                            items: UsageKind.allCases.map { ($0, $0.label) },
                            selection: usageBinding(usage.id, \.kind)
                        )
                    }
                    LabeledGlassField(title: "详情") { TextField("详情", text: usageBinding(usage.id, \.detail), axis: .vertical) }
                    Button("删除这条用途", role: .destructive) {
                        state.editorDraft?.usages.removeAll { $0.id == usage.id }
                    }
                    .buttonStyle(GlassButtonStyle(compact: true))
                }
            }
        }
        Button("添加用途记录") {
            state.editorDraft?.usages.append(UsageRecord(title: "新用途"))
        }
        .buttonStyle(GlassButtonStyle(compact: true))
    }

    @ViewBuilder
    private var domainFields: some View {
        if let domains = state.editorDraft?.domains {
            ForEach(domains) { domain in
                VStack(alignment: .leading, spacing: 8) {
                    LabeledGlassField(title: "域名") { TextField("域名", text: domainBinding(domain.id, \.domain)) }
                    LabeledGlassField(title: "记录类型") { TextField("记录类型", text: domainBinding(domain.id, \.recordType)) }
                    LabeledGlassField(title: "指向") { TextField("指向", text: domainBinding(domain.id, \.target)) }
                    LabeledGlassField(title: "证书备注") { TextField("证书备注", text: domainBinding(domain.id, \.sslNote)) }
                    LabeledGlassField(title: "备注") { TextField("备注", text: domainBinding(domain.id, \.remark)) }
                    Button("删除域名", role: .destructive) {
                        state.editorDraft?.domains.removeAll { $0.id == domain.id }
                    }
                    .buttonStyle(GlassButtonStyle(compact: true))
                }
            }
        }
        Button("添加域名") {
            state.editorDraft?.domains.append(DomainRecord())
        }
        .buttonStyle(GlassButtonStyle(compact: true))
        LabeledGlassField(title: "备注") {
            TextField("备注", text: binding(\.notes), axis: .vertical)
                .lineLimit(4...10)
        }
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
