import Foundation
import OSLog
import Observation
import StoreKit

/// One-time "Remove Ads" purchase, StoreKit 2 only (no extra SDK, no receipt server).
///
/// - The ad-free state is cached in UserDefaults so ads never flash on launch for buyers, then
///   re-verified from `Transaction.currentEntitlements` (works offline, signed by the App Store).
/// - `Transaction.updates` is observed for purchases made elsewhere (other devices, Family
///   Sharing, Ask to Buy approvals) and for refunds, which revoke the entitlement.
@MainActor
@Observable
final class PurchaseManager {
    static let shared = PurchaseManager()

    /// Must match the product ID created in App Store Connect.
    static let removeAdsProductID = "com.nagasiddharthadonepudi.HabitTracker.removeads"
    private static let cacheKey = "purchases.isAdFree"

    var isAdFree: Bool {
        #if DEBUG
        if MarketingDemoSeeder.isActive { return true }
        #endif
        return _isAdFree
    }
    private var _isAdFree: Bool
    private(set) var removeAdsProduct: Product?
    private(set) var isWorking = false
    private(set) var isLoadingProduct = false
    /// True when the last loadProduct call returned no product or threw; cleared on retry.
    private(set) var productUnavailable = false
    /// User-facing message after a failed or pending purchase/restore.
    var message: String?

    @ObservationIgnored private var updatesTask: Task<Void, Never>?
    private let logger = Logger(subsystem: "com.nagasiddharthadonepudi.HabitTracker", category: "StoreKit")

    private init() {
        _isAdFree = UserDefaults.standard.bool(forKey: Self.cacheKey)
    }

    /// Call once at launch.
    func start() {
        #if DEBUG
        // In marketing demo mode isAdFree is always true; skip StoreKit to avoid
        // triggering Apple ID sign-in prompts in the simulator.
        if MarketingDemoSeeder.isActive { return }
        #endif
        guard updatesTask == nil else { return }
        updatesTask = Task { [weak self] in
            for await result in Transaction.updates {
                await self?.handle(result)
            }
        }
        Task {
            await refreshEntitlements()
            await loadProduct()
        }
    }

    func loadProduct() async {
        guard !isLoadingProduct else { return }
        isLoadingProduct = true
        productUnavailable = false
        defer { isLoadingProduct = false }
        do {
            let products = try await Product.products(for: [Self.removeAdsProductID])
            if let product = products.first {
                removeAdsProduct = product
            } else {
                logger.error("loadProduct: no products returned for ID \(Self.removeAdsProductID, privacy: .public)")
                productUnavailable = true
            }
        } catch let skError as StoreKitError {
            switch skError {
            case .networkError(let underlying):
                logger.error("loadProduct: network error — \(underlying.localizedDescription, privacy: .public)")
            default:
                logger.error("loadProduct: StoreKit error — \(skError.localizedDescription, privacy: .public)")
            }
            productUnavailable = true
        } catch {
            logger.error("loadProduct: unexpected error — \(error.localizedDescription, privacy: .public)")
            productUnavailable = true
        }
    }

    func purchaseRemoveAds() async {
        if removeAdsProduct == nil { await loadProduct() }
        guard let product = removeAdsProduct else { return }
        isWorking = true
        defer { isWorking = false }
        do {
            switch try await product.purchase() {
            case .success(let verification):
                await handle(verification)
                if isAdFree { Analytics.track(.removeAdsPurchased) }
            case .pending:
                message = "Your purchase is waiting for approval. Ads will disappear once it is approved."
            case .userCancelled:
                break
            @unknown default:
                break
            }
        } catch let skError as StoreKitError {
            logger.error("purchaseRemoveAds: StoreKit error — \(skError.localizedDescription, privacy: .public)")
            switch skError {
            case .networkError:
                message = "Purchase failed. Check your internet connection and try again."
            default:
                message = "Purchase failed. Try again later."
            }
        } catch {
            logger.error("purchaseRemoveAds: unexpected error — \(error.localizedDescription, privacy: .public)")
            message = "Purchase failed. Try again later."
        }
    }

    /// Restore Purchases (App Store Review requires it for non-consumables).
    func restore() async {
        isWorking = true
        defer { isWorking = false }
        do {
            try await AppStore.sync()
        } catch let skError as StoreKitError {
            logger.error("restore: StoreKit error — \(skError.localizedDescription, privacy: .public)")
            switch skError {
            case .networkError:
                message = "Restore failed. Check your internet connection and try again."
            default:
                message = "Restore failed. Try again later."
            }
            return
        } catch {
            logger.error("restore: unexpected error — \(error.localizedDescription, privacy: .public)")
            message = "Restore failed. Try again later."
            return
        }
        await refreshEntitlements()
        if isAdFree {
            Analytics.track(.removeAdsRestored)
        } else {
            message = "No previous Remove Ads purchase was found for this Apple Account."
        }
    }

    func refreshEntitlements() async {
        var owned = false
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result,
               transaction.productID == Self.removeAdsProductID,
               transaction.revocationDate == nil {
                owned = true
            }
        }
        setAdFree(owned)
    }

    private func handle(_ result: VerificationResult<Transaction>) async {
        // Unverified transactions are ignored: they didn't come from the App Store.
        guard case .verified(let transaction) = result else { return }
        if transaction.productID == Self.removeAdsProductID {
            await refreshEntitlements()
        }
        await transaction.finish()
    }

    private func setAdFree(_ value: Bool) {
        guard value != _isAdFree else { return }
        _isAdFree = value
        UserDefaults.standard.set(value, forKey: Self.cacheKey)
    }

    #if DEBUG
    /// For use in unit tests only — resets in-memory and cached state.
    func _resetForTesting() {
        _isAdFree = false
        message = nil
        removeAdsProduct = nil
        productUnavailable = false
        UserDefaults.standard.removeObject(forKey: Self.cacheKey)
    }
    #endif
}
