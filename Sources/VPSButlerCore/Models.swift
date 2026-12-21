import Foundation

public enum ServerStatus: String, Codable, CaseIterable, Sendable {
    case online
    case maintenance
    case idle
    case expired

    public var label: String {
        switch self {
        case .online: "运行中"
        case .maintenance: "维护中"
        case .idle: "闲置"
        case .expired: "已到期"
        }
    }
}

public enum BillingCycle: String, Codable, CaseIterable, Sendable {
    case monthly
    case quarterly
    case yearly

    public var label: String {
        switch self {
        case .monthly: "月付"
        case .quarterly: "季付"
        case .yearly: "年付"
        }
    }

    public var unit: String {
        switch self {
        case .monthly: "月"
        case .quarterly: "季"
        case .yearly: "年"
        }
    }

    public var months: Int {
        switch self {
        case .monthly: 1
        case .quarterly: 3
        case .yearly: 12
        }
    }
}

public enum CurrencyCode: String, Codable, CaseIterable, Sendable {
    case CNY, USD, HKD, EUR, JPY, GBP, CAD

    public var label: String {
        switch self {
        case .CNY: "人民币"
        case .USD: "美元"
        case .HKD: "港币"
        case .EUR: "欧元"
        case .JPY: "日元"
        case .GBP: "英镑"
        case .CAD: "加元"
        }
    }
}

public enum UsageKind: String, Codable, CaseIterable, Sendable {
    case website, database, proxy, bot, storage, note

    public var label: String {
        switch self {
        case .website: "网站"
        case .database: "数据库"
        case .proxy: "代理"
        case .bot: "机器人"
        case .storage: "存储"
        case .note: "备注"
        }
    }
}

public enum AppearanceMode: String, Codable, CaseIterable, Sendable {
    case system, light, dark

    public var label: String {
        switch self {
        case .system: "跟随系统"
        case .light: "浅色"
        case .dark: "深色"
        }
    }
}

public enum ServerSort: String, Codable, CaseIterable, Sendable {
    case smart, due, price, name

    public var label: String {
        switch self {
        case .smart: "置顶优先"
        case .due: "到期时间"
        case .price: "月付金额"
        case .name: "名称"
        }
    }
}

public enum ServerViewMode: String, Codable, CaseIterable, Sendable {
    case cards, list, provider

    public var label: String {
        switch self {
        case .cards: "卡片"
        case .list: "列表"
        case .provider: "服务商"
        }
    }
}

public struct DomainRecord: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var domain: String
    public var recordType: String
    public var target: String
    public var sslNote: String
    public var remark: String

    public init(
        id: UUID = UUID(),
        domain: String = "",
        recordType: String = "A",
        target: String = "",
        sslNote: String = "",
        remark: String = ""
    ) {
        self.id = id
        self.domain = domain
        self.recordType = recordType
        self.target = target
        self.sslNote = sslNote
        self.remark = remark
    }
}

public struct UsageRecord: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var date: String
    public var title: String
    public var kind: UsageKind
    public var detail: String

    public init(
        id: UUID = UUID(),
        date: String = Domain.todayString(),
        title: String = "",
        kind: UsageKind = .note,
        detail: String = ""
    ) {
        self.id = id
        self.date = date
        self.title = title
        self.kind = kind
        self.detail = detail
    }
}

public struct RenewalRecord: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var previousExpiry: String?
    public var newExpiry: String
    public var baseDate: String?
    public var amount: String
    public var currency: CurrencyCode
    public var cycle: BillingCycle
    public var periods: Int
    public var paidOn: String
    public var note: String
    public var createdAt: Date

    public init(
        id: UUID = UUID(),
        previousExpiry: String? = nil,
        newExpiry: String,
        baseDate: String? = nil,
        amount: String,
        currency: CurrencyCode,
        cycle: BillingCycle,
        periods: Int,
        paidOn: String,
        note: String = "",
        createdAt: Date = Date()
    ) {
        self.id = id
        self.previousExpiry = previousExpiry
        self.newExpiry = newExpiry
        self.baseDate = baseDate
        self.amount = amount
        self.currency = currency
        self.cycle = cycle
        self.periods = periods
        self.paidOn = paidOn
        self.note = note
        self.createdAt = createdAt
    }
}

