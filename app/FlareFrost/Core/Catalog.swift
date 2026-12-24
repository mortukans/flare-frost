// Catalog.swift
// Worlds and the levels bundled with the app (Resources/Levels/*.json).

import Foundation
import SwiftUI

struct WorldInfo: Identifiable, Hashable {
    let number: Int
    let name: String
    let teaches: String
    let short: String
    let warm: Color
    let accent: Color
    let isPro: Bool
    var id: Int { number }

    static let all: [WorldInfo] = [
        WorldInfo(number: 1, name: "Ember Ruins", teaches: "Hazards, plates, levers and gems", short: "basics", warm: Color(hex: "#3A1708"), accent: FFColor.ember, isPro: false),
        WorldInfo(number: 2, name: "Glacier Halls", teaches: "Freeze bridges and melting walls", short: "freeze & melt", warm: Color(hex: "#0C2A4A"), accent: FFColor.glacier, isPro: false),
        WorldInfo(number: 3, name: "Steam Works", teaches: "Updraft fans, switched by plates and levers", short: "fans & updrafts", warm: Color(hex: "#2E2416"), accent: Color(hex: "#D9A066"), isPro: false),
        WorldInfo(number: 4, name: "Neon Depths", teaches: "Ooze pits, fire and ice gates, everything at once", short: "ooze & mastery", warm: Color(hex: "#1B1236"), accent: FFColor.voidOoze, isPro: false),
        WorldInfo(number: 5, name: "Storm Peaks", teaches: "Tall climbs in many stages. Every gate needs the other hero", short: "tall climbs", warm: Color(hex: "#151B2E"), accent: FFColor.gold, isPro: false),
    ]

    static func named(_ n: Int) -> WorldInfo { all.first { $0.number == n } ?? all[0] }
}

/// Loads every bundled level once. Levels are sorted "1-1", "1-2" … by world then number.
final class Catalog {
    static let shared = Catalog()
    private(set) var levels: [Level] = []
    private var byId: [String: Level] = [:]

    private init() {
        let urls = Bundle.main.urls(forResourcesWithExtension: "json", subdirectory: nil) ?? []
        var loaded: [Level] = []
        for url in urls {
            guard let data = try? Data(contentsOf: url), let level = try? LevelLoader.decode(data) else { continue }
            loaded.append(level)
        }
        loaded.sort { Catalog.order($0.id) < Catalog.order($1.id) }
        levels = loaded
        byId = Dictionary(uniqueKeysWithValues: loaded.map { ($0.id, $0) })
    }

    static func order(_ id: String) -> Int {
        let parts = id.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 2 else { return 9999 }
        return parts[0] * 100 + parts[1]
    }

    func level(_ id: String) -> Level? { byId[id] }

    /// Stars needed to open each world, from Resources/config.json (Remote Config later; review T2).
    private(set) lazy var starsToUnlock: [Int: Int] = {
        struct Config: Decodable { let starsToUnlock: [String: Int] }
        guard let url = Bundle.main.url(forResource: "config", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let c = try? JSONDecoder().decode(Config.self, from: data) else { return Progression.starsToUnlock }
        var out: [Int: Int] = [:]
        for (k, v) in c.starsToUnlock { if let n = Int(k) { out[n] = v } }
        return out.isEmpty ? Progression.starsToUnlock : out
    }()
    /// Plain numbers from Resources/config.json, e.g. "chestCoins".
    private(set) lazy var tunables: [String: Int] = {
        guard let url = Bundle.main.url(forResource: "config", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return [:] }
        return obj.compactMapValues { $0 as? Int }
    }()
    func tunable(_ key: String) -> Int? { tunables[key] }

    func levels(inWorld world: Int) -> [Level] { levels.filter { $0.world == world } }

    /// The level after this one, in the same world.
    func next(after id: String) -> Level? {
        guard let i = levels.firstIndex(where: { $0.id == id }), i + 1 < levels.count else { return nil }
        let n = levels[i + 1]
        return n.world == levels[i].world ? n : nil
    }

    /// Daily challenge: one bundled level per calendar day (the plan downloads a new one; v1 rotates).
    func dailyLevel(for date: Date = Date(), from pool: [Level]? = nil) -> Level? {
        let list = (pool?.isEmpty == false ? pool! : levels)
        guard !list.isEmpty else { return nil }
        let day = Calendar(identifier: .gregorian).ordinality(of: .day, in: .era, for: date) ?? 0
        return list[day % list.count]
    }
}
