import Foundation
import Observation
import Security

struct CreditLedger: Codable, Equatable {
    var welcome = 10
    var grants: [String: Int] = [:]
    var revoked: Set<String> = []
    var spentShots: Set<String> = []
    var balance: Int { max(0, welcome + grants.filter { !revoked.contains($0.key) }.values.reduce(0, +) - spentShots.count) }
    mutating func grant(transaction: String, credits: Int, revoked isRevoked: Bool) {
        guard credits > 0 else { return }
        if isRevoked { revoked.insert(transaction) } else { grants[transaction] = credits }
    }
    mutating func spend(shot: String) throws {
        if spentShots.contains(shot) { return }
        guard balance > 0 else { throw WalletError.empty }
        spentShots.insert(shot)
    }
}

enum WalletError: LocalizedError, Equatable {
    case empty, inaccessible
    var errorDescription: String? {
        self == .empty ? "You’re out of photo credits. Add a pack to keep capturing." : "Your credit wallet could not be opened securely. Please try again after unlocking your iPhone."
    }
}

@MainActor @Observable
final class CreditWallet {
    private(set) var ledger = CreditLedger()
    private(set) var ready = false
    var message: String?
    private let service: String
    var balance: Int { ready ? ledger.balance : 0 }

    init(service: String = "com.cambud.credit-wallet.v1") { self.service = service; load() }
    private var query: [String: Any] { [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service, kSecAttrAccount as String: "local-wallet"] }
    func load() {
        do {
            var lookup = query
            lookup[kSecReturnData as String] = true
            var value: CFTypeRef?
            let status = SecItemCopyMatching(lookup as CFDictionary, &value)
            if status == errSecItemNotFound { try persist(CreditLedger()) }
            else {
                guard status == errSecSuccess, let data = value as? Data else { throw WalletError.inaccessible }
                ledger = try JSONDecoder().decode(CreditLedger.self, from: data)
            }
            ready = true
            message = nil
        } catch { ready = false; message = error.localizedDescription }
    }
    func deliver(transaction: String, credits: Int, revoked: Bool) throws {
        guard ready else { throw WalletError.inaccessible }
        var next = ledger
        next.grant(transaction: transaction, credits: credits, revoked: revoked)
        try persist(next)
    }
    func charge(shot: UUID) throws {
        guard ready else { throw WalletError.inaccessible }
        var next = ledger
        try next.spend(shot: shot.uuidString)
        try persist(next)
    }
    /// Saved shots are the recovery journal if the app exits between save and debit.
    func reconcile(_ shots: [Shot]) throws {
        guard ready else { throw WalletError.inaccessible }
        var next = ledger
        for shot in shots where shot.creditCharged == true { next.spentShots.insert(shot.id.uuidString) }
        if next != ledger { try persist(next) }
    }
    private func persist(_ next: CreditLedger) throws {
        let data = try JSONEncoder().encode(next)
        let update = [kSecValueData as String: data]
        let status = SecItemUpdate(query as CFDictionary, update as CFDictionary)
        if status == errSecItemNotFound {
            var insert = query
            insert[kSecValueData as String] = data
            insert[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
            guard SecItemAdd(insert as CFDictionary, nil) == errSecSuccess else { throw WalletError.inaccessible }
        } else if status != errSecSuccess { throw WalletError.inaccessible }
        ledger = next
    }
}
