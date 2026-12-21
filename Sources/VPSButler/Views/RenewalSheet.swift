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
                Text(server.name).foregroundStyle(.secondary)
                Form {
                    TextField("实际支付金额", text: $amount)
                    Picker("币种", selection: $currency) {
                        ForEach(CurrencyCode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    Picker("周期", selection: $cycle) {
                        ForEach(BillingCycle.allCases, id: \.self) { Text($0.label).tag($0) }
                    }
                    Stepper("周期数量 \(periods)", value: $periods, in: 1...120)
                    TextField("支付日期", text: $paidOn)
                    TextField("起算日（可空）", text: $baseDate)
                    TextField("新到期日（可空，自动计算）", text: $newExpiry)
                    TextField("备注", text: $note)
                }
                .formStyle(.grouped)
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
                    .buttonStyle(.borderedProminent)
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