public struct ServerRecord: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var name: String
    public var provider: String
    public var ipAddress: String
    public var sshPort: String
    public var username: String
    public var sshPassword: String
    public var status: ServerStatus
    public var region: String
    public var plan: String
    public var monthlyCostAmount: String
    public var monthlyCostCurrency: CurrencyCode
    public var monthlyCostCycle: BillingCycle
    public var excludeFromCosts: Bool
    public var monthlyTraffic: String
    public var bandwidth: String
    public var purpose: String
    public var tags: [String]
    public var renewalDate: String
    public var renewalHistory: [RenewalRecord]
    public var autoRenew: Bool
    public var expiryReminder: Bool
    public var serverURL: String
    public var serverURLUsername: String
    public var serverURLPassword: String
    public var panelURL: String
    public var panelUsername: String
    public var panelPassword: String
    public var domains: [DomainRecord]
    public var usages: [UsageRecord]
    public var notes: String
    public var isPinned: Bool
    public var createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        name: String = "",
        provider: String = "",
        ipAddress: String = "",
        sshPort: String = "22",
        username: String = "root",
        sshPassword: String = "",
        status: ServerStatus = .online,
        region: String = "",
        plan: String = "",
        monthlyCostAmount: String = "",
        monthlyCostCurrency: CurrencyCode = .USD,
        monthlyCostCycle: BillingCycle = .monthly,
        excludeFromCosts: Bool = false,
        monthlyTraffic: String = "",
        bandwidth: String = "",
        purpose: String = "",
        tags: [String] = [],
        renewalDate: String = "",
        renewalHistory: [RenewalRecord] = [],
        autoRenew: Bool = false,
        expiryReminder: Bool = true,
        serverURL: String = "",
        serverURLUsername: String = "",
        serverURLPassword: String = "",
        panelURL: String = "",
        panelUsername: String = "",
        panelPassword: String = "",
        domains: [DomainRecord] = [],
        usages: [UsageRecord] = [],
        notes: String = "",
        isPinned: Bool = false,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.provider = provider
        self.ipAddress = ipAddress
        self.sshPort = sshPort
        self.username = username
        self.sshPassword = sshPassword
        self.status = status
        self.region = region
        self.plan = plan
        self.monthlyCostAmount = monthlyCostAmount
        self.monthlyCostCurrency = monthlyCostCurrency
        self.monthlyCostCycle = monthlyCostCycle
        self.excludeFromCosts = excludeFromCosts
        self.monthlyTraffic = monthlyTraffic
        self.bandwidth = bandwidth
        self.purpose = purpose
        self.tags = tags
        self.renewalDate = renewalDate
        self.renewalHistory = renewalHistory
        self.autoRenew = autoRenew
        self.expiryReminder = expiryReminder
        self.serverURL = serverURL
        self.serverURLUsername = serverURLUsername
        self.serverURLPassword = serverURLPassword
        self.panelURL = panelURL
        self.panelUsername = panelUsername
        self.panelPassword = panelPassword
        self.domains = domains
        self.usages = usages
        self.notes = notes
        self.isPinned = isPinned
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    public var hasSecrets: Bool {
        !sshPassword.isEmpty || !serverURLPassword.isEmpty || !panelPassword.isEmpty
    }
}

public struct CommandRecord: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var title: String
    public var category: String
    public var command: String
    public var note: String
    public var createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        title: String = "",
        category: String = "",
        command: String = "",
        note: String = "",
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.category = category
        self.command = command
        self.note = note
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

