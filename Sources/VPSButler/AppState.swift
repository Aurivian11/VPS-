import AppKit
import CryptoKit
import Foundation
import Observation
import SwiftUI
import UserNotifications
import VPSButlerCore
import WidgetKit

enum SidebarItem: String, CaseIterable, Identifiable {
    case overview, servers, costs, renewals, commands, settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .overview: "总览"
        case .servers: "服务器"
        case .costs: "费用"
        case .renewals: "续费"
        case .commands: "指令库"
        case .settings: "设置"
        }
    }

    var icon: String {
        switch self {
        case .overview: "square.grid.2x2"
        case .servers: "server.rack"
        case .costs: "yensign.circle"
        case .renewals: "calendar.badge.clock"
        case .commands: "terminal"
        case .settings: "gearshape"
        }
    }
}

@MainActor
@Observable
final class AppState {
    var vault = Vault()
    var selectedSidebar: SidebarItem = .overview
    var searchText = ""
    var selectedServerID: UUID?
    var editorDraft: ServerRecord?
    var editorOriginal: ServerRecord?
    var showingEditor = false
    var showingRenewal = false
    var renewalServerID: UUID?
    var banner: String?
    var errorMessage: String?
    var isLocked = false
    var unlockedSecrets: Set<String> = []
    var secretRevealDeadline: Date?
    var telegramOffset = 0
    var lastReminderCheck: Date?
    var backupFiles: [URL] = []

    private var key: SymmetricKey?
    private var persistTask: Task<Void, Never>?
    private var secretTimer: Timer?
    private var reminderTimer: Timer?
    private var telegramTask: Task<Void, Never>?

    var servers: [ServerRecord] { vault.servers }
    var settings: AppSettings { vault.settings }
    var rates: [String: Double] { vault.settings.rates }

    var filteredServers: [ServerRecord] {
        Domain.sortServers(
            vault.servers.filter { Domain.matchesQuery($0, query: searchText) },
            mode: .smart,
            rates: rates
        )
    }

    func start() {
        do {
            key = try LocalKeyStore.loadOrCreateKey()
            try loadVault()
            publishWidgetSnapshot()
            DesktopStatusPanelController.shared.show()
            refreshBackups()
            isLocked = vault.settings.lockEnabled
            startTimers()
            requestNotificationPermission()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func loadVault() throws {
        guard let key else { throw DomainError.message("资料库密钥不可用。") }
        let url = try VaultPaths.vaultURL()
        if FileManager.default.fileExists(atPath: url.path) {
            let data = try Data(contentsOf: url)
            vault = try VaultCrypto.open(data, key: key)
        } else {
            vault = Vault()
            try persistNow()
        }
    }

    func persistSoon() {
        persistTask?.cancel()
        persistTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(250))
            guard !Task.isCancelled else { return }
            try? self?.persistNow()
        }
    }

    func persistNow() throws {
        guard let key else { throw DomainError.message("资料库密钥不可用。") }
        let data = try VaultCrypto.seal(vault, key: key)
        try data.write(to: try VaultPaths.vaultURL(), options: .atomic)
        publishWidgetSnapshot()
    }

    private func publishWidgetSnapshot() {
        do {
            try WidgetSnapshotStore.write(WidgetSnapshot.make(from: vault))
            WidgetCenter.shared.reloadAllTimelines()
            DesktopStatusPanelController.shared.refresh()
        } catch {
            // The widget is optional; a snapshot failure should not block saving the vault.
        }
    }

    func updateSettings(_ mutate: (inout AppSettings) -> Void) {
        mutate(&vault.settings)
        persistSoon()
    }

    func upsertServer(_ server: ServerRecord) {
        var next = server
        next.updatedAt = Date()
        if let index = vault.servers.firstIndex(where: { $0.id == next.id }) {
            vault.servers[index] = next
        } else {
            vault.servers.append(next)
        }
        persistSoon()
    }

    func deleteServers(_ ids: Set<UUID>) {
        vault.servers.removeAll { ids.contains($0.id) }
        vault.costGroups = vault.costGroups.map { group in
            var next = group
            next.serverIds.removeAll { ids.contains($0) }
            return next
        }
        if let selectedServerID, ids.contains(selectedServerID) {
            self.selectedServerID = nil
        }
        persistSoon()
    }

    func batchUpdate(ids: Set<UUID>, mutate: (inout ServerRecord) -> Void) {
        for index in vault.servers.indices where ids.contains(vault.servers[index].id) {
            mutate(&vault.servers[index])
            vault.servers[index].updatedAt = Date()
        }
        persistSoon()
    }

