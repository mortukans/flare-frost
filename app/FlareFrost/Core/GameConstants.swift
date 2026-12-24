// GameConstants.swift
// Flare & Frost — starting values for feel, powers and monetization.
// These are first guesses to tune in the prototype. Values that marketing may want
// to change after launch (ad frequency) should also come from Remote Config.

import Foundation
import CoreGraphics

enum Physics {
    /// Game logic runs at a fixed step; rendering runs at up to 120 Hz.
    static let fixedStep: TimeInterval = 1.0 / 60.0
    static let tileSize: CGFloat = 32

    // Movement, in points per second.
    static let runSpeed: CGFloat = 190
    static let groundAcceleration: CGFloat = 1800
    static let airAcceleration: CGFloat = 1100
    static let iceAcceleration: CGFloat = 350       // ice slides: much less grip
    static let gravity: CGFloat = 1900
    static let maxFallSpeed: CGFloat = 700

    // Jump. Holding Jump gives the full height; releasing early cuts the jump.
    static let jumpVelocity: CGFloat = 650           // about 3.4 tiles high when held (3-tile ledges are reachable)
    static let jumpCutMultiplier: CGFloat = 0.45
    static let coyoteTime: TimeInterval = 0.10       // jump still allowed after walking off an edge
    static let jumpBuffer: TimeInterval = 0.10       // jump pressed just before landing still counts

    static let deathRestartDelay: TimeInterval = 0.8
    static let spawnSafeTime: TimeInterval = 3
}

/// Fans (updrafts, World 3): upward push on a hero in the air, and the top rising speed.
enum FanPhysics {
    static let lift: CGFloat = 3000
    static let maxRise: CGFloat = 260
}

enum Powers {
    /// Frost: water top row becomes solid ice.
    static let freezeDuration: TimeInterval = 6
    static let freezeRadiusTiles = 3
    /// The freeze spreads along the whole connected water surface, up to this many tiles each way.
    static let freezeSpreadTiles = 12
    static let freezeCooldown: TimeInterval = 1.0

    /// Flare: melts ice walls and frozen water, lights torches, makes steam next to water.
    static let heatPulseRadiusTiles = 2
    static let heatPulseCooldown: TimeInterval = 1.0
}

enum Progression {
    static let levelsPerWorld = 15
    /// Stars needed to open worlds 2, 3 and 4 (fallback; Resources/config.json wins).
    static let starsToUnlock: [Int: Int] = [2: 25, 3: 50, 4: 80, 5: 110]
    static let coinsPerLevel = 20
    static let coinsPerStar = 10
    /// World-star rewards (premium hand-off, values confirmed by the owner 2026-12-20): a chest at 10 stars in a
    /// world, a crown (gold profile frame) at all of a world's stars.
    /// Tunable in Resources/config.json (designer R3: keep both remotely tunable); these are the fallbacks.
    static var chestStars: Int { Catalog.shared.tunable("chestStars") ?? 10 }
    static var chestCoins: Int { Catalog.shared.tunable("chestCoins") ?? 150 }
}

enum AdRules {
    static let interstitialEveryNthCompletion = 3
    static let interstitialMinInterval: TimeInterval = 240
    static let skipOfferAfterFailedTries = 5
    static let hintReplaySeconds: TimeInterval = 10
    /// Never show an interstitial after a death, during a level, or in a session where
    /// either online player has Pro.
}

enum Products {
    static let proMonthly = "lv.flarefrost.pro.monthly"   // €4.99
    static let proYearly = "lv.flarefrost.pro.yearly"     // €29.99 with a 7-day free trial
    static let subscriptionGroup = "pro"
    // Skin pack and coin bundles: "lv.flarefrost.skins.knightqueen", "lv.flarefrost.coins.small" … (StoreService).
}

enum Haptics {
    // Core Haptics pattern names; design the patterns in the prototype.
    static let land = "land.soft"
    static let switchClick = "switch.click"
    static let death = "death.buzz"
    static let door = "door.double"
}

enum Links {
    static let site = "https://mortukans.github.io/flare-frost/"
    static let privacy = URL(string: "https://mortukans.github.io/flare-frost/privacy.html")!
    static let terms = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    static let supportEmail = "mortukans@gmail.com"
}
