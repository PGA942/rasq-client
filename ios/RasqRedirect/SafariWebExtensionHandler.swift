import Foundation
import SafariServices
import Security

/// Provides the Safari extension with the hosts of SNS accounts signed in to RASQ.
final class SafariWebExtensionHandler: NSObject, NSExtensionRequestHandling {
    func beginRequest(with context: NSExtensionContext) {
        let request = context.inputItems.first as? NSExtensionItem
        let message = request?.userInfo?[SFExtensionMessageKey] as? [String: Any]
        let response = NSExtensionItem()
        if message?["type"] as? String == "getHosts" {
            response.userInfo = [SFExtensionMessageKey: ["hosts": Self.readHosts()]]
        }
        context.completeRequest(returningItems: [response], completionHandler: nil)
    }

    private static func readHosts() -> [String] {
        guard let group = Bundle.main.object(forInfoDictionaryKey: "RASQSafariKeychainGroup") as? String else { return [] }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccessGroup as String: group,
            kSecAttrService as String: "rasq.safari_redirect",
            kSecAttrAccount as String: "hosts",
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var value: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &value) == errSecSuccess, let data = value as? Data else { return [] }
        return (try? JSONDecoder().decode([String].self, from: data)) ?? []
    }
}
