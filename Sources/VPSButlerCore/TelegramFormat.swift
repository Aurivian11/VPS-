import Foundation

public enum TelegramFormat {
    public static func helpText() -> String {
        """
        VPS 管家指令
        检查 / check — 已过期、7 天内到期和待补日期
        到期 30 / due 30 — 未来 N 天到期清单
        开销 / cost — 月付、年付与服务商折合
        帮助 / help — 显示本说明
        回复不含 IP、账号或密码。
        """
    }

    public static func checkText(servers: [ServerRecord], today: Date = Date()) -> String {
        var overdue: [ServerRecord] = []
        var week: [ServerRecord] = []
        var later: [ServerRecord] = []
        var undated: [ServerRecord] = []
        for server in servers {
            guard let days = Domain.daysLeft(server, today: today) else {
                undated.append(server)
                continue
            }
            if days < 0 { overdue.append(server) }
            else if days <= 7 { week.append(server) }
            else { later.append(server) }
        }
        func lines(_ title: String, _ list: [ServerRecord]) -> String {
            if list.isEmpty { return "\(title)：无" }
            let rows = list.prefix(5).map { server in
                let days = Domain.daysLeft(server, today: today)
                return "· \(server.name)  \(Domain.dueLabel(days: days, server: server))"
            }
            let extra = list.count > 5 ? "\n…共 \(list.count) 台" : ""
            return "\(title)\n" + rows.joined(separator: "\n") + extra
        }
        return [
            lines("已过期", overdue),
            lines("7 天内到期", week),
            lines("后续提醒", later),
            lines("待补日期", undated),
        ].joined(separator: "\n\n")
    }

    public static func dueText(servers: [ServerRecord], days: Int, today: Date = Date()) -> String {
        let window = min(max(days, 1), 365)
        let rows = servers.compactMap { server -> (ServerRecord, Int)? in
            guard let left = Domain.daysLeft(server, today: today), left >= 0, left <= window else { return nil }
            return (server, left)
        }.sorted { $0.1 < $1.1 }
        if rows.isEmpty { return "未来 \(window) 天没有到期机器。" }
        return rows.prefix(20).map { server, left in
            let price = Domain.hasPrice(server) ? "\(server.monthlyCostCurrency.rawValue) \(server.monthlyCostAmount)/\(server.monthlyCostCycle.unit)" : "未填价格"
            let renew = server.autoRenew ? "自动续费" : "手动续费"
            return "· \(server.name)  \(Domain.dueLabel(days: left, server: server))  \(price)  \(renew)"
        }.joined(separator: "\n")
    }

    public static func costText(servers: [ServerRecord], rates: [String: Double]) -> String {
        let summary = Domain.calculateCosts(servers, rates: rates)
        var lines = [
            "月付合计：CNY \(Domain.money(summary.monthlyTotal))",
            "年付合计：CNY \(Domain.money(summary.yearlyTotal))",
            "计入 \(summary.includedCount) 台",
        ]
        let groups = Domain.providerGroups(servers.filter { !$0.excludeFromCosts })
        for group in groups {
            let cost = Domain.calculateCosts(group.servers, rates: rates)
            lines.append("· \(group.name)：CNY \(Domain.money(cost.monthlyTotal))/月")
        }
        return lines.joined(separator: "\n")
    }

    public static func expiryNotice(server: ServerRecord, today: Date = Date()) -> String {
        let days = Domain.daysLeft(server, today: today)
        let price = Domain.hasPrice(server) ? "\(server.monthlyCostCurrency.rawValue) \(server.monthlyCostAmount)/\(server.monthlyCostCycle.unit)" : "未填价格"
        return """
        到期提醒
        \(server.name)
        \(Domain.dueLabel(days: days, server: server))
        \(price)
        自动续费：\(server.autoRenew ? "是" : "否")
        """
    }

    public static func parseCommand(_ text: String) -> TelegramCommand? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let lower = trimmed.lowercased()
        if ["检查", "check", "/check", "/检查"].contains(lower) || trimmed == "检查" { return .check }
        if ["开销", "cost", "/cost", "/开销"].contains(lower) || trimmed == "开销" { return .cost }
        if ["帮助", "help", "/help", "/start", "/帮助"].contains(lower) || trimmed == "帮助" { return .help }
        let duePattern = #"^(?:到期|/due|/到期)\s+(\d{1,3})$"#
        if let regex = try? NSRegularExpression(pattern: duePattern, options: .caseInsensitive) {
            let range = NSRange(trimmed.startIndex..<trimmed.endIndex, in: trimmed)
            if let match = regex.firstMatch(in: trimmed, range: range),
               let daysRange = Range(match.range(at: 1), in: trimmed),
               let days = Int(trimmed[daysRange]) {
                return .due(days)
            }
        }
        if trimmed == "到期" || lower == "/due" { return .due(30) }
        return nil
    }
}

public enum TelegramCommand: Equatable, Sendable {
    case check
    case due(Int)
    case cost
    case help
}
