import Foundation
import RevenueCat

struct Offer: Identifiable, Equatable { var id: String, name: String, price: String, note: String? }

/// 구독 가게. 한 사람이 사면 서버가 두 사람 모두에게 열어 준다
@MainActor protocol Shop: AnyObject {
    func enter(_ user: UUID)
    func leave()
    func offers() async throws -> [Offer]
    /// 산 구독이 끝나는 때. 그만두면 nil
    func buy(_ id: String) async throws -> Date?
    /// 전에 산 구독을 찾는다. 없으면 nil
    func restore() async throws -> Date?
}

@MainActor final class CatShop: Shop {
    private var packages: [Package] = []
    init(key: String, user: UUID?) { Purchases.logLevel = .error; Purchases.configure(withAPIKey: key, appUserID: user?.uuidString.lowercased()) }

    func enter(_ user: UUID) { Task { _ = try? await Purchases.shared.logIn(user.uuidString.lowercased()) } }
    func leave() { Task { _ = try? await Purchases.shared.logOut() } }
    func offers() async throws -> [Offer] {
        packages = try await Purchases.shared.offerings().current?.availablePackages ?? []
        return packages.compactMap { p -> Offer? in
            switch p.packageType {
            case .monthly: return Offer(id: p.identifier, name: "한 달", price: p.storeProduct.localizedPriceString, note: nil)
            case .annual: return Offer(id: p.identifier, name: "1년", price: p.storeProduct.localizedPriceString, note: p.storeProduct.localizedPricePerMonth.map { "한 달에 \($0)" })
            default: return nil
            }
        }
    }
    func buy(_ id: String) async throws -> Date? {
        guard let p = packages.first(where: { $0.identifier == id }) else { return nil }
        let r = try await Purchases.shared.purchase(package: p)
        return r.userCancelled ? nil : until(r.customerInfo)
    }
    func restore() async throws -> Date? { until(try await Purchases.shared.restorePurchases()) }
    private func until(_ c: CustomerInfo) -> Date? { c.entitlements["pro"].flatMap { $0.isActive ? $0.expirationDate ?? .distantFuture : nil } }
}
