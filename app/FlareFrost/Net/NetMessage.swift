// NetMessage.swift
// Flare & Frost — the messages two phones send each other in an online match.
// Transport: GameKit GKMatch. Keep this file independent of GameKit so a custom
// server can replace it later (see MatchTransport).

import Foundation
import GameKit

/// Bumped whenever a message changes. Players on different versions are not matched.
let netProtocolVersion = 1

enum Delivery {
    case reliable
    case unreliable
}

struct HeroState: Codable, Sendable {
    var hero: Hero
    var x: Float
    var y: Float
    var velocityX: Float
    var velocityY: Float
    var facingRight: Bool
    var animation: UInt8       // index into the hero's animation list
    var tick: UInt32           // sender's fixed-step counter, for ordering and interpolation
}

enum WorldEventKind: String, Codable, Sendable {
    case plateDown, plateUp, leverOn, leverOff, gateOpened, gateClosed
    case blockMoved, gemCollected, iceMelted, waterFrozen, waterThawed
}

struct WorldEvent: Codable, Sendable {
    var objectId: String
    var kind: WorldEventKind
    var x: Float?
    var y: Float?
    var by: Hero?
    var tick: UInt32
}

struct ObjectState: Codable, Sendable {
    var id: String
    var active: Bool
    var x: Float?
    var y: Float?
}

enum Emote: String, Codable, CaseIterable, Sendable {
    case nice, wait, yourTurn, oops, go, thanks, gg, hurry
}

enum NetMessage: Codable, Sendable {
    /// First message after connecting.
    case hello(protocolVersion: Int, playerName: String, skinId: String, unlockedWorld: Int)
    /// Host only: which level to load and who plays which hero.
    case startLevel(levelId: String, hostHero: Hero, seed: UInt32)
    /// 30 per second from each player.
    case heroState(HeroState)
    case powerUsed(hero: Hero, x: Float, y: Float, tick: UInt32)
    /// Host only: a shared object changed.
    case worldEvent(WorldEvent)
    /// Host only: full state of shared objects. Sent 15 times a second in this build (simpler than
    /// per-object events and small: one level has at most a few dozen objects).
    case worldSnapshot(WorldSnapshot)
    /// The same snapshot sent reliably every 2 s (the plan's drift fix).
    case worldSnapshotReliable(WorldSnapshot)
    /// Host only.
    case death(hero: Hero, tick: UInt32)
    case restart
    case levelComplete(timeSeconds: Double, gems: Int)
    /// Host only: the lobby state (level picked, heroes) so both phones show the same lobby.
    case lobby(levelId: String, hostHero: Hero, hostReady: Bool)
    case ready(Bool)
    case leave
    case ping(x: Float, y: Float)
    case emote(Emote)
    case paused(Bool)

    var delivery: Delivery {
        if case .heroState = self { return .unreliable }
        if case .worldSnapshot = self { return .unreliable }
        return .reliable
    }
}

struct FrozenTile: Codable, Sendable {
    var key: Int
    var left: Float
}

/// Every shared object of a level, in the level file's order.
struct WorldSnapshot: Codable, Sendable {
    var time: Double
    var plates: [Bool]
    var levers: [Bool]
    var gates: [Float]        // open amount 0…1, negative while closing
    var platforms: [Float]    // x, y pairs
    var blocks: [Float]       // x, y pairs
    var gems: [Bool]
    var melted: [Int]
    var frozen: [FrozenTile]
}

/// How often things are sent.
enum NetRates {
    static let heroStatePerSecond = 30.0
    static let snapshotInterval: TimeInterval = 1.0 / 15.0
    static let reliableSnapshotInterval: TimeInterval = 2
    static let disconnectWait: TimeInterval = 30
    /// Remote hero is drawn this far in the past and interpolated between received states.
    static let interpolationDelay: TimeInterval = 0.1
}

/// Anything that can send and receive NetMessages. GameKit for v1.
protocol MatchTransport: AnyObject {
    /// The other player, or nil while their phone is still connecting.
    var partner: MatchPartner? { get }
    /// The other phone has connected (only called if `partner` was nil at first).
    var onConnect: (() -> Void)? { get set }
    var onMessage: ((NetMessage) -> Void)? { get set }
    var onDisconnect: (() -> Void)? { get set }
    func send(_ message: NetMessage) throws
    func disconnect()
}

struct MatchPartner: Equatable {
    var id: String
    var name: String
}

/// GameKit transport. Messages are JSON-encoded to start with; switch heroState to a
/// fixed binary layout if bandwidth becomes a problem.
final class GameKitTransport: NSObject, MatchTransport, GKMatchDelegate {
    let match: GKMatch
    var onConnect: (() -> Void)?
    var onMessage: ((NetMessage) -> Void)?
    var onDisconnect: (() -> Void)?

    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init(match: GKMatch) {
        self.match = match
        super.init()
        match.delegate = self
    }

    /// GameKit hands over a match before the other phone is connected; until then nothing can be sent.
    var partner: MatchPartner? {
        guard match.expectedPlayerCount == 0, let p = match.players.first else { return nil }
        return MatchPartner(id: p.gamePlayerID, name: p.displayName)
    }

    func send(_ message: NetMessage) throws {
        let data = try encoder.encode(message)
        let mode: GKMatch.SendDataMode = message.delivery == .reliable ? .reliable : .unreliable
        try match.sendData(toAllPlayers: data, with: mode)
    }

    func match(_ match: GKMatch, didReceive data: Data, fromRemotePlayer player: GKPlayer) {
        guard let message = try? decoder.decode(NetMessage.self, from: data) else { return }
        DispatchQueue.main.async { [weak self] in self?.onMessage?(message) }
    }

    func match(_ match: GKMatch, player: GKPlayer, didChange state: GKPlayerConnectionState) {
        DispatchQueue.main.async { [weak self] in
            if state == .disconnected { self?.onDisconnect?() } else if state == .connected { self?.onConnect?() }
        }
    }

    func match(_ match: GKMatch, didFailWithError error: Error?) {
        DispatchQueue.main.async { [weak self] in self?.onDisconnect?() }
    }

    func disconnect() {
        match.delegate = nil
        match.disconnect()
    }
}

/// Turns a 6-letter room code into the number GameKit uses to match players
/// with the same code (GKMatchRequest.playerGroup). Uses a stable hash, not hashValue,
/// so both phones get the same number.
enum RoomCode {
    static let alphabet = Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789") // no 0/O, 1/I

    static func random() -> String {
        String((0..<6).map { _ in alphabet.randomElement()! })
    }

    static func playerGroup(for code: String) -> Int {
        var hash: UInt32 = 2166136261 // FNV-1a
        for byte in code.uppercased().utf8 {
            hash ^= UInt32(byte)
            hash = hash &* 16777619
        }
        return Int(hash & 0x7FFF_FFFF) | 1 // never 0, which means "no group"
    }

    static func matchRequest(for code: String) -> GKMatchRequest {
        let request = GKMatchRequest()
        request.minPlayers = 2
        request.maxPlayers = 2
        request.playerGroup = playerGroup(for: code)
        return request
    }
}
