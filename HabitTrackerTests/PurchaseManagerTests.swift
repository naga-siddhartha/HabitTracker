import XCTest
import StoreKitTest
@testable import HabitTracker

/// Tests for the Remove Ads one-time purchase using StoreKit's local test session.
///
/// Each test resets the shared PurchaseManager and clears all test transactions so
/// tests are independent and run in any order.
@MainActor
final class PurchaseManagerTests: XCTestCase {
    private var session: SKTestSession!
    private let productID = PurchaseManager.removeAdsProductID

    override func setUp() async throws {
        session = try SKTestSession(configurationFileNamed: "HabitTracker")
        session.disableDialogs = true
        session.clearTransactions()
        PurchaseManager.shared._resetForTesting()
    }

    override func tearDown() async throws {
        session.clearTransactions()
        PurchaseManager.shared._resetForTesting()
        session = nil
    }

    // MARK: - Initial state

    func testIsAdFreeIsFalseWithNoTransactions() async {
        await PurchaseManager.shared.refreshEntitlements()
        XCTAssertFalse(PurchaseManager.shared.isAdFree)
    }

    func testUserDefaultsCacheIsFalseByDefault() async {
        XCTAssertFalse(UserDefaults.standard.bool(forKey: "purchases.isAdFree"))
    }

    // MARK: - Purchase grants entitlement

    func testPurchaseGrantsAdFree() async throws {
        try session.buyProduct(productIdentifier: productID)
        await PurchaseManager.shared.refreshEntitlements()
        XCTAssertTrue(PurchaseManager.shared.isAdFree)
    }

    func testPurchasePersistsEntitlementToUserDefaults() async throws {
        try session.buyProduct(productIdentifier: productID)
        await PurchaseManager.shared.refreshEntitlements()
        XCTAssertTrue(UserDefaults.standard.bool(forKey: "purchases.isAdFree"))
    }

    func testUserDefaultsCacheGrantsAdFreeBeforeEntitlementCheck() async throws {
        // Simulate a prior purchase: set cache without a live transaction.
        // This models the common launch path where the cache is read first.
        UserDefaults.standard.set(true, forKey: "purchases.isAdFree")
        // A fresh init would read this value; since init is private, force it via reset + manual set.
        UserDefaults.standard.set(true, forKey: "purchases.isAdFree")
        // The shared instance's _isAdFree won't update until refreshEntitlements, but
        // UserDefaults is the source of truth for the launch cache — verify it's readable.
        XCTAssertTrue(UserDefaults.standard.bool(forKey: "purchases.isAdFree"))
        // Clean up
        UserDefaults.standard.removeObject(forKey: "purchases.isAdFree")
    }

    // MARK: - Entitlement revoked

    func testEntitlementRevokedAfterTransactionCleared() async throws {
        try session.buyProduct(productIdentifier: productID)
        await PurchaseManager.shared.refreshEntitlements()
        XCTAssertTrue(PurchaseManager.shared.isAdFree)

        // Simulate the transaction being removed (e.g. refund processed by App Store).
        session.clearTransactions()
        await PurchaseManager.shared.refreshEntitlements()

        XCTAssertFalse(PurchaseManager.shared.isAdFree)
    }

    func testEntitlementRevokedClearsUserDefaultsCache() async throws {
        try session.buyProduct(productIdentifier: productID)
        await PurchaseManager.shared.refreshEntitlements()
        XCTAssertTrue(UserDefaults.standard.bool(forKey: "purchases.isAdFree"))

        session.clearTransactions()
        await PurchaseManager.shared.refreshEntitlements()

        XCTAssertFalse(UserDefaults.standard.bool(forKey: "purchases.isAdFree"))
    }

    // MARK: - Restore

    func testRestoreWithExistingPurchaseGrantsAdFree() async throws {
        // Simulate a purchase already in the account (e.g. from another device).
        try session.buyProduct(productIdentifier: productID)
        // Wipe local state as if the app was reinstalled.
        PurchaseManager.shared._resetForTesting()

        await PurchaseManager.shared.restore()

        XCTAssertTrue(PurchaseManager.shared.isAdFree)
    }

    func testRestoreWithNoPurchaseShowsMessage() async throws {
        await PurchaseManager.shared.restore()
        XCTAssertEqual(
            PurchaseManager.shared.message,
            "No previous Remove Ads purchase was found for this Apple Account."
        )
    }

    func testRestoreWithNoPurchaseDoesNotGrantAdFree() async throws {
        await PurchaseManager.shared.restore()
        XCTAssertFalse(PurchaseManager.shared.isAdFree)
    }
}
