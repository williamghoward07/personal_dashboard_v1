import Foundation
import Security

public protocol SessionStorage: Sendable {
    func load() throws -> StudySession?
    func save(_ session: StudySession?) throws
}

/// Keychain, this device only: never in iCloud Keychain or a backup.
public struct KeychainSessionStorage: SessionStorage {
    let service: String, accessGroup: String?
    public init(service: String, accessGroup: String? = nil) { self.service = service; self.accessGroup = accessGroup }

    private func query(dataProtection: Bool) -> [CFString: Any] {
        var q: [CFString: Any] = [kSecClass: kSecClassGenericPassword, kSecAttrService: service, kSecAttrAccount: "session",
                                  kSecAttrSynchronizable: false]
        if let accessGroup { q[kSecAttrAccessGroup] = accessGroup }
        if dataProtection { q[kSecUseDataProtectionKeychain] = true }
        return q
    }

    /// A Mac app without a provisioning profile is refused the data protection keychain, so it falls back to the login keychain.
    private func run(_ body: ([CFString: Any]) -> OSStatus) -> OSStatus {
        let status = body(query(dataProtection: true))
        #if os(macOS)
        if status == errSecMissingEntitlement { return body(query(dataProtection: false)) }
        #endif
        return status
    }

    public func load() throws -> StudySession? {
        var out: CFTypeRef?
        let status = run { SecItemCopyMatching($0.merging([kSecReturnData: true, kSecMatchLimit: kSecMatchLimitOne]) { $1 } as CFDictionary, &out) }
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = out as? Data else { throw KeychainError(status: status) }
        return try? JSONDecoder().decode(StudySession.self, from: data)
    }

    public func save(_ session: StudySession?) throws {
        guard let session else {
            let status = run { SecItemDelete($0 as CFDictionary) }
            guard status == errSecSuccess || status == errSecItemNotFound else { throw KeychainError(status: status) }
            return
        }
        let values: [CFString: Any] = [kSecValueData: try JSONEncoder().encode(session),
                                       kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]
        var status = run { SecItemUpdate($0 as CFDictionary, values as CFDictionary) }
        if status == errSecItemNotFound { status = run { SecItemAdd($0.merging(values) { $1 } as CFDictionary, nil) } }
        guard status == errSecSuccess else { throw KeychainError(status: status) }
    }
}

public struct KeychainError: Error, LocalizedError {
    public let status: OSStatus
    public var errorDescription: String? { "Couldn't use the keychain (\(SecCopyErrorMessageString(status, nil) as String? ?? "\(status)"))." }
}

public final class MemorySessionStorage: SessionStorage, @unchecked Sendable {
    private let lock = NSLock()
    private var session: StudySession?
    public init(_ session: StudySession? = nil) { self.session = session }
    public func load() -> StudySession? { lock.withLock { session } }
    public func save(_ session: StudySession?) { lock.withLock { self.session = session } }
}
