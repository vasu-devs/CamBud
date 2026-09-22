import StoreKit
import Observation

@MainActor @Observable
final class PurchaseStore {
    static let productID = "com.cambud.pro.lifetime"
    static let packs = ["com.cambud.photos.50": 50, "com.cambud.photos.200": 200]
    let wallet: CreditWallet
    var products: [Product] = []
    var product: Product? { products.first { $0.id == Self.productID } }
    var isPro = false
    var busy = false
    var loading = false
    var message: String?
    var canCapture: Bool { wallet.ready && (isPro || wallet.balance > 0) }
    var hasPoseAccess: Bool { isPro || wallet.ledger.grants.contains { !wallet.ledger.revoked.contains($0.key) } }
    private var updates: Task<Void, Never>?

    init(wallet: CreditWallet? = nil) {
        self.wallet = wallet ?? CreditWallet()
        updates = Task { [weak self] in
            for await result in Transaction.updates {
                guard let self else { return }
                do { try await self.deliver(result) }
                catch { self.message = error.localizedDescription }
            }
        }
    }
    deinit { updates?.cancel() }

    func load() async {
        guard !loading else { return }
        loading = true
        defer { loading = false }
        await refreshEntitlements()
        for await transaction in Transaction.unfinished {
            do { try await deliver(transaction) }
            catch { message = error.localizedDescription }
        }
        do { products = try await Product.products(for: Array(Self.packs.keys) + [Self.productID]) }
        catch { message = "Could not load App Store prices. You can still use your existing credits." }
    }
    func refreshEntitlements() async {
        var entitled = false
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result,
                  transaction.productID == Self.productID,
                  transaction.revocationDate == nil,
                  !transaction.isUpgraded,
                  transaction.expirationDate.map({ $0 > Date() }) ?? true else { continue }
            entitled = true
        }
        isPro = entitled
    }
    private func deliver(_ result: VerificationResult<Transaction>) async throws {
        guard case .verified(let transaction) = result else { throw PurchaseError.unverified }
        if let count = Self.packs[transaction.productID] {
            // Persist the idempotent grant before finishing. Failed writes are redelivered.
            try wallet.deliver(transaction: String(transaction.id), credits: count, revoked: transaction.revocationDate != nil)
        } else if transaction.productID == Self.productID {
            await refreshEntitlements()
        } else { return }
        await transaction.finish()
    }
    func purchase(_ selected: Product) async {
        guard !busy, wallet.ready else { return }
        busy = true
        defer { busy = false }
        do {
            switch try await selected.purchase() {
            case .success(let result): try await deliver(result)
            case .pending: message = "Your purchase is waiting for approval. Credits arrive after approval."
            case .userCancelled: break
            @unknown default: message = "Purchase status is unavailable. Check again before retrying."
            }
        } catch { message = "Purchase not delivered yet: \(error.localizedDescription)" }
    }
    func purchase() async { if let product { await purchase(product) } }
    func restore() async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        do {
            try await AppStore.sync()
            await refreshEntitlements()
            message = isPro ? "Studio access restored." : "No Studio purchase found. Photo packs are consumables; this device keeps their remaining balance."
        } catch { message = "Restore failed. Check your App Store connection and try again." }
    }
}

enum PurchaseError: LocalizedError {
    case unverified
    var errorDescription: String? { "Apple could not verify this purchase. No credits were added." }
}
