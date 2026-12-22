import CryptoKit
import Foundation

public enum VaultCrypto {
    public static func seal(_ vault: Vault, key: SymmetricKey) throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        let plaintext = try encoder.encode(vault)
        let sealed = try AES.GCM.seal(plaintext, using: key)
        guard let combined = sealed.combined else {
            throw DomainError.message("无法加密资料库。")
        }
        return combined
    }

    public static func open(_ data: Data, key: SymmetricKey) throws -> Vault {
        let box = try AES.GCM.SealedBox(combined: data)
        let plaintext = try AES.GCM.open(box, using: key)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(Vault.self, from: plaintext)
    }

    public static func preview(_ data: Data, key: SymmetricKey) throws -> BackupManifest {
        let vault = try open(data, key: key)
        return BackupManifest(
            kind: "preview",
            serverCount: vault.servers.count,
            commandCount: vault.commands.count
        )
    }
}

public enum VaultPaths {
    public static func supportDirectory(fileManager: FileManager = .default) throws -> URL {
        let root = try fileManager.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        ).appendingPathComponent("VPSButler", isDirectory: true)
        try fileManager.createDirectory(at: root, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: root.appendingPathComponent("backups", isDirectory: true), withIntermediateDirectories: true)
        return root
    }

    public static func vaultURL(fileManager: FileManager = .default) throws -> URL {
        try supportDirectory(fileManager: fileManager).appendingPathComponent("workspace.vault")
    }

    public static func backupsDirectory(fileManager: FileManager = .default) throws -> URL {
        try supportDirectory(fileManager: fileManager).appendingPathComponent("backups", isDirectory: true)
    }

    public static func widgetSnapshotURL(fileManager: FileManager = .default) throws -> URL {
        try supportDirectory(fileManager: fileManager).appendingPathComponent("widget-snapshot.json")
    }

    public static func widgetContainerSnapshotURL(homeDirectory: URL = FileManager.default.homeDirectoryForCurrentUser) -> URL {
        homeDirectory
            .appendingPathComponent("Library/Containers/local.vpsbutler.app.widget/Data/Library/Application Support/VPSButler", isDirectory: true)
            .appendingPathComponent("widget-snapshot.json")
    }
}
