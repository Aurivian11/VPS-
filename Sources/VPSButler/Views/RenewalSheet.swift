import SwiftUI
import VPSButlerCore

struct RenewalSheet: View {
    @Environment(AppState.self) private var state
    @State private var amount = ""
    @State private var currency: CurrencyCode = .USD
    @State private var cycle: BillingCycle = .monthly
    @State private var periods = 1
    @State private var paidOn = Domain.todayString()
    @State private var baseDate = ""
    @State private var newExpiry = ""
    @State private var note = ""

    var body: some View {
        let server = state.servers.first(where: { $0.id == state.renewalServerID })
        VStack(alignment: .leading, spacing: 16) {
            Text("记录续费")
                .font(.title2.weight(.semibold))
            if let server {
                Text(server.name).foregroundStyle(Color.butlerSecondary)
                VStack(alignment: .leading, spacing: 10) {
                    LabeledGlassField(title: "实际支付金额") { TextField("实际支付金额", text: $amount) }
                    HStack {
                        Text("币种")
                        Spacer()
                        GlassMenuPicker(
                            items: CurrencyCode.allCases.map { ($0, $0.rawValue) },
                            selection: $currency
                        )
                    }
                    HStack {
                        Text("周期")
                        Spacer()
                        GlassMenuPicker(
                            items: BillingCycle.allCases.map { ($0, $0.label) },
                            selection: $cycle
                        )
                    }
                    Stepper("周期数量 \(periods)", value: $periods, in: 1...120)
                    LabeledGlassField(title: "支付日期") { TextField("支付日期", text: $paidOn) }
                    LabeledGlassField(title: "起算日（可空）") { TextField("起算日（可空）", text: $baseDate) }
                    LabeledGlassField(title: "新到期日（可空，自动计算）") { TextField("新到期日（可空，自动计算）", text: $newExpiry) }
                    LabeledGlassField(title: "备注") { TextField("备注", text: $note) }
                }
                HStack {
                    Button("按周期预填到期日") {
                        do {
                            newExpiry = try Domain.suggestRenewalDate(
                                server: server,
                                cycle: cycle,
                                periods: periods,
                                baseDate: baseDate.isEmpty ? nil : baseDate
                            )
                        } catch {
                            state.errorMessage = error.localizedDescription
                        }
                    }
                    Spacer()
                    Button("取消") { state.showingRenewal = false }
                    Button("保存续费") {
                        state.recordRenewal(
                            serverID: server.id,
                            amount: amount,
                            currency: currency,
                            cycle: cycle,
                            periods: periods,
                            paidOn: paidOn,
                            newExpiry: newExpiry,
                            baseDate: baseDate,
                            note: note
                        )
                    }
                    .buttonStyle(GlassButtonStyle(prominent: true))
                }
            } else {
                Text("请先选择服务器。")
                Button("关闭") { state.showingRenewal = false }
            }
        }
        .padding(20)
        .onAppear {
            if let server {
                amount = server.monthlyCostAmount
                currency = server.monthlyCostCurrency
                cycle = server.monthlyCostCycle
                baseDate = server.renewalDate
            }
        }
    }
}
