// StoreService.swift
// StoreKit 2: the Pro subscription (monthly, yearly with a 7-day trial), the skin pack,
// the Storm Peaks level pack and coin bundles. Product ids follow GameConstants.Products.
// Until the products exist in App Store Connect, the store screens show "not available yet".

import Foundation
import StoreKit

final class StoreService: ObservableObject {
    static let skinPack = "skins.knightqueen"
    static let levelPack = "levels.stormpeaks"
    static let coinBundles: [(id: String, coins: Int)] = [("coins.small", 500), ("coins.medium", 1200), ("coins.large", 3500)]
    static let allIds: [String] = [Products.proMonthly, Products.proYearly, skinPack, levelPack] + coinBundles.map { $0.id }

    @Published private(set) var products: [String: Product] = [:]
    @Published private(set) var subscribed = false
    @Published private(set) var ownedPacks: Set<String> = []
    @Published private(set) var loaded = false
    @Published private(set) var busy = false
    @Published var message: String?

    private var updates: Task<Void, Never>?

    var isPro: Bool { subscribed || LaunchConfig.forcePro || (LaunchConfig.isTestBuild && SaveStore.shared.data.isProDebug) }

    init(loadNow: Bool = true) {
        guard loadNow, !LaunchConfig.isUITest else { loaded = true; return }
        updates = Task { [weak self] in
            for await result in Transaction.updates {
                if case .verified(let t) = result { await t.finish() }
                await self?.refreshEntitlements()
            }
        }
        Task { [weak self] in await self?.load() }
    }

    deinit { updates?.cancel() }

    @MainActor
    func load() async {
        do {
            let list = try await Product.products(for: StoreService.allIds)
            products = Dictionary(uniqueKeysWithValues: list.map { ($0.id, $0) })
        } catch {
            products = [:]
        }
        loaded = true
        await refreshEntitlements()
    }

    @MainActor
    func refreshEntitlements() async {
        var pro = false
        var packs: Set<String> = []
        for await result in Transaction.currentEntitlements {
            guard case .verified(let t) = result, t.revocationDate == nil else { continue }
            if t.productType == .autoRenewable { pro = true } else if t.productType == .nonConsumable { packs.insert(t.productID) }
        }
        subscribed = pro
        ownedPacks = packs
        if packs.contains(StoreService.skinPack) {
            SaveStore.shared.update { $0.ownedSkins.formUnion(["flare.lavaknight", "frost.icequeen"]) }
        }
    }

    func price(_ id: String) -> String? { products[id]?.displayPrice }

    @MainActor
    func buy(_ id: String) async -> Bool {
        guard let product = products[id] else {
            message = "Purchases are not available in this test build yet."
            return false
        }
        busy = true
        defer { busy = false }
        do {
            switch try await product.purchase() {
            case .success(let verification):
                guard case .verified(let t) = verification else { message = "The purchase could not be verified."; return false }
                if let bundle = StoreService.coinBundles.first(where: { $0.id == id }) {
                    SaveStore.shared.update { $0.coins += bundle.coins }
                }
                await t.finish()
                await refreshEntitlements()
                return true
            case .userCancelled, .pending:
                return false
            @unknown default:
                return false
            }
        } catch {
            message = error.localizedDescription
            return false
        }
    }

    @MainActor
    func restore() async {
        busy = true
        defer { busy = false }
        do {
            try await AppStore.sync()
            await refreshEntitlements()
            message = subscribed || !ownedPacks.isEmpty ? "Purchases restored." : "No purchases found for this Apple ID."
        } catch {
            message = error.localizedDescription
        }
    }
}
