// SaveStore.swift
// Player progress and settings, stored as JSON in UserDefaults.
// The plan adds iCloud key-value sync later; the data is small and Codable, so that is a drop-in.

import Foundation
import SwiftUI

struct LevelRecord: Codable, Hashable {
    var completed = false
    var allGems = false
    var underPar = false
    var bestTime: Double?
    var stars: Int { (completed ? 1 : 0) + (allGems ? 1 : 0) + (underPar ? 1 : 0) }
}

struct Skin: Identifiable, Hashable {
    let id: String
    let hero: Hero
    let name: String
    let tint: Color
    let price: Int?      // coins; nil = Pro or pack only
    let pack: String?    // product id of the pack that includes it
    let proOnly: Bool
    /// One simple overlay so skins differ in more than colour (review answer 3). SF Symbol name.
    var overlay: String? = nil
    var glow: Bool = false
    /// Repaint the hero in the tint (grey first, then the colour) instead of multiplying the orange: the
    /// only way to get a true gold (review R2-11).
    var recolor: Bool = false
    /// A light rim so a dark skin reads on a dark card (review R2-11).
    var outline: Bool = false

    /// Premium redesign: rarity tier shown as the card border and label. Legendary = Pro skins.
    enum Rarity: String { case common = "Common", rare = "Rare", epic = "Epic", legendary = "Legendary" }
    var rarity: Rarity {
        if proOnly { return .legendary }
        if glow { return .epic }
        if price == 0 { return .common }
        return .rare
    }
    /// Drawn by the designer (brand/heroes); the others are tinted classic art for now.
    var hasArt: Bool { ["flare.classic", "frost.classic", "flare.lavaknight", "flare.gold", "frost.aurora"].contains(id) }

    /// Tinted copies of the base heroes until the artist draws them. Each differs in colour and brightness.
    static let all: [Skin] = [
        Skin(id: "flare.classic", hero: .flare, name: "Ember", tint: .clear, price: 0, pack: nil, proOnly: false),
        Skin(id: "flare.lavaknight", hero: .flare, name: "Lava Knight", tint: Color(hex: "#B83A2C"), price: nil, pack: "lv.flarefrost.skins.knightqueen", proOnly: false, overlay: "shield.lefthalf.filled", outline: true),
        Skin(id: "flare.neon", hero: .flare, name: "Neon Flare", tint: Color(hex: "#FF4FF0"), price: 600, pack: nil, proOnly: false, glow: true),
        Skin(id: "flare.gold", hero: .flare, name: "Golden Ember", tint: Color(hex: "#FFB23F"), price: nil, pack: nil, proOnly: true, overlay: "crown.fill", recolor: true),
        Skin(id: "flare.pixel", hero: .flare, name: "Pixel Ember", tint: Color(hex: "#B8743A"), price: 400, pack: nil, proOnly: false, overlay: "square.grid.3x3.fill"),
        Skin(id: "frost.classic", hero: .frost, name: "Crystal", tint: .clear, price: 0, pack: nil, proOnly: false),
        Skin(id: "frost.icequeen", hero: .frost, name: "Ice Queen", tint: Color(hex: "#F4FBFF"), price: nil, pack: "lv.flarefrost.skins.knightqueen", proOnly: false, overlay: "crown"),
        Skin(id: "frost.neon", hero: .frost, name: "Neon Frost", tint: Color(hex: "#2BFFC6"), price: 600, pack: nil, proOnly: false, glow: true),
        Skin(id: "frost.aurora", hero: .frost, name: "Aurora", tint: Color(hex: "#A97BFF"), price: nil, pack: nil, proOnly: true, overlay: "sparkles"),
        Skin(id: "frost.pixel", hero: .frost, name: "Pixel Frost", tint: Color(hex: "#3557A8"), price: 400, pack: nil, proOnly: false, overlay: "square.grid.3x3.fill"),
    ]
}

struct ControlLayout: Codable, Equatable {
    /// Centres as fractions of the screen (x from the left, y from the top) and a size multiplier.
    var jump = CGPoint(x: 0.89, y: 0.82)
    var power = CGPoint(x: 0.78, y: 0.70)
    var scale: CGFloat = 1.0
    var moveAreaWidth: CGFloat = 0.5
    static let standard = ControlLayout()
}

