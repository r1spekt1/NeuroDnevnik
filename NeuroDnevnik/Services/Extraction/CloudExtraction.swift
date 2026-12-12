import Foundation
import Security

/// The opt-in cloud fallback: a Settings switch plus an Anthropic API key in the Keychain.
nonisolated enum CloudExtraction {
    static let enabledKey = "cloudExtraction"
    private static let keychainAccount = "anthropic-api-key"

    /// Claude, when the user turned it on and saved a key; otherwise nil.
    static var extractor: ClaudeExtractor? {
        guard UserDefaults.standard.bool(forKey: enabledKey), let key = apiKey else { return nil }
        return ClaudeExtractor(apiKey: key)
    }

    static var apiKey: String? {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                    kSecAttrAccount as String: keychainAccount,
                                    kSecReturnData as String: true]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data, let key = String(data: data, encoding: .utf8), !key.isEmpty else { return nil }
        return key
    }

    /// Saves the key; an empty string removes it.
    static func setAPIKey(_ key: String) {
        let match: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                    kSecAttrAccount as String: keychainAccount]
        SecItemDelete(match as CFDictionary)
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        var add = match
        add[kSecValueData as String] = Data(trimmed.utf8)
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(add as CFDictionary, nil)
    }
}
