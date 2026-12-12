import Foundation
import Security

/// The cloud fallback: a Settings switch plus an Anthropic API key, from the Keychain or built into the app.
/// A build with a key in Config/Secrets.xcconfig turns the switch on by default.
nonisolated enum CloudExtraction {
    static let enabledKey = "cloudExtraction"
    private static let keychainAccount = "anthropic-api-key"

    /// Claude, when the user turned it on and saved a key; otherwise nil.
    static var extractor: ClaudeExtractor? {
        guard isEnabled, let key = apiKey else { return nil }
        return ClaudeExtractor(apiKey: key)
    }

    static var isEnabled: Bool {
        UserDefaults.standard.object(forKey: enabledKey) as? Bool ?? (bundledKey != nil)
    }

    /// The key from Config/Secrets.xcconfig, via Info.plist; nil when the build has none.
    static var bundledKey: String? {
        builtInKey(Bundle.main.object(forInfoDictionaryKey: "AnthropicAPIKey") as? String)
    }

    /// An empty value or an unexpanded "$(ANTHROPIC_API_KEY)" means the build has no key.
    static func builtInKey(_ value: String?) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespaces),
              !trimmed.isEmpty, !trimmed.hasPrefix("$(") else { return nil }
        return trimmed
    }

    /// The key the user saved wins over the built-in one.
    static var apiKey: String? { keychainKey ?? bundledKey }

    private static var keychainKey: String? {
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
