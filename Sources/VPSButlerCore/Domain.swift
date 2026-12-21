import CryptoKit
import Foundation

public enum Domain {
    public static let defaultRates: [String: Double] = [
        "CNY": 1,
        "USD": 6.7796,
        "HKD": 0.8646,
        "EUR": 7.8893,
        "JPY": 0.04254,
        "GBP": 9.1075,
        "CAD": 4.9017,
    ]

    public static func todayString(now: Date = Date(), calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: now)
        return String(format: "%04d-%02d-%02d", parts.year ?? 1970, parts.month ?? 1, parts.day ?? 1)
    }

    public static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return calendar
    }

    public static func parseDate(_ value: String?) -> Date? {
        guard let raw = value?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else { return nil }
        let pattern = #"^(\d{4})([-/])(\d{1,2})\2(\d{1,2})(?:T\d.*)?$"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let range = NSRange(raw.startIndex..<raw.endIndex, in: raw)
        guard let match = regex.firstMatch(in: raw, range: range), match.numberOfRanges == 5 else { return nil }
        func int(at index: Int) -> Int? {
            guard let swiftRange = Range(match.range(at: index), in: raw) else { return nil }
            return Int(raw[swiftRange])
        }
        guard let year = int(at: 1), let month = int(at: 3), let day = int(at: 4) else { return nil }
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        guard let date = calendar.date(from: components) else { return nil }
        let check = calendar.dateComponents([.year, .month, .day], from: date)
        guard check.year == year, check.month == month, check.day == day else { return nil }
        return date
    }

    public static func isoDay(_ date: Date, calendar: Calendar = Domain.calendar) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 1970, parts.month ?? 1, parts.day ?? 1)
    }

    public static func daysUntil(_ date: Date, today: Date = Date(), calendar: Calendar = .current) -> Int {
        let start = calendar.startOfDay(for: today)
        let end = calendar.startOfDay(for: date)
        return calendar.dateComponents([.day], from: start, to: end).day ?? 0
    }

    public static func daysLeft(_ server: ServerRecord, today: Date = Date()) -> Int? {
        guard let date = parseDate(server.renewalDate) else { return nil }
        return daysUntil(date, today: today)
    }

    public static func dueLabel(days: Int?, server: ServerRecord) -> String {
        guard let days else {
            return server.renewalDate.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "未设置续费日" : "日期无法识别"
        }
        if days < 0 { return "已过期 \(-days) 天" }
        if days == 0 { return "今天到期" }
        if days == 1 { return "明天到期" }
        return "\(days) 天后到期"
    }

    public static func addMonths(_ iso: String, months: Int) -> String? {
        guard let date = parseDate(iso) else { return nil }
        let calendar = Self.calendar
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        guard let year = parts.year, let month = parts.month, let day = parts.day else { return nil }
        let offset = year * 12 + month - 1 + months
        let nextYear = offset / 12
        let nextMonth = offset % 12 + 1
        var lastComponents = DateComponents()
        lastComponents.year = nextYear
        lastComponents.month = nextMonth + 1
        lastComponents.day = 0
        let lastDay = calendar.date(from: lastComponents).map { calendar.component(.day, from: $0) } ?? 28
        return String(format: "%04d-%02d-%02d", nextYear, nextMonth, min(day, lastDay))
    }

    public static func hasPrice(_ server: ServerRecord) -> Bool {
        let amount = server.monthlyCostAmount.trimmingCharacters(in: .whitespacesAndNewlines)
        return !amount.isEmpty && Double(amount) != nil
    }

    public static func monthlyCNY(_ server: ServerRecord, rates: [String: Double]) -> Double? {
        guard hasPrice(server), let amount = Double(server.monthlyCostAmount) else { return nil }
        let rate = rates[server.monthlyCostCurrency.rawValue] ?? defaultRates[server.monthlyCostCurrency.rawValue]
        guard let rate, rate > 0 else { return nil }
        return amount * rate / Double(server.monthlyCostCycle.months)
    }

    public static func calculateCosts(_ servers: [ServerRecord], rates: [String: Double] = defaultRates) -> CostSummary {
        var yearly = 0.0
        var recorded = 0.0
        var included = 0
        var excludedManual = 0
        var foreign = 0
        for server in servers {
            if server.excludeFromCosts {
                excludedManual += 1
                continue
            }
            guard hasPrice(server), let amount = Double(server.monthlyCostAmount) else { continue }
            let rate = rates[server.monthlyCostCurrency.rawValue] ?? defaultRates[server.monthlyCostCurrency.rawValue]
            guard let rate, rate > 0 else { continue }
            let converted = amount * rate
            recorded += converted
            yearly += converted * (12.0 / Double(server.monthlyCostCycle.months))
            included += 1
            if server.monthlyCostCurrency != .CNY { foreign += 1 }
        }
        return CostSummary(
            monthlyTotal: yearly / 12.0,
            yearlyTotal: yearly,
            recordedTotal: recorded,
            includedCount: included,
            excludedCount: servers.count - included,
            selectedCount: servers.count - excludedManual,
            invalidCostCount: servers.count - excludedManual - included,
            foreignCurrencyCount: foreign
        )
    }

    public static func calculateCustomMonthly(
        _ servers: [ServerRecord],
        serverIds: [UUID],
        rates: [String: Double] = defaultRates
    ) -> CostSummary {
        let selected = Set(serverIds)
        let records = servers.filter { selected.contains($0.id) }.map { server -> ServerRecord in
            var copy = server
            copy.excludeFromCosts = false
            return copy
        }
        return calculateCosts(records, rates: rates)
    }

    public static func matchesQuery(_ server: ServerRecord, query: String) -> Bool {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return true }
        let haystack = [
            server.name, server.ipAddress, server.provider, server.region, server.plan, server.purpose,
        ] + server.tags
        return haystack.joined(separator: " ").lowercased().contains(q)
    }

    public static func sortServers(
        _ list: [ServerRecord],
        mode: ServerSort,
        rates: [String: Double],
        today: Date = Date()
    ) -> [ServerRecord] {
        let byName: (ServerRecord, ServerRecord) -> Bool = {
            $0.name.localizedStandardCompare($1.name) == .orderedAscending
        }
        switch mode {
        case .due:
            return list.sorted {
                let left = daysLeft($0, today: today) ?? Int.max
                let right = daysLeft($1, today: today) ?? Int.max
                return left == right ? byName($0, $1) : left < right
            }
        case .price:
            return list.sorted {
                let left = monthlyCNY($0, rates: rates) ?? -1
                let right = monthlyCNY($1, rates: rates) ?? -1
                return left == right ? byName($0, $1) : left > right
            }
        case .name:
            return list.sorted(by: byName)
        case .smart:
            return list.sorted {
                if $0.isPinned != $1.isPinned { return $0.isPinned && !$1.isPinned }
                return byName($0, $1)
            }
        }
    }

    public static func providerGroups(_ servers: [ServerRecord]) -> [(name: String, servers: [ServerRecord])] {
        var groups: [String: [ServerRecord]] = [:]
        for server in servers {
            let name = server.provider.trimmingCharacters(in: .whitespacesAndNewlines)
            groups[name, default: []].append(server)
        }
        return groups
            .map { (name: $0.key.isEmpty ? "未填写服务商" : $0.key, servers: $0.value) }
            .sorted {
                if $0.servers.count != $1.servers.count { return $0.servers.count > $1.servers.count }
                return $0.name.localizedStandardCompare($1.name) == .orderedAscending
            }
    }

    public static func statusCounts(_ servers: [ServerRecord]) -> [ServerStatus: Int] {
        var counts: [ServerStatus: Int] = [:]
        for status in ServerStatus.allCases { counts[status] = 0 }
        for server in servers { counts[server.status, default: 0] += 1 }
        return counts
    }

    public static func sshCommand(_ server: ServerRecord) throws -> String {
        let host = server.ipAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !host.isEmpty else { throw DomainError.message("请先填写 IP 或主机地址。") }
        guard let port = Int(server.sshPort), (1...65535).contains(port) else {
            throw DomainError.message("SSH 端口无效。")
        }
        let user = server.username.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "root" : server.username
        return "ssh -p \(port) -- \(shellQuote("\(user)@\(host)"))"
    }

    public static func shellQuote(_ text: String) -> String {
        "'" + text.replacingOccurrences(of: "'", with: "'\"'\"'") + "'"
    }

    public static func tags(from text: String) -> [String] {
        text.split { $0 == "," || $0 == "，" }
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    public static func suggestRenewalDate(server: ServerRecord, cycle: BillingCycle, periods: Int, baseDate: String?) throws -> String {
        guard (1...120).contains(periods) else { throw DomainError.message("续费周期数量须为 1 至 120 的整数。") }
        let base = (baseDate?.isEmpty == false ? baseDate : nil) ?? (server.renewalDate.isEmpty ? nil : isoDayIfValid(server.renewalDate))
        guard let base, parseDate(base) != nil else {
            throw DomainError.message("这台机器没有有效到期日，请填写续费起算日或新的到期日。")
        }
        guard let next = addMonths(isoDayIfValid(base) ?? base, months: cycle.months * periods) else {
            throw DomainError.message("无法计算续费后的到期日。")
        }
        return next
    }

    public static func recordRenewal(
        server: ServerRecord,
        amount: String,
        currency: CurrencyCode,
        cycle: BillingCycle,
        periods: Int,
        paidOn: String,
        newExpiry: String?,
        baseDate: String?,
        note: String,
        now: Date = Date()
    ) throws -> (server: ServerRecord, record: RenewalRecord) {
        let trimmedAmount = amount.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedAmount.range(of: #"^(?:\d{1,9}(?:\.\d{1,6})?|\.\d{1,6})$"#, options: .regularExpression) != nil else {
            throw DomainError.message("实际支付金额须为非负数字，最多 9 位整数和 6 位小数。")
        }
        guard parseDate(paidOn) != nil else { throw DomainError.message("续费日期必须是有效的年-月-日。") }
        if server.renewalHistory.count >= 1000 { throw DomainError.message("这台机器已达到 1000 条续费记录上限。") }
        let previous = isoDayIfValid(server.renewalDate)
        let base = (baseDate?.isEmpty == false ? isoDayIfValid(baseDate!) : nil) ?? previous
        let expiry: String
        if let newExpiry, !newExpiry.isEmpty {
            guard let parsed = isoDayIfValid(newExpiry) else { throw DomainError.message("续费后的到期日无效。") }
            expiry = parsed
        } else {
            expiry = try suggestRenewalDate(server: server, cycle: cycle, periods: periods, baseDate: base)
        }
        if let previous, expiry <= previous { throw DomainError.message("续费后的到期日必须晚于原到期日和起算日。") }
        if let base, expiry <= base { throw DomainError.message("续费后的到期日必须晚于原到期日和起算日。") }
        let record = RenewalRecord(
            previousExpiry: previous,
            newExpiry: expiry,
            baseDate: base,
            amount: trimmedAmount,
            currency: currency,
            cycle: cycle,
            periods: periods,
            paidOn: isoDayIfValid(paidOn) ?? paidOn,
            note: String(note.prefix(1000)),
            createdAt: now
        )
        var updated = server
        updated.renewalDate = expiry
        updated.renewalHistory.append(record)
        updated.updatedAt = now
        if updated.status == .expired { updated.status = .online }
        return (updated, record)
    }

    public static func reminderSlot(daysLeft: Int) -> String? {
        if daysLeft < 0 || daysLeft > 7 { return nil }
        if daysLeft == 0 { return "day0" }
        if daysLeft == 1 { return "day1" }
        return "day7"
    }

    public static func reminderKey(serverId: UUID, expiry: String, slot: String) -> String {
        "\(serverId.uuidString)|\(expiry)|\(slot)"
    }

    public static func hashPassword(_ password: String, salt: String) -> String {
        let data = Data((salt + ":" + password).utf8)
        return SHA256.hash(data: data).compactMap { String(format: "%02x", $0) }.joined()
    }

    public static func makeSalt() -> String {
        UUID().uuidString.replacingOccurrences(of: "-", with: "")
    }

    public static func money(_ value: Double, digits: Int = 2) -> String {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.minimumFractionDigits = digits
        formatter.maximumFractionDigits = digits
        formatter.numberStyle = .decimal
        return formatter.string(from: NSNumber(value: value)) ?? String(format: "%.\(digits)f", value)
    }

    public static func greeting(now: Date = Date(), calendar: Calendar = .current) -> String {
        let hour = calendar.component(.hour, from: now)
        if hour < 5 { return "夜深了" }
        if hour < 11 { return "早上好" }
        if hour < 13 { return "中午好" }
        if hour < 18 { return "下午好" }
        return "晚上好"
    }

    public static func sampleVault(now: Date = Date()) -> Vault {
        let calendar = Calendar.current
        func day(_ offset: Int) -> String {
            let date = calendar.date(byAdding: .day, value: offset, to: now) ?? now
            return todayString(now: date, calendar: calendar)
        }
        let tokyo = ServerRecord(
            name: "东京边缘节点",
            provider: "Example Cloud",
            ipAddress: "203.0.113.10",
            username: "root",
            sshPassword: "demo-ssh-tokyo",
            status: .online,
            region: "东京",
            plan: "2C4G",
            monthlyCostAmount: "6.5",
            monthlyCostCurrency: .USD,
            monthlyCostCycle: .monthly,
            monthlyTraffic: "2TB",
            bandwidth: "1Gbps",
            purpose: "反向代理与监控入口",
            tags: ["代理", "监控"],
            renewalDate: day(5),
            autoRenew: false,
            expiryReminder: true,
            serverURL: "https://cloud.example.com",
            serverURLUsername: "ops",
            serverURLPassword: "demo-panel-tokyo",
            notes: "示例数据，可随时删除。",
            isPinned: true
        )
        let frankfurt = ServerRecord(
            name: "法兰克福备份机",
            provider: "Northwind",
            ipAddress: "198.51.100.24",
            sshPort: "2222",
            username: "admin",
            status: .idle,
            region: "法兰克福",
            plan: "4C8G",
            monthlyCostAmount: "18",
            monthlyCostCurrency: .EUR,
            monthlyCostCycle: .monthly,
            purpose: "冷备份",
            tags: ["备份"],
            renewalDate: day(21),
            expiryReminder: true
        )
        let singapore = ServerRecord(
            name: "新加坡业务机",
            provider: "Example Cloud",
            ipAddress: "192.0.2.88",
            status: .maintenance,
            region: "新加坡",
            plan: "8C16G",
            monthlyCostAmount: "120",
            monthlyCostCurrency: .USD,
            monthlyCostCycle: .yearly,
            purpose: "业务 API",
            tags: ["业务"],
            renewalDate: day(-2),
            autoRenew: true,
            expiryReminder: true,
            domains: [DomainRecord(domain: "api.example.com", recordType: "A", target: "192.0.2.88", sslNote: "示例证书")]
        )
        var vault = Vault(
            servers: [tokyo, frankfurt, singapore],
            commands: [
                CommandRecord(title: "查看磁盘", category: "巡检", command: "df -h", note: "只保存和复制，不会远程执行。"),
                CommandRecord(title: "查看内存", category: "巡检", command: "free -h", note: "只保存和复制，不会远程执行。"),
            ]
        )
        vault.costGroups = [CostGroup(name: "业务相关", serverIds: [tokyo.id, singapore.id])]
        return vault
    }

    private static func isoDayIfValid(_ value: String) -> String? {
        guard let date = parseDate(value) else { return nil }
        return isoDay(date)
    }
}

public enum DomainError: Error, LocalizedError, Equatable {
    case message(String)

    public var errorDescription: String? {
        switch self {
        case .message(let text): text
        }
    }
}