    func openNewServer() {
        let draft = ServerRecord()
        editorOriginal = draft
        editorDraft = draft
        showingEditor = true
    }

    func openEditor(_ server: ServerRecord) {
        editorOriginal = server
        editorDraft = server
        showingEditor = true
    }

    func editorHasChanges() -> Bool {
        editorDraft != editorOriginal
    }

    func saveEditor() {
        guard var draft = editorDraft else { return }
        draft.name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !draft.name.isEmpty else {
            errorMessage = "请填写服务器名称。"
            return
        }
        if Int(draft.sshPort) == nil || !(1...65535).contains(Int(draft.sshPort) ?? 0) {
            errorMessage = "SSH 端口无效。"
            return
        }
        upsertServer(draft)
        showingEditor = false
        selectedServerID = draft.id
        banner = "已保存 \(draft.name)"
    }

    func recordRenewal(
        serverID: UUID,
        amount: String,
        currency: CurrencyCode,
        cycle: BillingCycle,
        periods: Int,
        paidOn: String,
        newExpiry: String,
        baseDate: String,
        note: String
    ) {
        guard let server = vault.servers.first(where: { $0.id == serverID }) else { return }
        do {
            let result = try Domain.recordRenewal(
                server: server,
                amount: amount,
                currency: currency,
                cycle: cycle,
                periods: periods,
                paidOn: paidOn,
                newExpiry: newExpiry.isEmpty ? nil : newExpiry,
                baseDate: baseDate.isEmpty ? nil : baseDate,
                note: note
            )
            upsertServer(result.server)
            showingRenewal = false
            banner = "已记录 \(server.name) 续费，到期日更新为 \(result.record.newExpiry)"
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func upsertCommand(_ command: CommandRecord) {
        var next = command
        next.updatedAt = Date()
        if let index = vault.commands.firstIndex(where: { $0.id == next.id }) {
            vault.commands[index] = next
        } else {
            vault.commands.append(next)
        }
        persistSoon()
    }

    func deleteCommand(_ id: UUID) {
        vault.commands.removeAll { $0.id == id }
        persistSoon()
    }

    func upsertCostGroup(_ group: CostGroup) {
        if let index = vault.costGroups.firstIndex(where: { $0.id == group.id }) {
            vault.costGroups[index] = group
        } else {
            vault.costGroups.append(group)
        }
        persistSoon()
    }

    func deleteCostGroup(_ id: UUID) {
        vault.costGroups.removeAll { $0.id == id }
        persistSoon()
    }

    func loadSampleData() {
        vault = Domain.sampleVault()
        persistSoon()
        banner = "已载入示例服务器和指令，可在设置中清空。"
    }

    func clearAllData() {
        let settings = vault.settings
        vault = Vault(settings: settings)
        persistSoon()
        selectedServerID = nil
        banner = "已清空服务器、续费和指令记录。"
    }

    func secretKey(serverID: UUID, field: String) -> String {
        "\(serverID.uuidString):\(field)"
    }

    func isSecretRevealed(serverID: UUID, field: String) -> Bool {
        unlockedSecrets.contains(secretKey(serverID: serverID, field: field))
    }

    func revealSecret(serverID: UUID, field: String) {
        unlockedSecrets.insert(secretKey(serverID: serverID, field: field))
        secretRevealDeadline = Date().addingTimeInterval(45)
        secretTimer?.invalidate()
        secretTimer = Timer.scheduledTimer(withTimeInterval: 45, repeats: false) { [weak self] _ in
            Task { @MainActor in
                self?.hideSecrets()
            }
        }
    }

    func hideSecrets() {
        unlockedSecrets.removeAll()
        secretRevealDeadline = nil
        secretTimer?.invalidate()
    }

    func copy(_ text: String, label: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        banner = "已复制\(label)"
    }

    func openURL(_ raw: String) {
        guard let url = URL(string: raw), ["http", "https"].contains(url.scheme?.lowercased() ?? "") else {
            errorMessage = "网址无效。"
            return
        }
        NSWorkspace.shared.open(url)
    }

    func openSSH(_ server: ServerRecord) {
        do {
            let command = try Domain.sshCommand(server)
            let escaped = command.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
            let source = "tell application \"Terminal\" to do script \"\(escaped)\""
            var error: NSDictionary?
            NSAppleScript(source: source)?.executeAndReturnError(&error)
            if let error {
                copy(command, label: " SSH 命令")
                errorMessage = "无法打开终端，已改为复制 SSH 命令。\(error)"
            } else {
                NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Utilities/Terminal.app"))
                banner = "已在终端打开 SSH"
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func unlock(password: String) -> Bool {
        let hash = Domain.hashPassword(password, salt: vault.settings.lockSalt)
        if hash == vault.settings.lockPasswordHash {
            isLocked = false
            return true
        }
        return false
    }

    func setLock(password: String, enabled: Bool) {
        if enabled {
            let salt = Domain.makeSalt()
            vault.settings.lockSalt = salt
            vault.settings.lockPasswordHash = Domain.hashPassword(password, salt: salt)
            vault.settings.lockEnabled = true
        } else {
            vault.settings.lockEnabled = false
            vault.settings.lockPasswordHash = ""
            vault.settings.lockSalt = ""
            isLocked = false
        }
        persistSoon()
    }

    func makeBackup(kind: String) throws -> URL {
        try persistNow()
        guard let key else { throw DomainError.message("资料库密钥不可用。") }
        let data = try VaultCrypto.seal(vault, key: key)
        let stamp = ISO8601DateFormatter().string(from: Date()).replacingOccurrences(of: ":", with: "")
        let url = try VaultPaths.backupsDirectory().appendingPathComponent("\(kind)-\(stamp).vpsvault")
        try data.write(to: url, options: .atomic)
        pruneBackups()
        refreshBackups()
        return url
    }

    func refreshBackups() {
        backupFiles = listBackups()
    }

    func listBackups() -> [URL] {
        let dir = (try? VaultPaths.backupsDirectory()) ?? URL(fileURLWithPath: "/tmp")
        let files = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.contentModificationDateKey], options: [.skipsHiddenFiles])) ?? []
        return files.filter { $0.pathExtension == "vpsvault" }.sorted { $0.lastPathComponent > $1.lastPathComponent }
    }

    func previewBackup(_ url: URL) throws -> BackupManifest {
        guard let key else { throw DomainError.message("资料库密钥不可用。") }
        return try VaultCrypto.preview(Data(contentsOf: url), key: key)
    }

    func restoreBackup(_ url: URL) throws {
        _ = try makeBackup(kind: "pre-restore")
        guard let key else { throw DomainError.message("资料库密钥不可用。") }
        let restored = try VaultCrypto.open(Data(contentsOf: url), key: key)
        let currentSettings = vault.settings
        vault = restored
        vault.settings.lockEnabled = currentSettings.lockEnabled
        vault.settings.lockPasswordHash = currentSettings.lockPasswordHash
        vault.settings.lockSalt = currentSettings.lockSalt
        try persistNow()
        refreshBackups()
        banner = "已从备份恢复 \(vault.servers.count) 台服务器。"
    }

    func exportBackup(to url: URL) throws {
        try persistNow()
        guard let key else { throw DomainError.message("资料库密钥不可用。") }
        try VaultCrypto.seal(vault, key: key).write(to: url, options: .atomic)
        banner = "已导出加密备份"
    }

    private func pruneBackups() {
        let files = listBackups()
        let autos = files.filter { $0.lastPathComponent.hasPrefix("auto-") }
        let manuals = files.filter { !$0.lastPathComponent.hasPrefix("auto-") }
        for extra in autos.dropFirst(7) { try? FileManager.default.removeItem(at: extra) }
        for extra in manuals.dropFirst(30) { try? FileManager.default.removeItem(at: extra) }
    }

    private func startTimers() {
        reminderTimer?.invalidate()
        reminderTimer = Timer.scheduledTimer(withTimeInterval: 300, repeats: true) { [weak self] _ in
            Task { @MainActor in
                await self?.runReminderPass()
            }
        }
        Task { await runReminderPass() }
        telegramTask?.cancel()
        telegramTask = Task { [weak self] in
            while !Task.isCancelled {
                await self?.pollTelegram()
                try? await Task.sleep(for: .seconds(8))
            }
        }
        Timer.scheduledTimer(withTimeInterval: 3600, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.maybeAutoBackup()
            }
        }
        maybeAutoBackup()
    }

    private func maybeAutoBackup() {
        let today = Domain.todayString()
        let existing = listBackups().contains { $0.lastPathComponent.contains("auto-") && $0.lastPathComponent.contains(today.replacingOccurrences(of: "-", with: "")) }
        let hasToday = listBackups().contains { url in
            url.lastPathComponent.hasPrefix("auto-") && ((try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate).map { Domain.todayString(now: $0) } ?? "") == today
        }
        if !existing && !hasToday {
            _ = try? makeBackup(kind: "auto")
        } else {
            refreshBackups()
        }
    }

    func runReminderPass() async {
        lastReminderCheck = Date()
        let hour = Calendar.current.component(.hour, from: Date())
        guard hour >= vault.settings.reminderHour else { return }
        for server in vault.servers where server.expiryReminder {
            guard let days = Domain.daysLeft(server), let slot = Domain.reminderSlot(daysLeft: days) else { continue }
            let expiry = Domain.parseDate(server.renewalDate).map { Domain.isoDay($0) } ?? server.renewalDate
            let key = Domain.reminderKey(serverId: server.id, expiry: expiry, slot: slot)
            if vault.reminderLog.sent[key] != nil { continue }
            if vault.settings.localRemindersEnabled {
                await sendLocalNotification(server: server)
            }
            if vault.settings.telegram.isConfigured {
                let ok = await TelegramClient.send(
                    token: vault.settings.telegram.botToken,
                    chatId: vault.settings.telegram.chatId,
                    text: TelegramFormat.expiryNotice(server: server)
                )
                if !ok { continue }
            }
            vault.reminderLog.sent[key] = ISO8601DateFormatter().string(from: Date())
        }
        persistSoon()
    }

    private func requestNotificationPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    private func sendLocalNotification(server: ServerRecord) async {
        let content = UNMutableNotificationContent()
        content.title = "VPS 到期提醒"
        content.body = "\(server.name) \(Domain.dueLabel(days: Domain.daysLeft(server), server: server))"
        content.sound = .default
        let request = UNNotificationRequest(identifier: server.id.uuidString + Domain.todayString(), content: content, trigger: nil)
        try? await UNUserNotificationCenter.current().add(request)
    }

    private func pollTelegram() async {
        let telegram = vault.settings.telegram
        guard telegram.isConfigured else { return }
        guard let updates = await TelegramClient.updates(token: telegram.botToken, offset: telegramOffset) else { return }
        for update in updates {
            telegramOffset = max(telegramOffset, update.id + 1)
            guard update.chatId == telegram.chatId, update.isPrivate, let command = TelegramFormat.parseCommand(update.text) else { continue }
            let reply: String
            switch command {
            case .check: reply = TelegramFormat.checkText(servers: vault.servers)
            case .due(let days): reply = TelegramFormat.dueText(servers: vault.servers, days: days)
            case .cost: reply = TelegramFormat.costText(servers: vault.servers, rates: rates)
            case .help: reply = TelegramFormat.helpText()
            }
            _ = await TelegramClient.send(token: telegram.botToken, chatId: telegram.chatId, text: reply)
        }
    }
}

enum TelegramClient {
    struct Update {
        var id: Int
        var chatId: String
        var text: String
        var isPrivate: Bool
    }

