import CryptoKit
import Foundation
import VPSButlerCore

enum LocalKeyStore {
    static func loadOrCreateKey() throws -> SymmetricKey {
        let url = try keyURL()
        if FileManager.default.fileExists(atPath: url.path) {
            let data = try Data(contentsOf: url)
            guard data.count == 32 else {
                throw DomainError.message("本机资料库密钥文件无效。")
            }
            return SymmetricKey(data: data)
        }
        let key = SymmetricKey(size: .bits256)
        let data = key.withUnsafeBytes { Data($0) }
        try data.write(to: url, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
        return key
    }

    private static func keyURL() throws -> URL {
        try VaultPaths.supportDirectory().appendingPathComponent("vault.key")
    }
}
