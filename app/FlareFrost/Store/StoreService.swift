// StoreService.swift
// StoreKit 2: the Pro subscription (monthly, yearly with a 7-day trial), the skin pack
// and coin bundles. Product ids follow GameConstants.Products.
// Coins are paid out once per transaction (SaveStore.payOut), then the transaction is finished.

import Foundation
import StoreKit

final class StoreService: ObservableObject {
    static let skinPack = "lv.flarefrost.skins.knightqueen"
    static let coinBundles: [(id: String, coins: Int)] = [("lv.flarefrost.coins.small", 500), ("lv.flarefrost.coins.medium", 1200), ("lv.flarefrost.coins.large", 3500)]
    static let allIds: [String] = [Products.proMonthly, Products.proYearly, skinPack] + coinBundles.map { $0.id }

    @Published private(set) var products: [String: Product] = [:]
    @Published private(set) var subscribed = false
    @Published private(set) var ownedPacks: Set<String> = []
    @Published private(set) var loaded = false
    @Published private(set) var busy = false
    @Published var message: String?
    /// The 7 free days are for first-time subscribers only; someone whose Pro ran out pays at once.
    @Published private(set) var trialAvailable = true

    private var updates: Task<Void, Never>?
    /// Asks the App Store again (it may ask for the Apple ID). Tests replace it: there is nobody to sign in.
    var syncWithAppStore: () async throws -> Void = { try await AppStore.sync() }

    /// Tests replace these two: a purchase that never answers, and a phone on which iOS no longer lists the subscription.
    var purchase: @MainActor (Product) async throws -> Product.PurchaseResult = { try await $0.purchase() }
    var activeTransactions: () async -> [Transaction] = {
        var list: [Transaction] = []
        for await result in Transaction.currentEntitlements { if case .verified(let t) = result { list.append(t) } }
        return list
    }

    var isPro: Bool { subscribed || LaunchConfig.forcePro || (LaunchConfig.isTestBuild && SaveStore.shared.data.isProDebug) }

    init(loadNow: Bool = true) {
        guard loadNow, !LaunchConfig.isUITest else { loaded = true; return }
        updates = Task { [weak self] in
            for await result in Transaction.updates {
                if case .verified(let t) = result {
                    // A coin purchase that finished outside buy() (interrupted, Ask to Buy) still pays out.
                    await self?.payOut(t)
                    await t.finish()
                }
                await self?.refreshEntitlements()
            }
        }
        Task { [weak self] in await self?.load() }
    }

    deinit { updates?.cancel() }

    @MainActor
    private func payOut(_ t: Transaction) {
        guard let bundle = StoreService.coinBundles.first(where: { $0.id == t.productID }), t.revocationDate == nil else { return }
        SaveStore.shared.payOut(coins: bundle.coins, transaction: String(t.id))
    }

    /// The app came to the front: Pro may have run out or been renewed, and prices may have failed to load earlier.
    @MainActor
    func appBecameActive() async {
        guard !LaunchConfig.isUITest else { return }
        await refreshEntitlements()
        if loaded && products.isEmpty { await load() }
    }

    @MainActor
    func load() async {
        // What the player owns first: it needs no network, and Pro must not wait for prices.
        await refreshEntitlements()
        do {
            let list = try await Product.products(for: StoreService.allIds)
            products = Dictionary(uniqueKeysWithValues: list.map { ($0.id, $0) })
        } catch {
            products = [:]
        }
        loaded = true
        await refreshTrial()
    }

    @MainActor
    private func refreshTrial() async {
        if let s = products[Products.proYearly]?.subscription { trialAvailable = await s.isEligibleForIntroOffer }
    }

    private var refreshing: Task<Void, Never>?

    /// One at a time: a slow older check must not overwrite what a newer one found.
    @MainActor
    func refreshEntitlements() async {
        let before = refreshing
        let mine = Task { @MainActor [weak self] in
            await before?.value
            await self?.readEntitlements()
        }
        refreshing = mine
        await mine.value
    }

    @MainActor
    private func readEntitlements() async {
        // Paid but not handed out yet. iOS announces these only once; if that was missed, they are found here.
        for await result in Transaction.unfinished {
            guard case .verified(let t) = result else { continue }
            payOut(t)
            await t.finish()
        }
        var pro = false
        var packs: Set<String> = []
        for t in await activeTransactions() where t.revocationDate == nil {
            if t.productType == .autoRenewable { pro = true } else if t.productType == .nonConsumable { packs.insert(t.productID) }
        }
        if pro { subscribed = true }   // at once; the rest is only for later
        let renewal = await renewalState()
        if pro {
            if renewal != .unknown { rememberRenewal(renewal == .renews) }
        } else {
            pro = Self.staysPro(renewal, lastKnown: SaveStore.shared.data.proRenews)
            if !pro { rememberRenewal(nil) }
        }
        subscribed = pro
        let skins = subscribed || LaunchConfig.forcePro
        if SaveStore.shared.proSkinsOn != skins { SaveStore.shared.proSkinsOn = skins }
        ownedPacks = packs
        if packs.contains(StoreService.skinPack) {
            SaveStore.shared.update { $0.ownedSkins.formUnion(Self.packSkins) }
        } else if !SaveStore.shared.data.ownedSkins.isDisjoint(with: Self.packSkins),
                  case .verified(let t)? = await Transaction.latest(for: Self.skinPack), t.revocationDate != nil {
            SaveStore.shared.update { $0.ownedSkins.subtract(Self.packSkins) }   // refunded
        }
    }
    private static let packSkins: Set<String> = ["flare.lavaknight", "frost.icequeen"]