struct SettingsData: Codable, Equatable {
    init() {}
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = SettingsData()
        sound = (try? c.decodeIfPresent(Bool.self, forKey: .sound)) ?? d.sound
        music = (try? c.decodeIfPresent(Bool.self, forKey: .music)) ?? d.music
        haptics = (try? c.decodeIfPresent(Bool.self, forKey: .haptics)) ?? d.haptics
        leftHanded = (try? c.decodeIfPresent(Bool.self, forKey: .leftHanded)) ?? d.leftHanded
        reducedMotion = (try? c.decodeIfPresent(Bool.self, forKey: .reducedMotion)) ?? d.reducedMotion
        lessShake = (try? c.decodeIfPresent(Bool.self, forKey: .lessShake)) ?? d.lessShake
        assistMode = (try? c.decodeIfPresent(Bool.self, forKey: .assistMode)) ?? d.assistMode
        shakeToReport = (try? c.decodeIfPresent(Bool.self, forKey: .shakeToReport)) ?? d.shakeToReport
        layout = (try? c.decodeIfPresent(ControlLayout.self, forKey: .layout)) ?? d.layout
        soloCompanion = (try? c.decodeIfPresent(Bool.self, forKey: .soloCompanion)) ?? d.soloCompanion
        soloHero = (try? c.decodeIfPresent(Hero.self, forKey: .soloHero)) ?? d.soloHero
        chatter = (try? c.decodeIfPresent(String.self, forKey: .chatter)) ?? d.chatter
        heroChosen = (try? c.decodeIfPresent(Bool.self, forKey: .heroChosen)) ?? d.heroChosen
    }
    private enum CodingKeys: String, CodingKey { case sound, music, haptics, leftHanded, reducedMotion, lessShake, assistMode, shakeToReport, layout, soloCompanion, soloHero, chatter, heroChosen }

    var sound = true
    var music = true
    var haptics = true
    var leftHanded = false
    var reducedMotion = false
    var lessShake = false
    var assistMode = false
    var shakeToReport = true
    var layout = ControlLayout.standard
    /// Solo companion (designer hand-off): you play one hero, the game plays the other. Off = swap heroes.
    var soloCompanion = true
    var soloHero: Hero = .flare
    /// Buddy chatter: "lots", "normal" or "quiet".
    var chatter = "normal"
    /// The player picked a hero on the Choose hero screen (C1).
    var heroChosen = false
}

struct SaveData: Codable {
    var records: [String: LevelRecord] = [:]
    var failedTries: [String: Int] = [:]
    var coins = 0
    var ownedSkins: Set<String> = ["flare.classic", "frost.classic"]
    var equipped: [String: String] = ["flare": "flare.classic", "frost": "frost.classic"]
    var tutorialDone = false
    var consentAsked = false
    var completions = 0
    var onlineGames = 0
    var onlineWins = 0
    var partners: Set<String> = []
    var deaths = 0
    var dailyBest: [String: Double] = [:]   // "yyyy-MM-dd" -> seconds
    var blockedPlayers: Set<String> = []
    var settings = SettingsData()
    var isProDebug = false                  // TestFlight-only switch in Settings
    var unlockAllDebug = false              // TestFlight-only: every world and level open
    var seenWorldUnlock: Set<Int> = [1]
    var claimedChests: Set<Int> = []
    /// App Store transactions whose coins were paid out (saved together with the coins, so each pays exactly once).
    var paidTransactions: Set<String> = []
    /// Pro was set to renew when the App Store last said so (nil: never heard). Keeps Pro on for a payer who is offline.
    var proRenews: Bool?
    init() {}

