// Level.swift
// Flare & Frost — models for the level JSON format (see levels/LEVEL-FORMAT.md).

import Foundation
import CoreGraphics

enum Hero: String, Codable, CaseIterable, Sendable {
    case flare
    case frost

    var other: Hero { self == .flare ? .frost : .flare }
}

struct TilePoint: Codable, Hashable, Sendable {
    var x: Int
    var y: Int
}

enum Tile: Character, Sendable {
    case empty = "."
    case stone = "#"
    case water = "W"
    case lava = "L"
    case ooze = "O"
    case iceWall = "I"

    var isSolid: Bool { self == .stone || self == .iceWall }

    /// Whether touching this tile kills the hero.
    func kills(_ hero: Hero) -> Bool {
        switch self {
        case .water: return hero == .flare
        case .lava: return hero == .frost
        case .ooze: return true
        default: return false
        }
    }
}

struct Gem: Codable, Hashable, Sendable {
    var hero: Hero
    var x: Int
    var y: Int
}

struct LevelObject: Codable, Hashable, Sendable {
    enum Kind: String, Codable, Sendable {
        case pressurePlate, lever, gate, movingPlatform, pushBlock
        case steamVent, fan, mirror, lightEmitter, crystal, fireGate, iceGate
    }

    var id: String
    var type: Kind
    var x: Int?
    var y: Int?
    var width: Int?
    var height: Int?
    var from: TilePoint?
    var to: TilePoint?
    var speed: Double?
    var direction: String?
    var strength: Double?
    var angle: Double?
    var activeWhile: [String]?
    var openWhen: [String]?
    var opens: [String]?
    /// Push blocks only: the block is meant to sink into a pool (no reset).
    var sinks: Bool?
    /// Fans (World 3): also lift push blocks up the column.
    var liftsBlocks: Bool?
}

/// Tall levels (Storm Peaks): both heroes have reached a stage entrance. After a death they start again here.
struct Checkpoint: Codable, Hashable, Sendable {
    var row: Int            // both heroes stand on this row or higher
    var flare: TilePoint
    var frost: TilePoint
    func spot(for h: Hero) -> TilePoint { h == .flare ? flare : frost }
}

struct Level: Codable, Sendable {
    var format: String
    var version: Int
    var id: String
    var world: Int
    var worldName: String
    var name: String
    var parSeconds: Int
    var tileSize: Int
    var width: Int
    var height: Int
    var tiles: [String]
    var spawns: [String: TilePoint]
    var doors: [String: TilePoint]
    var gems: [Gem]
    var objects: [LevelObject]
    var hints: [String]?
    /// Solo companion scripts (level format v2, optional).
    var companion: CompanionScript?
    /// Tall levels only, bottom to top. `hints` then has one text per stage.
    var checkpoints: [Checkpoint]?

    /// Rows on screen at once. Taller levels scroll with the player.
    static let screenRows = 12
    var visibleRows: Int { min(height, Level.screenRows) }
    var isTall: Bool { height > 14 }

    /// Tile at a grid position. Outside the map counts as stone.
    func tile(atX x: Int, y: Int) -> Tile {
        guard y >= 0, y < tiles.count else { return .stone }
        let row = Array(tiles[y])
        guard x >= 0, x < row.count else { return .stone }
        return Tile(rawValue: row[x]) ?? .empty
    }

    func spawn(for hero: Hero) -> TilePoint? { spawns[hero.rawValue] }
    func door(for hero: Hero) -> TilePoint? { doors[hero.rawValue] }

    /// Converts a tile position (origin top-left) to a SpriteKit point (origin bottom-left),
    /// at the bottom-left corner of the tile.
    func scenePoint(for tile: TilePoint) -> CGPoint {
        CGPoint(x: tile.x * tileSize, y: (height - 1 - tile.y) * tileSize)
    }
}

enum LevelError: Error {
    case notFound(String)
    case unsupportedVersion(Int)
    case badShape(String)
}

enum LevelLoader {
    static let supportedVersion = 2

    static func load(named fileName: String, bundle: Bundle = .main) throws -> Level {
        guard let url = bundle.url(forResource: fileName, withExtension: "json") else {
            throw LevelError.notFound(fileName)
        }
        return try decode(Data(contentsOf: url))
    }

    static func decode(_ data: Data) throws -> Level {
        let level = try JSONDecoder().decode(Level.self, from: data)
        guard level.version <= supportedVersion else {
            throw LevelError.unsupportedVersion(level.version)
        }
        guard level.tiles.count == level.height,
              level.tiles.allSatisfy({ $0.count == level.width }) else {
            throw LevelError.badShape(level.id)
        }
        return level
    }
}
