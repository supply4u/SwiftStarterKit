import Foundation
import Observation
import StoreKit

/// StoreKit 2 manager for the SwiftStarterKit Pro non-consumable IAP.
@MainActor
@Observable
final class ProStoreManager {
    static let proProductID = "com.jarrod.SwiftStarterKit.pro"

    private(set) var product: Product?
    private(set) var isPurchasing = false
    private(set) var statusMessage: String?

    func loadProduct() async {
        do {
            let products = try await Product.products(for: [Self.proProductID])
            product = products.first
        } catch {
            product = nil
        }
    }

    func hasActiveProEntitlement() async -> Bool {
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result,
               transaction.productID == Self.proProductID,
               transaction.revocationDate == nil {
                return true
            }
        }
        return false
    }

    func observeTransactions(onUnlock: @escaping @MainActor () -> Void) async {
        for await result in Transaction.updates {
            if case .verified(let transaction) = result,
               transaction.productID == Self.proProductID {
                await transaction.finish()
                if transaction.revocationDate == nil {
                    onUnlock()
                }
            }
        }
    }

    func purchasePro() async -> Bool {
        guard let product else {
            statusMessage = "StoreKit product unavailable. Ensure SwiftStarterKit.storekit is selected in your Run scheme."
            return false
        }
        isPurchasing = true
        defer { isPurchasing = false }

        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                if case .verified(let transaction) = verification {
                    await transaction.finish()
                    statusMessage = "SwiftStarterKit Pro unlocked!"
                    return true
                }
                statusMessage = "Purchase could not be verified."
                return false
            case .userCancelled:
                return false
            case .pending:
                statusMessage = "Purchase is pending approval."
                return false
            @unknown default:
                return false
            }
        } catch {
            statusMessage = error.localizedDescription
            return false
        }
    }

    func restorePurchases() async -> Bool {
        try? await AppStore.sync()
        if await hasActiveProEntitlement() {
            statusMessage = "Pro purchase restored!"
            return true
        }
        statusMessage = "No previous Pro purchase found."
        return false
    }
}