    enum Renewal { case renews, ended, unknown }

    /// iOS stops listing a subscription when its paid period passes. A phone that is offline then has not heard of the
    /// renewal, so without news that it ended, a subscription set to renew stays on until the App Store answers.
    static func staysPro(_ r: Renewal, lastKnown: Bool?) -> Bool { r == .renews || (r == .unknown && lastKnown != false) }

    private func rememberRenewal(_ v: Bool?) {
        if SaveStore.shared.data.proRenews != v { SaveStore.shared.update { $0.proRenews = v } }
    }

    private final class Once { var open = true }

    /// At most 5 s: everything else about purchases waits for this check.
    @MainActor
    private static func statuses(_ group: String) async -> [Product.SubscriptionInfo.Status] {
        await withCheckedContinuation { c in
            let once = Once()
            Task { @MainActor in
                let s = (try? await Product.SubscriptionInfo.status(for: group)) ?? []
                if once.open { once.open = false; c.resume(returning: s) }
            }
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 5_000_000_000)
                if once.open { once.open = false; c.resume(returning: []) }
            }
        }
    }

    /// What this phone last heard about the subscription. `.unknown`: it was bought, and nothing says how it stands.
    @MainActor
    private func renewalState() async -> Renewal {
        var found: Renewal = .ended
        for id in [Products.proYearly, Products.proMonthly] {
            guard case .verified(let t)? = await Transaction.latest(for: id), t.revocationDate == nil, let group = t.subscriptionGroupID else { continue }
            let statuses = await Self.statuses(group)
            if statuses.isEmpty { found = .unknown; continue }
            for s in statuses where s.state != .revoked && s.state != .inBillingRetryPeriod {
                if case .verified(let info) = s.renewalInfo, info.willAutoRenew, info.expirationReason == nil { return .renews }
            }
        }
        return found
    }

    func price(_ id: String) -> String? { products[id]?.displayPrice }

    /// Yearly plan per month, and how much it saves against 12 monthly payments.
    var yearlyPerMonth: String? {
        guard let y = products[Products.proYearly] else { return nil }
        return (y.price / 12).formatted(y.priceFormatStyle)
    }
    var yearlySavingPercent: Int {
        guard let y = products[Products.proYearly]?.price, let m = products[Products.proMonthly]?.price, m > 0 else { return 50 }
        let v = (1 - NSDecimalNumber(decimal: y).doubleValue / (12 * NSDecimalNumber(decimal: m).doubleValue)) * 100
        return max(0, Int(v.rounded(.down)))
    }

    @MainActor
    func buy(_ id: String) async -> Bool {
        guard !busy else { return false }   // a double tap must not buy twice
        let mine = begin()
        defer { end(mine) }
        message = nil
        if products[id] == nil { await load() }   // offline at launch
        guard let product = products[id] else {
            message = "The App Store can't be reached. Check your connection and try again."
            return false
        }
        do {
            switch try await purchase(product) {
            case .success(let verification):
                guard case .verified(let t) = verification else { message = "The purchase could not be verified."; return false }
                payOut(t)
                await t.finish()
                await refreshEntitlements()
                await refreshTrial()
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

    private var attempt = 0
    /// Apple's sheet covers the buttons by then. If iOS never answers, they work again.
    var busyLimit: TimeInterval = 20

    @MainActor
    private func begin() -> Int {
        attempt += 1
        busy = true
        let mine = attempt
        Task { @MainActor [weak self, busyLimit] in
            try? await Task.sleep(nanoseconds: UInt64(busyLimit * 1_000_000_000))
            self?.end(mine)
        }
        return mine
    }

    @MainActor
    private func end(_ a: Int) { if a == attempt { busy = false } }

    @MainActor
    func restore() async {
        let mine = begin()
        defer { end(mine) }
        do {
            try await syncWithAppStore()
            await refreshEntitlements()
            message = subscribed || !ownedPacks.isEmpty ? "Purchases restored." : "No purchases found for this Apple ID."
        } catch {
            message = error.localizedDescription
        }
    }
}
