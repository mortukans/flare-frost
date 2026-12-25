import XCTest
import StoreKit
import StoreKitTest
import UIKit
@testable import FlareFrost

final class PayOutTests: XCTestCase {
    func testOneTransactionPaysExactlyOnce() {
        let save = SaveStore.shared, id = "test-\(UUID().uuidString)", before = save.data.coins
        XCTAssertTrue(save.payOut(coins: 500, transaction: id))
        XCTAssertFalse(save.payOut(coins: 500, transaction: id), "delivered again after a restart")
        XCTAssertEqual(save.data.coins, before + 500)
        XCTAssertTrue(save.payOut(coins: 500, transaction: id + "-2"), "buying the same pack again pays again")
        save.update { $0.coins = before }
    }

    func testASaveFrom100LoadsAndKeepsPaidTransactions() throws {
        let old = try JSONDecoder().decode(SaveData.self, from: Data(#"{"coins":1240,"tutorialDone":true}"#.utf8))
        XCTAssertEqual(old.coins, 1240); XCTAssertTrue(old.paidTransactions.isEmpty)
        var d = old; d.paidTransactions = ["7"]
        XCTAssertEqual(try JSONDecoder().decode(SaveData.self, from: JSONEncoder().encode(d)).paidTransactions, ["7"])
    }

    func testProSkinIsPutAwayWhenProRunsOutAndComesBack() {
        let save = SaveStore.shared, before = save.data, on = save.proSkinsOn
        defer { save.update { $0 = before }; save.proSkinsOn = on }
        save.update { $0.isProDebug = false; $0.ownedSkins.remove("flare.gold"); $0.equipped["flare"] = "flare.gold" }
        save.proSkinsOn = true
        XCTAssertEqual(save.equippedSkin(for: .flare).id, "flare.gold")
        save.proSkinsOn = false
        XCTAssertEqual(save.equippedSkin(for: .flare).id, "flare.classic")
        save.proSkinsOn = true
        XCTAssertEqual(save.equippedSkin(for: .flare).id, "flare.gold")
    }
}

/// Real StoreKit purchases against Apple's local test store (Store.storekit has the live product ids).
@MainActor
final class PurchaseTests: XCTestCase {
    private var session: SKTestSession!
    /// A purchase that waits for something no test can answer fails here instead of holding everything up.
    override var executionTimeAllowance: TimeInterval { get { 60 } set {} }

    override func setUp() async throws {
        let url = try XCTUnwrap(Bundle(for: PurchaseTests.self).url(forResource: "Store", withExtension: "storekit"))
        session = try SKTestSession(contentsOf: url)
        session.resetToDefaultState()
        session.disableDialogs = true
        session.clearTransactions()
        // A reset test store numbers its transactions from 0 again; the real App Store never reuses a number.
        SaveStore.shared.update { $0.paidTransactions = []; $0.proRenews = nil }
        // A buy button needs the app in front.
        for _ in 0..<100 where UIApplication.shared.applicationState != .active { try await Task.sleep(nanoseconds: 100_000_000) }
    }

    override func tearDown() async throws { session?.clearTransactions() }

    private func service() async throws -> StoreService {
        let s = StoreService()
        s.syncWithAppStore = {}
        await s.load()
        XCTAssertEqual(Set(s.products.keys), Set(StoreService.allIds), "the test store has every product")
        return s
    }

    private func wait(_ what: String, until ok: () -> Bool) async {
        for _ in 0..<50 where !ok() { try? await Task.sleep(nanoseconds: 100_000_000) }
        XCTAssertTrue(ok(), what)
    }

    func testCoinPackPaysOnceThroughTheBuyButton() async throws {
        let s = try await service(), before = SaveStore.shared.data.coins
        var bought: Bool?
        Task { bought = await s.buy("lv.flarefrost.coins.small") }
        for _ in 0..<300 where bought == nil { try await Task.sleep(nanoseconds: 100_000_000) }
        XCTAssertEqual(bought, true, "coins \(SaveStore.shared.data.coins - before), busy \(s.busy), message \(s.message ?? "-"), transactions \(session.allTransactions().map { "\($0.productIdentifier) \($0.state.rawValue)" })")
        try await Task.sleep(nanoseconds: 1_000_000_000)
        XCTAssertEqual(SaveStore.shared.data.coins, before + 500)
        await s.restore()
        XCTAssertEqual(SaveStore.shared.data.coins, before + 500, "restoring does not pay coins again")
    }

    /// Ask to Buy, or the app closed in the middle: the purchase arrives by itself, here at two listeners at once.
    func testCoinPackThatArrivesByItselfPaysOnce() async throws {
        let s = try await service(), other = try await service(), before = SaveStore.shared.data.coins
        _ = try await session.buyProduct(identifier: "lv.flarefrost.coins.medium")
        await wait("the coins arrive") { SaveStore.shared.data.coins != before }
        try await Task.sleep(nanoseconds: 1_000_000_000)
        XCTAssertEqual(SaveStore.shared.data.coins, before + 1200)
        withExtendedLifetime((s, other)) {}
    }

    func testProRunsOut() async throws {
        let s = try await service()
        SaveStore.shared.update { $0.isProDebug = false }
        XCTAssertFalse(s.isPro); XCTAssertTrue(s.trialAvailable)
        let bought = await s.buy(Products.proYearly)
        XCTAssertTrue(bought); XCTAssertTrue(s.isPro)
        XCTAssertFalse(s.trialAvailable, "the free days are used up")
        try session.expireSubscription(productIdentifier: Products.proYearly)
        // Coming back to the app must be enough to notice.
        for _ in 0..<50 where s.isPro { await s.appBecameActive(); try await Task.sleep(nanoseconds: 100_000_000) }
        XCTAssertFalse(s.isPro)
        XCTAssertFalse(SaveStore.shared.proSkinsOn)
        XCTAssertFalse(s.trialAvailable, "no second trial is promised")
    }

    func testANewPhoneRestoresProAndTheSkinPack() async throws {
        let s = try await service()
        SaveStore.shared.update { $0.isProDebug = false; $0.ownedSkins.subtract(["flare.lavaknight", "frost.icequeen"]) }
        await s.restore()
        XCTAssertEqual(s.message, "No purchases found for this Apple ID.")
        _ = try await session.buyProduct(identifier: Products.proMonthly)
        _ = try await session.buyProduct(identifier: StoreService.skinPack)
        await wait("the test store has both purchases") { s.isPro && s.ownedPacks.contains(StoreService.skinPack) }
        let fresh = try await service()   // a new phone
        await fresh.restore()
        XCTAssertEqual(fresh.message, "Purchases restored.")
        var owned: [String] = []
        for await r in Transaction.currentEntitlements { owned.append(r.unsafePayloadValue.productID) }
        XCTAssertTrue(fresh.isPro, "StoreKit lists \(owned); the test store has \(session.allTransactions().map { "\($0.productIdentifier) \($0.state.rawValue) expires \(String(describing: $0.expirationDate))" })")
        XCTAssertTrue(SaveStore.shared.data.ownedSkins.isSuperset(of: ["flare.lavaknight", "frost.icequeen"]))
    }

    // MARK: Second look

    /// Paid, and the app was closed before it could hand out the coins. Then opened twice more.
    func testUnfinishedCoinPackPaysOnceAfterRestarts() async throws {
        let before = SaveStore.shared.data.coins
        _ = try await session.buyProduct(identifier: "lv.flarefrost.coins.large")
        try await Task.sleep(nanoseconds: 2_000_000_000)   // the announcement passes with nobody listening
        for _ in 0..<2 {
            let s = try await service()
            await wait("the coins arrive") { SaveStore.shared.data.coins == before + 3500 }
            try await Task.sleep(nanoseconds: 700_000_000)
            XCTAssertEqual(SaveStore.shared.data.coins, before + 3500)
            withExtendedLifetime(s) {}
        }
        var open = 0
        for await _ in Transaction.unfinished { open += 1 }
        XCTAssertEqual(open, 0, "handed out and finished")
    }

    /// The app was closed between handing out the coins and telling the App Store.
    func testCoinsHandedOutButNotFinishedAreNotPaidAgain() async throws {
        let before = SaveStore.shared.data.coins
        let t = try await session.buyProduct(identifier: "lv.flarefrost.coins.small")
        XCTAssertTrue(SaveStore.shared.payOut(coins: 500, transaction: String(t.id)))
        let s = try await service()
        try await Task.sleep(nanoseconds: 1_500_000_000)
        XCTAssertEqual(SaveStore.shared.data.coins, before + 500)
        withExtendedLifetime(s) {}
    }

    func testRefunds() async throws {
        let s = try await service(), coins = SaveStore.shared.data.coins
        SaveStore.shared.update { $0.isProDebug = false }
        for id in [Products.proMonthly, StoreService.skinPack, "lv.flarefrost.coins.small"] { let ok = await s.buy(id); XCTAssertTrue(ok, id) }
        SaveStore.shared.update { $0.equipped["flare"] = "flare.lavaknight" }
        XCTAssertTrue(s.isPro); XCTAssertEqual(SaveStore.shared.equippedSkin(for: .flare).id, "flare.lavaknight")
        for t in session.allTransactions() { try session.refundTransaction(identifier: UInt(t.identifier)) }
        for _ in 0..<50 where s.isPro || !s.ownedPacks.isEmpty || SaveStore.shared.data.ownedSkins.contains("flare.lavaknight") {
            await s.appBecameActive(); try await Task.sleep(nanoseconds: 100_000_000)
        }
        XCTAssertFalse(s.isPro)
        XCTAssertFalse(SaveStore.shared.data.ownedSkins.contains("flare.lavaknight"))
        XCTAssertEqual(SaveStore.shared.equippedSkin(for: .flare).id, "flare.classic")
        XCTAssertEqual(SaveStore.shared.data.coins, coins + 500, "a refund does not pay coins again")
        SaveStore.shared.update { $0.equipped["flare"] = "flare.classic" }
    }

    /// The paid month passes while the phone is offline: iOS lists nothing any more, but nothing says it ended.
    func testAPayingPlayerWhoIsOfflineKeepsPro() async throws {
        let s = try await service()
        SaveStore.shared.update { $0.isProDebug = false }
        let bought = await s.buy(Products.proMonthly)
        XCTAssertTrue(bought); XCTAssertTrue(s.isPro)
        s.activeTransactions = { [] }
        await s.appBecameActive()
        XCTAssertTrue(s.isPro, "a paying player lost Pro"); XCTAssertTrue(SaveStore.shared.proSkinsOn)
        // Cancelled: the App Store's answer counts, and Pro ends with the paid month.
        let t = try XCTUnwrap(session.allTransactions().first)
        try session.disableAutoRenewForTransaction(identifier: UInt(t.identifier))
        for _ in 0..<50 where s.isPro { await s.appBecameActive(); try await Task.sleep(nanoseconds: 100_000_000) }
        XCTAssertFalse(s.isPro)
    }

    func testWhatCountsAsStillPaying() {
        XCTAssertTrue(StoreService.staysPro(.renews, lastKnown: nil))
        XCTAssertTrue(StoreService.staysPro(.unknown, lastKnown: true))
        XCTAssertTrue(StoreService.staysPro(.unknown, lastKnown: nil))
        XCTAssertFalse(StoreService.staysPro(.unknown, lastKnown: false), "had cancelled")
        XCTAssertFalse(StoreService.staysPro(.ended, lastKnown: true))
    }

    func testProStaysDuringTheGracePeriod() async throws {
        session.billingGracePeriodIsEnabled = true
        session.shouldEnterBillingRetryOnRenewal = true
        let s = try await service()
        SaveStore.shared.update { $0.isProDebug = false }
        let bought = await s.buy(Products.proMonthly)
        XCTAssertTrue(bought)
        try session.forceRenewalOfSubscription(productIdentifier: Products.proMonthly)
        let group = try XCTUnwrap(s.products[Products.proMonthly]?.subscription?.subscriptionGroupID)
        var state: Product.SubscriptionInfo.RenewalState?
        for _ in 0..<50 where state != .inGracePeriod {
            state = try await Product.SubscriptionInfo.status(for: group).first?.state
            try await Task.sleep(nanoseconds: 100_000_000)
        }
        XCTAssertEqual(state, .inGracePeriod)
        await s.appBecameActive()
        XCTAssertTrue(s.isPro)
    }

    /// iOS never answers: a second tap at once does nothing, and after a while the button works again.
    func testAPurchaseThatNeverAnswersFreesTheButton() async throws {
        let s = try await service()
        s.busyLimit = 0.5
        var asked = 0
        s.purchase = { _ in asked += 1; try await Task.sleep(nanoseconds: 4_000_000_000); throw CancellationError() }
        Task { _ = await s.buy("lv.flarefrost.coins.small") }
        await wait("the purchase starts") { asked == 1 }
        XCTAssertTrue(s.busy)
        let second = await s.buy("lv.flarefrost.coins.small")
        XCTAssertFalse(second); XCTAssertEqual(asked, 1, "a double tap asks twice")
        await wait("the button works again") { !s.busy }
    }
}
