import Foundation
import Security

enum KeychainStore {
    private static let service = "ai.underhang.UnderHang"
    private static let appSupportFolder = "UnderHang"
    private static let credentialsFilename = "credentials.json"
    private static let directoryPermissions = NSNumber(value: 0o700)
    private static let filePermissions = NSNumber(value: 0o600)

    private static let cacheLock = NSLock()
    private static var cache: [String: String] = [:]
    private static var cacheLoaded = false

    static func loadValue(for account: String) -> String {
        cacheLock.lock()
        defer { cacheLock.unlock() }

        loadCacheIfNeeded()
        return cache[account] ?? ""
    }

    static func saveValue(_ value: String, for account: String) {
        cacheLock.lock()
        defer { cacheLock.unlock() }

        loadCacheIfNeeded()
        cache[account] = value
        writeCache()
    }

    static func deleteValue(for account: String) {
        cacheLock.lock()
        defer { cacheLock.unlock() }

        loadCacheIfNeeded()
        cache.removeValue(forKey: account)
        writeCache()
    }

    static func hasValue(for account: String) -> Bool {
        !loadValue(for: account).isEmpty
    }

    static var hasDevinCredentials: Bool {
        hasValue(for: KeychainAccount.apiKey) && hasValue(for: KeychainAccount.orgID)
    }

    static var hasDevinAPIKey: Bool {
        hasValue(for: KeychainAccount.apiKey)
    }

    private static func loadCacheIfNeeded() {
        guard !cacheLoaded else { return }

        let fileManager = FileManager.default
        let fileURL = credentialsFileURL()
        if let fileURL, fileManager.fileExists(atPath: fileURL.path) {
            cache = readFile(at: fileURL)
            try? fileManager.setAttributes(
                [.posixPermissions: filePermissions],
                ofItemAtPath: fileURL.path
            )
        } else {
            cache = migratedKeychainValues()
            if fileURL != nil {
                writeCache()
            }
        }

        cacheLoaded = true
    }

    private static func credentialsFileURL() -> URL? {
        let fileManager = FileManager.default
        guard let applicationSupportURL = try? fileManager.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        ) else {
            return nil
        }

        let directoryURL = applicationSupportURL.appendingPathComponent(
            appSupportFolder,
            isDirectory: true
        )
        do {
            try fileManager.createDirectory(
                at: directoryURL,
                withIntermediateDirectories: true
            )
            try fileManager.setAttributes(
                [.posixPermissions: directoryPermissions],
                ofItemAtPath: directoryURL.path
            )
        } catch {
            return nil
        }

        return directoryURL.appendingPathComponent(credentialsFilename)
    }

    private static func readFile(at url: URL) -> [String: String] {
        guard let data = try? Data(contentsOf: url),
              let values = try? JSONDecoder().decode([String: String].self, from: data) else {
            return [:]
        }
        return values
    }

    private static func writeCache() {
        guard let fileURL = credentialsFileURL() else { return }

        do {
            let data = try JSONEncoder().encode(cache)
            try data.write(to: fileURL, options: .atomic)
            try FileManager.default.setAttributes(
                [.posixPermissions: filePermissions],
                ofItemAtPath: fileURL.path
            )
        } catch {
            // Keep the in-memory value available even if persistence fails.
        }
    }

    private static func migratedKeychainValues() -> [String: String] {
        var values: [String: String] = [:]
        for account in [KeychainAccount.apiKey, KeychainAccount.orgID] {
            let value = readKeychain(for: account)
            if !value.isEmpty {
                values[account] = value
            }
        }
        return values
    }

    private static func readKeychain(for account: String) -> String {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess,
              let data = item as? Data,
              let string = String(data: data, encoding: .utf8) else {
            return ""
        }
        return string
    }
}

enum KeychainAccount {
    static let apiKey = "devin-api-key"
    static let orgID = "devin-org-id"
}
