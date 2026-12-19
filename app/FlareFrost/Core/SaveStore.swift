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

    static let all: [Skin] = [
        Skin(id: "flare.classic", hero: .flare, name: "Ember", tint: .clear, price: 0, pack: nil, proOnly: false),
        Skin(id: "frost.classic", hero: .frost, name: "Crystal", tint: .clear, price: 0, pack: nil, proOnly: false),
        Skin(id: "flare.lavaknight", hero: .flare, name: "Lava Knight", tint: Color(hex: "#FF3B1F"), price: nil, pack: "skins.knightqueen", proOnly: false),
        Skin(id: "frost.icequeen", hero: .frost, name: "Ice Queen", tint: Color(hex: "#C9F0FF"), price: nil, pack: "skins.knightqueen", proOnly: false),
        Skin(id: "flare.neon", hero: .flare, name: "Neon Flare", tint: Color(hex: "#FF4FD8"), price: 600, pack: nil, proOnly: false),
        Skin(id: "frost.neon", hero: .frost, name: "Neon Frost", tint: Color(hex: "#3DFFD2"), price: 600, pack: nil, proOnly: false),
        Skin(id: "flare.gold", hero: .flare, name: "Golden Ember", tint: Color(hex: "#FFD46B"), price: nil, pack: nil, proOnly: true),
        Skin(id: "frost.aurora", hero: .frost, name: "Aurora", tint: Color(hex: "#9BFFB0"), price: nil, pack: nil, proOnly: true),
        Skin(id: "flare.pixel", hero: .flare, name: "Pixel Ember", tint: Color(hex: "#FF9A3D"), price: 400, pack: nil, proOnly: false),
        Skin(id: "frost.pixel", hero: .frost, name: "Pixel Frost", tint: Color(hex: "#7FC8FF"), price: 400, pack: nil, proOnly: false),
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
    var sound = true
    var music = true
    var haptics = true
    var leftHanded = false
    var reducedMotion = false
    var lessShake = false
    var assistMode = false
    var shakeToReport = true
    var layout = ControlLayout.standard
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
    var deaths = 0
    var dailyBest: [String: Double] = [:]   // "yyyy-MM-dd" -> seconds
    var blockedPlayers: Set<String> = []
    var settings = SettingsData()
    var isProDebug = false                  // TestFlight-only switch in Settings
    var seenWorldUnlock: Set<Int> = [1]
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

    func isWorldUnlocked(_ world: Int, pro: Bool) -> Bool {
        let info = WorldInfo.named(world)
        if Catalog.shared.levels(inWorld: world).isEmpty { return false }
        if info.isPro { return pro }
        guard let need = Progression.starsToUnlock[world] else { return true }
        return totalStars >= need
    }

    func isLevelUnlocked(_ level: Level) -> Bool {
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

    func equippedSkin(for hero: Hero) -> Skin {
        let id = data.equipped[hero.rawValue] ?? "\(hero.rawValue).classic"
        return Skin.all.first { $0.id == id } ?? Skin.all.first { $0.hero == hero }!
    }
}