public struct CostGroup: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var name: String
    public var serverIds: [UUID]

    public init(id: UUID = UUID(), name: String = "", serverIds: [UUID] = []) {
        self.id = id
        self.name = name
        self.serverIds = serverIds
    }
}

public struct TelegramSettings: Codable, Equatable, Sendable {
    public var botToken: String
    public var chatId: String
    public var enabled: Bool

    public init(botToken: String = "", chatId: String = "", enabled: Bool = false) {
        self.botToken = botToken
        self.chatId = chatId
        self.enabled = enabled
    }

    public var isConfigured: Bool {
        enabled && !botToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !chatId.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

public struct AppSettings: Codable, Equatable, Sendable {
    public var appearance: AppearanceMode
    public var rates: [String: Double]
    public var telegram: TelegramSettings
    public var localRemindersEnabled: Bool
    public var lockEnabled: Bool
    public var lockPasswordHash: String
    public var lockSalt: String
    public var reminderHour: Int

    public init(
        appearance: AppearanceMode = .system,
        rates: [String: Double] = Domain.defaultRates,
        telegram: TelegramSettings = TelegramSettings(),
        localRemindersEnabled: Bool = true,
        lockEnabled: Bool = false,
        lockPasswordHash: String = "",
        lockSalt: String = "",
        reminderHour: Int = 9
    ) {
        self.appearance = appearance
        self.rates = rates
        self.telegram = telegram
        self.localRemindersEnabled = localRemindersEnabled
        self.lockEnabled = lockEnabled
        self.lockPasswordHash = lockPasswordHash
        self.lockSalt = lockSalt
        self.reminderHour = reminderHour
    }
}

public struct ReminderLog: Codable, Equatable, Sendable {
    public var sent: [String: String]

    public init(sent: [String: String] = [:]) {
        self.sent = sent
    }
}

public struct Vault: Codable, Equatable, Sendable {
    public var version: Int
    public var servers: [ServerRecord]
    public var commands: [CommandRecord]
    public var costGroups: [CostGroup]
    public var settings: AppSettings
    public var reminderLog: ReminderLog

    public init(
        version: Int = 1,
        servers: [ServerRecord] = [],
        commands: [CommandRecord] = [],
        costGroups: [CostGroup] = [],
        settings: AppSettings = AppSettings(),
        reminderLog: ReminderLog = ReminderLog()
    ) {
        self.version = version
        self.servers = servers
        self.commands = commands
        self.costGroups = costGroups
        self.settings = settings
        self.reminderLog = reminderLog
    }
}

public struct CostSummary: Equatable, Sendable {
    public var monthlyTotal: Double
    public var yearlyTotal: Double
    public var recordedTotal: Double
    public var includedCount: Int
    public var excludedCount: Int
    public var selectedCount: Int
    public var invalidCostCount: Int
    public var foreignCurrencyCount: Int

    public init(
        monthlyTotal: Double = 0,
        yearlyTotal: Double = 0,
        recordedTotal: Double = 0,
        includedCount: Int = 0,
        excludedCount: Int = 0,
        selectedCount: Int = 0,
        invalidCostCount: Int = 0,
        foreignCurrencyCount: Int = 0
    ) {
        self.monthlyTotal = monthlyTotal
        self.yearlyTotal = yearlyTotal
        self.recordedTotal = recordedTotal
        self.includedCount = includedCount
        self.excludedCount = excludedCount
        self.selectedCount = selectedCount
        self.invalidCostCount = invalidCostCount
        self.foreignCurrencyCount = foreignCurrencyCount
    }
}

public struct BackupManifest: Codable, Equatable, Sendable {
    public var createdAt: Date
    public var kind: String
    public var serverCount: Int
    public var commandCount: Int

    public init(createdAt: Date = Date(), kind: String, serverCount: Int, commandCount: Int) {
        self.createdAt = createdAt
        self.kind = kind
        self.serverCount = serverCount
        self.commandCount = commandCount
    }
}
