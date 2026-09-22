import XCTest
import StoreKitTest
import StoreKit
import Security
@testable import CamBud

final class StoreKitTests: XCTestCase {
    @MainActor func testVerifiedPackDeliversExactlyFiftyCredits() async throws {
        let session = try SKTestSession(configurationFileNamed: "CamBud")
        session.resetToDefaultState()
        session.disableDialogs = true
        session.clearTransactions()
        let service = "com.cambud.tests.\(UUID().uuidString)"
        defer {
            session.clearTransactions()
            SecItemDelete([kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service] as CFDictionary)
        }
        let wallet = CreditWallet(service: service)
        XCTAssertTrue(wallet.ready)
        let store = PurchaseStore(wallet: wallet)
        await store.load()
        XCTAssertEqual(Set(store.products.map(\.id)), Set(Array(PurchaseStore.packs.keys) + [PurchaseStore.productID]))
        _ = try await session.buyProduct(identifier: "com.cambud.photos.50")
        for _ in 0..<30 where wallet.balance != 60 { try await Task.sleep(for: .milliseconds(100)); await store.load() }
        XCTAssertEqual(wallet.balance, 60)
        await store.load()
        XCTAssertEqual(wallet.balance, 60, "Replaying unfinished transactions must not double-credit")
        let reopened = CreditWallet(service: service)
        XCTAssertEqual(reopened.balance, 60)
        let shot = Shot(id: UUID(), date: Date(), pose: "Test", scene: "City", filename: "test.jpg", creditCharged: true)
        try reopened.reconcile([shot])
        try reopened.reconcile([shot])
        XCTAssertEqual(reopened.balance, 59, "Saved-photo recovery is idempotent")
    }
}
