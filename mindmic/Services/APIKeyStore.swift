import Foundation
import Security
import os

/// Where secrets are kept. The tests use one in memory.
protocol KeyVault {
    func read(_ account: String) throws -> String?
    func write(_ value: String, for account: String) throws
    func remove(_ account: String) throws
}

struct KeychainError: LocalizedError {
    let status: OSStatus
    var errorDescription: String? {
        (SecCopyErrorMessageString(status, nil) as String?) ?? "Keychain error \(status)"
    }
}

/// The user's login keychain.
struct KeychainVault: KeyVault {
    let service: String

    /// Whether a key saved by this build can be read by the next one.
    ///
    /// macOS ties an item to the Apple team that signed the app. Without a team it ties it to that exact build,
    /// and asks for the password of the Mac after every update.
    static var survivesUpdates: Bool {
        var code: SecCode?
        guard SecCodeCopySelf([], &code) == errSecSuccess, let code else { return false }
        var file: SecStaticCode?
        guard SecCodeCopyStaticCode(code, [], &file) == errSecSuccess, let file else { return false }
        var info: CFDictionary?
        guard SecCodeCopySigningInformation(file, SecCSFlags(rawValue: kSecCSSigningInformation), &info) == errSecSuccess else { return false }
        let team = (info as? [String: Any])?[kSecCodeInfoTeamIdentifier as String] as? String
        return team?.isEmpty == false
    }

    private func query(_ account: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
    }

    func read(_ account: String) throws -> String? {
        var search = query(account)
        search[kSecReturnData as String] = true
        var found: CFTypeRef?
        let status = SecItemCopyMatching(search as CFDictionary, &found)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = found as? Data else { throw KeychainError(status: status) }
        let value = String(decoding: data, as: UTF8.self)
        return value.isEmpty ? nil : value
    }

    func write(_ value: String, for account: String) throws {
        let data = Data(value.utf8)
        var status = SecItemUpdate(query(account) as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        if status == errSecItemNotFound {
            var item = query(account)
            item[kSecValueData as String] = data
            item[kSecAttrLabel as String] = "Mindmic API key (\(account))"
            status = SecItemAdd(item as CFDictionary, nil)
        }
        guard status == errSecSuccess else { throw KeychainError(status: status) }
    }

    func remove(_ account: String) throws {
        let status = SecItemDelete(query(account) as CFDictionary)
        if status == errSecSuccess || status == errSecItemNotFound { return }
        // macOS lets only the build that made an item delete it, but every build with the same signature may change it.
        try write("", for: account)
    }
}

/// The API keys of all services, kept in the macOS Keychain.
///
/// Older versions kept them in the settings file under "<service>APIKey". Those are moved over the first time,
/// and each one is only taken out of the settings after it was read back from the Keychain.
/// Builds without an Apple team keep using the settings file, see `KeychainVault.survivesUpdates`.
final class APIKeyStore {
    static let shared: APIKeyStore = {
        let service = "\(Bundle.main.bundleIdentifier ?? "com.rohitk.mindmic").apikeys"
        let store = APIKeyStore(vault: KeychainVault.survivesUpdates ? KeychainVault(service: service) : nil, settings: .standard)
        store.moveKeysOutOfSettings()
        store.onKeychainRefusal = {
            Task { @MainActor in
                NotificationManager.shared.showNotification(
                    title: "macOS refused the Keychain. Your key works, but stays in the settings file for now.",
                    type: .warning,
                    duration: 8
                )
            }
        }
        return store
    }()

    private static let customModelPrefix = "CustomModel."

    /// Nil when keys stay in the settings file.
    private let vault: KeyVault?
    private let settings: UserDefaults
    private let logger = Logger(subsystem: "com.rohitk.Mindmic", category: "APIKeyStore")
    private let lock = NSLock()
    /// What is known already, so that drawing a list doesn't ask the Keychain each time. The inner nil means "no key".
    private var known: [String: String?] = [:]

    /// Called when a new key could not be put in the Keychain.
    var onKeychainRefusal: (() -> Void)?

    init(vault: KeyVault?, settings: UserDefaults) {
        self.vault = vault
        self.settings = settings
    }

    static func account(forCustomModel id: UUID) -> String { customModelPrefix + id.uuidString }

    /// The key of a service, or nil if there is none. Never an empty text.
    func key(for account: String) -> String? {
        lock.withLock {
            if let known = known[account] { return known }
            var key = keyInSettings(account)
            if key == nil, let vault {
                do {
                    key = try vault.read(account)
                } catch {
                    logger.error("Could not read the key for \(account, privacy: .public): \(error.localizedDescription, privacy: .public)")
                }
            }
            known[account] = .some(key)
            return key
        }
    }

    /// Saves a key. If the Keychain refuses it, the key stays in the settings file and is moved at the next start.
    /// - Returns: Whether the key is where it belongs.
    @discardableResult
    func set(_ key: String, for account: String) -> Bool {
        guard !key.isEmpty else {
            remove(account)
            return true
        }
        let isInPlace = lock.withLock {
            if known[account] == .some(key), keyInSettings(account) == nil { return true }
            known[account] = .some(key)
            if store(key, for: account) {
                settings.removeObject(forKey: settingsName(account))
                return true
            }
            settings.set(key, forKey: settingsName(account))
            return vault == nil
        }
        if !isInPlace { onKeychainRefusal?() }
        return isInPlace
    }

    func remove(_ account: String) {
        lock.withLock {
            known[account] = .some(nil)
            settings.removeObject(forKey: settingsName(account))
            do {
                try vault?.remove(account)
            } catch {
                logger.error("Could not remove the key for \(account, privacy: .public): \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    func moveKeysOutOfSettings() {
        lock.withLock {
            let customModels = settings.dictionaryRepresentation().keys
                .filter { $0.hasPrefix(Self.customModelPrefix) && $0.hasSuffix("APIKey") }
                .map { String($0.dropLast("APIKey".count)) }
            for account in AIProvider.allCases.map(\.rawValue) + customModels {
                // A key in the settings is always the newer one: an older version of the app wrote it.
                guard let key = keyInSettings(account), store(key, for: account) else { continue }
                settings.removeObject(forKey: settingsName(account))
                known[account] = .some(key)
                logger.notice("Moved the key for \(account, privacy: .public) to the Keychain")
            }
        }
    }

    /// Writes and reads back, so nothing is given up for a key that can't be read again.
    private func store(_ key: String, for account: String) -> Bool {
        guard let vault else { return false }
        do {
            try vault.write(key, for: account)
            return try vault.read(account) == key
        } catch {
            logger.error("Could not save the key for \(account, privacy: .public): \(error.localizedDescription, privacy: .public)")
            return false
        }
    }

    private func settingsName(_ account: String) -> String { "\(account)APIKey" }

    private func keyInSettings(_ account: String) -> String? {
        guard let key = settings.string(forKey: settingsName(account)), !key.isEmpty else { return nil }
        return key
    }
}