    /// Missing or changed fields fall back to defaults, so a save from an older build still loads.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = SaveData()
        records = (try? c.decodeIfPresent([String: LevelRecord].self, forKey: .records)) ?? d.records
        failedTries = (try? c.decodeIfPresent([String: Int].self, forKey: .failedTries)) ?? d.failedTries
        coins = (try? c.decodeIfPresent(Int.self, forKey: .coins)) ?? d.coins
        ownedSkins = (try? c.decodeIfPresent(Set<String>.self, forKey: .ownedSkins)) ?? d.ownedSkins
        equipped = (try? c.decodeIfPresent([String: String].self, forKey: .equipped)) ?? d.equipped
        tutorialDone = (try? c.decodeIfPresent(Bool.self, forKey: .tutorialDone)) ?? d.tutorialDone
        consentAsked = (try? c.decodeIfPresent(Bool.self, forKey: .consentAsked)) ?? d.consentAsked
        completions = (try? c.decodeIfPresent(Int.self, forKey: .completions)) ?? d.completions
        onlineGames = (try? c.decodeIfPresent(Int.self, forKey: .onlineGames)) ?? d.onlineGames
        onlineWins = (try? c.decodeIfPresent(Int.self, forKey: .onlineWins)) ?? d.onlineWins
        partners = (try? c.decodeIfPresent(Set<String>.self, forKey: .partners)) ?? d.partners
        deaths = (try? c.decodeIfPresent(Int.self, forKey: .deaths)) ?? d.deaths
        dailyBest = (try? c.decodeIfPresent([String: Double].self, forKey: .dailyBest)) ?? d.dailyBest
        blockedPlayers = (try? c.decodeIfPresent(Set<String>.self, forKey: .blockedPlayers)) ?? d.blockedPlayers
        settings = (try? c.decodeIfPresent(SettingsData.self, forKey: .settings)) ?? d.settings
        isProDebug = (try? c.decodeIfPresent(Bool.self, forKey: .isProDebug)) ?? d.isProDebug
        unlockAllDebug = (try? c.decodeIfPresent(Bool.self, forKey: .unlockAllDebug)) ?? d.unlockAllDebug
        seenWorldUnlock = (try? c.decodeIfPresent(Set<Int>.self, forKey: .seenWorldUnlock)) ?? d.seenWorldUnlock
        claimedChests = (try? c.decodeIfPresent(Set<Int>.self, forKey: .claimedChests)) ?? d.claimedChests
        paidTransactions = (try? c.decodeIfPresent(Set<String>.self, forKey: .paidTransactions)) ?? d.paidTransactions
        proRenews = (try? c.decodeIfPresent(Bool.self, forKey: .proRenews)) ?? d.proRenews
    }

    private enum CodingKeys: String, CodingKey { case records, failedTries, coins, ownedSkins, equipped, tutorialDone, consentAsked, completions, onlineGames, onlineWins, partners, deaths, dailyBest, blockedPlayers, settings, isProDebug, unlockAllDebug, seenWorldUnlock, claimedChests, paidTransactions, proRenews }
}

final class SaveStore: ObservableObject {
    static let shared = SaveStore()
    @Published private(set) var data: SaveData
    private let key = "ff.save.v1"

    private init() {
        if let raw = UserDefaults.standard.data(forKey: key), let d = try? JSONDecoder().decode(SaveData.self, from: raw) {
            data = d
        } else {
            data = SaveData()
        }
        LaunchConfig.apply(to: &data)
    }

    func update(_ change: (inout SaveData) -> Void) {
        change(&data)
        if let raw = try? JSONEncoder().encode(data) { UserDefaults.standard.set(raw, forKey: key) }
    }

    var settings: SettingsData { data.settings }
    func record(_ id: String) -> LevelRecord { data.records[id] ?? LevelRecord() }

    var totalStars: Int { data.records.values.reduce(0) { $0 + $1.stars } }
    func stars(inWorld world: Int) -> Int {
        Catalog.shared.levels(inWorld: world).reduce(0) { $0 + record($1.id).stars }
    }

    func maxStars(inWorld world: Int) -> Int { Catalog.shared.levels(inWorld: world).count * 3 }

    /// The world's chest can be opened: enough stars and not opened yet.
    func chestReady(world: Int) -> Bool {
        maxStars(inWorld: world) >= Progression.chestStars && stars(inWorld: world) >= Progression.chestStars && !data.claimedChests.contains(world)
    }

    /// Opens the chest and pays out its coins. Returns the coins, or nil if it was not ready.
    @discardableResult
    func claimChest(world: Int) -> Int? {
        guard chestReady(world: world) else { return nil }
        update { $0.claimedChests.insert(world); $0.coins += Progression.chestCoins }
        return Progression.chestCoins
    }

