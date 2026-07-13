import Foundation
import Security

enum KeychainStore {
    private static let service = "ai.underhang.UnderHang"

    static func loadValue(for account: String) -> String {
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

    static func saveValue(_ value: String, for account: String) {
        let data = Data(value.utf8)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]

        let attributes: [String: Any] = [
            kSecValueData as String: data
        ]

        let updateStatus = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if updateStatus == errSecSuccess {
            return
        }

        var addQuery = query
        addQuery[kSecValueData as String] = data
        _ = SecItemAdd(addQuery as CFDictionary, nil)
    }

    static func deleteValue(for account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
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
}

enum KeychainAccount {
    static let apiKey = "devin-api-key"
    static let orgID = "devin-org-id"
}