    static func send(token: String, chatId: String, text: String) async -> Bool {
        guard let url = URL(string: "https://api.telegram.org/bot\(token)/sendMessage") else { return false }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body: [String: Any] = ["chat_id": chatId, "text": text]
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        do {
            let (_, response) = try await URLSession.shared.data(for: request)
            return (response as? HTTPURLResponse)?.statusCode == 200
        } catch {
            return false
        }
    }

    static func updates(token: String, offset: Int) async -> [Update]? {
        guard var components = URLComponents(string: "https://api.telegram.org/bot\(token)/getUpdates") else { return nil }
        components.queryItems = [
            URLQueryItem(name: "timeout", value: "0"),
            URLQueryItem(name: "offset", value: String(offset)),
        ]
        guard let url = components.url else { return nil }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            guard
                let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                let result = json["result"] as? [[String: Any]]
            else { return nil }
            return result.compactMap { item in
                guard
                    let id = item["update_id"] as? Int,
                    let message = item["message"] as? [String: Any],
                    let chat = message["chat"] as? [String: Any],
                    let text = message["text"] as? String
                else { return nil }
                let chatId: String
                if let number = chat["id"] as? Int { chatId = String(number) }
                else if let number = chat["id"] as? Int64 { chatId = String(number) }
                else { return nil }
                let type = chat["type"] as? String ?? ""
                return Update(id: id, chatId: chatId, text: text, isPrivate: type == "private")
            }
        } catch {
            return nil
        }
    }
}
