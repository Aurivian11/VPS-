import Foundation

public struct WidgetDueItem: Codable, Equatable, Sendable, Identifiable {
    public var id: UUID
    public var name: String
    public var renewalDate: String

    public init(id: UUID, name: String, renewalDate: String) {
        self.id = id
        self.name = name
        self.renewalDate = renewalDate
    }
}

public struct WidgetSnapshot: Codable, Equatable, Sendable {
    public var locked: Bool
    public var serverCount: Int
    public var monthlyCNY: Double
    public var dueSoon: [WidgetDueItem]
    public var updatedAt: Date

    public init(
        locked: Bool,
        serverCount: Int,
        monthlyCNY: Double,
        dueSoon: [WidgetDueItem],
        updatedAt: Date = Date()
    ) {
        self.locked = locked
        self.serverCount = serverCount
        self.monthlyCNY = monthlyCNY
        self.dueSoon = dueSoon
        self.updatedAt = updatedAt
    }

    public static func make(from vault: Vault, today: Date = Date()) -> WidgetSnapshot {
        if vault.settings.lockEnabled {
            return WidgetSnapshot(locked: true, serverCount: 0, monthlyCNY: 0, dueSoon: [], updatedAt: today)
        }
        let costs = Domain.calculateCosts(vault.servers, rates: vault.settings.rates)
        let due = vault.servers.compactMap { server -> (WidgetDueItem, Int)? in
            guard let days = Domain.daysLeft(server, today: today) else { return nil }
            return (WidgetDueItem(id: server.id, name: server.name, renewalDate: server.renewalDate), days)
        }
        .sorted { $0.1 < $1.1 }
        .prefix(6)
        .map(\.0)
        return WidgetSnapshot(
            locked: false,
            serverCount: vault.servers.count,
            monthlyCNY: costs.monthlyTotal,
            dueSoon: Array(due),
            updatedAt: today
        )
    }
}

public enum WidgetSnapshotStore {
    public static func write(_ snapshot: WidgetSnapshot, fileManager: FileManager = .default) throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(snapshot)
        let urls = [
            try VaultPaths.widgetSnapshotURL(fileManager: fileManager),
            VaultPaths.widgetContainerSnapshotURL(homeDirectory: realHomeDirectory(fileManager: fileManager)),
        ]
        for url in urls {
            try fileManager.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: url, options: .atomic)
            try fileManager.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
        }
    }

    public static func read(fileManager: FileManager = .default) -> WidgetSnapshot? {
        let candidates = [
            try? VaultPaths.widgetSnapshotURL(fileManager: fileManager),
            VaultPaths.widgetContainerSnapshotURL(homeDirectory: realHomeDirectory(fileManager: fileManager)),
        ].compactMap { $0 }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        for url in candidates {
            guard let data = try? Data(contentsOf: url),
                  let snapshot = try? decoder.decode(WidgetSnapshot.self, from: data) else { continue }
            return snapshot
        }
        return nil
    }

    private static func realHomeDirectory(fileManager: FileManager) -> URL {
        if let home = fileManager.homeDirectory(forUser: NSUserName()) {
            return home
        }
        return fileManager.homeDirectoryForCurrentUser
    }
}