    /// Pays out a coin purchase. The App Store may deliver the same one twice (the app closed at the wrong moment).
    @discardableResult
    func payOut(coins: Int, transaction: String) -> Bool {
        guard !data.paidTransactions.contains(transaction) else { return false }
        update { $0.paidTransactions.insert(transaction); $0.coins += coins }
        return true
    }

    /// A crown for every world with all its stars; any crown gives the gold profile frame.
    func hasCrown(world: Int) -> Bool { maxStars(inWorld: world) > 0 && stars(inWorld: world) == maxStars(inWorld: world) }
    var hasCrownFrame: Bool { WorldInfo.all.contains { hasCrown(world: $0.number) } }

    func isWorldUnlocked(_ world: Int, pro: Bool) -> Bool {
        let info = WorldInfo.named(world)
        if Catalog.shared.levels(inWorld: world).isEmpty { return false }
        if info.isPro { return pro }
        if unlockAll { return true }
        guard let need = Catalog.shared.starsToUnlock[world] else { return true }
        return totalStars >= need
    }

    /// TestFlight-only "Unlock everything" switch (never in the App Store build).
    var unlockAll: Bool { LaunchConfig.isTestBuild && data.unlockAllDebug }

    /// TestFlight-only: open every world and level, Pro on, all skins, plenty of coins.
    func maxOutForTesting() {
        update {
            $0.unlockAllDebug = true
            $0.isProDebug = true
            $0.coins = max($0.coins, 99_999)
            $0.ownedSkins.formUnion(Skin.all.map(\.id))
            $0.seenWorldUnlock.formUnion(WorldInfo.all.map(\.number))
            $0.tutorialDone = true
        }
    }

    func isLevelUnlocked(_ level: Level) -> Bool {
        if unlockAll { return true }
        let list = Catalog.shared.levels(inWorld: level.world)
        guard let i = list.firstIndex(where: { $0.id == level.id }) else { return false }
        return i == 0 || record(list[i - 1].id).completed
    }

    /// Saves a finished level and returns the coins earned.
    @discardableResult
    func finish(level: Level, time: Double, allGems: Bool, assist: Bool) -> (stars: Int, coins: Int, newBest: Bool) {
        var rec = record(level.id)
        let underPar = !assist && time <= Double(level.parSeconds)
        rec.completed = true
        rec.allGems = rec.allGems || allGems
        rec.underPar = rec.underPar || underPar
        let newBest = rec.bestTime.map { time < $0 } ?? true
        if newBest { rec.bestTime = time }
        let starsThisRun = 1 + (allGems ? 1 : 0) + (underPar ? 1 : 0)
        let coins = Progression.coinsPerLevel + Progression.coinsPerStar * (starsThisRun - 1)
        update {
            $0.records[level.id] = rec
            $0.coins += coins
            $0.completions += 1
            $0.failedTries[level.id] = 0
        }
        return (starsThisRun, coins, newBest)
    }

    func noteDeath(level: String) {
        update { $0.failedTries[level, default: 0] += 1; $0.deaths += 1 }
    }

    /// Today's daily level, picked only from worlds this player has opened (review S23).
    func dailyLevel(pro: Bool) -> Level? {
        let open = Catalog.shared.levels.filter { isWorldUnlocked($0.world, pro: pro) && !$0.isTall }
        return Catalog.shared.dailyLevel(from: open)
    }

    /// False once Pro has run out (set by StoreService). Pro skins are then put away, and come back with Pro.
    @Published var proSkinsOn = true

    func equippedSkin(for hero: Hero) -> Skin {
        let id = data.equipped[hero.rawValue] ?? "\(hero.rawValue).classic"
        let classic = Skin.all.first { $0.hero == hero }!
        guard let skin = Skin.all.first(where: { $0.id == id }) else { return classic }
        if skin.pack != nil && !data.ownedSkins.contains(id) { return classic }   // the pack was refunded
        return skin.proOnly && !proSkinsOn && !(LaunchConfig.isTestBuild && data.isProDebug) && !data.ownedSkins.contains(id) ? classic : skin
    }
}
