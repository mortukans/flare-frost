// GameWorld.swift
// Flare & Frost — the level simulation. Pure Swift (no SpriteKit), stepped at a fixed 60 Hz.
// World coordinates are SpriteKit points: origin bottom-left, y up, 32 pt per tile.
// Heroes use a custom tile-grid platformer controller (no SpriteKit physics), as the plan asks.

import Foundation
import CoreGraphics

struct HeroInput: Equatable {
    var moveX: CGFloat = 0
    var jumpHeld = false
    var jumpPressed = false   // edge, consumed by one step
    var powerPressed = false  // edge, consumed by one step
}

enum GameEvent: Equatable {
    case jumped(Hero)
    case landed(Hero)
    case died(Hero)
    case power(Hero, hit: Bool)
    case plate(String, Bool)
    case lever(String, Bool)
    case gate(String, Bool)
    case gem(Hero, Int)
    case atDoor(Hero, Bool)
    case completed
    case blockReset(from: CGPoint, to: CGPoint)
}

final class HeroBody {
    let hero: Hero
    var pos: CGPoint            // bottom-centre of the hitbox
    var vel = CGVector.zero
    var onGround = false
    var facingRight = true
    var coyote: Double = 0
    var buffer: Double = 0
    var cutAllowed = false
    var cooldown: Double = 0
    var alive = true
    var atDoor = false
    var remote = false          // driven by the network, not simulated here
    var pushing = false
    var airTime: Double = 0
    static let width: CGFloat = 22
    static let height: CGFloat = 28

    init(hero: Hero, pos: CGPoint) {
        self.hero = hero
        self.pos = pos
    }

    var rect: CGRect {
        CGRect(x: pos.x - Self.width / 2, y: pos.y, width: Self.width, height: Self.height)
    }
}

struct PlateState { let id: String; let rect: CGRect; var pressed = false }
struct LeverState { let id: String; let rect: CGRect; var on = false; var touching: Set<Hero> = [] }
struct GateState { let id: String; let rect: CGRect; let openWhen: [String]; var open = false; var amount: CGFloat = 0 }
struct ElementGateState { let id: String; let rect: CGRect; let allows: Hero }
struct GemState { let hero: Hero; let rect: CGRect; var collected = false }
/// Updraft (World 3): lifts a hero who is in the air inside `rect`; standing in it does nothing.
struct FanState { let id: String; let rect: CGRect; let activeWhile: [String]; var liftsBlocks = false }

struct PlatformState {
    let id: String
    let from: CGPoint
    let to: CGPoint
    let size: CGSize
    let speed: CGFloat          // points per second
    let activeWhile: [String]
    var origin: CGPoint
    var delta = CGVector.zero
    var rect: CGRect { CGRect(origin: origin, size: size) }
}

struct BlockState {
    let id: String
    var origin: CGPoint
    var start: CGPoint = .zero
    var sinks = false
    var vy: CGFloat = 0
    var delta = CGVector.zero
    var rect: CGRect { CGRect(origin: origin, size: CGSize(width: 32, height: 32)) }
}

private enum SolidKind: Equatable { case tile, gate, platform(Int), block(Int), elementGate }
private struct Solid { let rect: CGRect; let kind: SolidKind }

final class GameWorld {
    let level: Level
    let ts: CGFloat
    let cols: Int
    let rows: Int
    private(set) var tiles: [[Tile]]
    /// Frozen water surface tiles: key → seconds left.
    private(set) var frozen: [Int: Double] = [:]
    /// Ice wall tiles melted by Flare (they stay melted).
    private(set) var melted: Set<Int> = []
    private(set) var heroes: [Hero: HeroBody] = [:]
    var plates: [PlateState] = []
    var levers: [LeverState] = []
    var gates: [GateState] = []
    var platforms: [PlatformState] = []
    var blocks: [BlockState] = []
    var elementGates: [ElementGateState] = []
    var fans: [FanState] = []
    var gems: [GemState] = []
    let doors: [Hero: CGRect]
    var time: Double = 0
    var completed = false
    /// false on an online guest: shared objects come from the host's snapshots.
    var authority = true
    var assist = false
    var events: [GameEvent] = []
    var size: CGSize { CGSize(width: CGFloat(cols) * ts, height: CGFloat(rows) * ts) }

    init(level: Level) {
        self.level = level
        ts = CGFloat(level.tileSize)
        cols = level.width
        rows = level.height
        tiles = level.tiles.map { row in row.map { Tile(rawValue: $0) ?? .empty } }
        var d: [Hero: CGRect] = [:]
        for h in Hero.allCases {
            if let p = level.door(for: h) {
                d[h] = CGRect(x: CGFloat(p.x) * ts, y: CGFloat(level.height - 2 - p.y) * ts, width: ts, height: ts * 2)
            }
        }
        doors = d
        for h in Hero.allCases {
            let s = level.spawn(for: h) ?? TilePoint(x: 1, y: level.height - 3)
            heroes[h] = HeroBody(hero: h, pos: CGPoint(x: (CGFloat(s.x) + 0.5) * ts, y: CGFloat(level.height - 1 - s.y) * ts))
        }
        for g in level.gems {
            let c = tileRect(g.x, g.y)
            gems.append(GemState(hero: g.hero, rect: CGRect(x: c.midX - 8, y: c.midY - 8, width: 16, height: 16)))
        }
        for o in level.objects { addObject(o) }
        updateSwitches(initial: true)
    }

    private func addObject(_ o: LevelObject) {
        let x = o.x ?? 0, y = o.y ?? 0
        switch o.type {
        case .pressurePlate:
            let w = CGFloat(o.width ?? 1) * ts
            let base = tileRect(x, y)
            plates.append(PlateState(id: o.id, rect: CGRect(x: base.minX + 2, y: base.minY, width: w - 4, height: 6)))
        case .lever:
            levers.append(LeverState(id: o.id, rect: tileRect(x, y).insetBy(dx: 6, dy: 0)))
        case .gate:
            let h = CGFloat(o.height ?? 2) * ts
            let bottom = tileRect(x, y + (o.height ?? 2) - 1).minY
            // `width` > 1: one wide gate (a trapdoor row) instead of several 1-tile gates (R5 density).
            let w = CGFloat(o.width ?? 1) * ts
            gates.append(GateState(id: o.id, rect: CGRect(x: CGFloat(x) * ts + 4, y: bottom, width: w - 8, height: h), openWhen: o.openWhen ?? []))
        case .movingPlatform:
            let w = CGFloat(o.width ?? 2) * ts
            let from = o.from.map { tileRect($0.x, $0.y).origin } ?? tileRect(x, y).origin
            let to = o.to.map { tileRect($0.x, $0.y).origin } ?? from
            let speed = CGFloat(o.speed ?? 2) * ts
            platforms.append(PlatformState(id: o.id, from: from, to: to, size: CGSize(width: w, height: 14), speed: speed,
                                           activeWhile: o.activeWhile ?? [], origin: CGPoint(x: from.x, y: from.y + ts - 14)))
        case .pushBlock:
            let o0 = tileRect(x, y).origin
            blocks.append(BlockState(id: o.id, origin: o0, start: o0, sinks: o.sinks ?? false))
        case .fireGate, .iceGate:
            let h = CGFloat(o.height ?? 2) * ts
            let bottom = tileRect(x, y + (o.height ?? 2) - 1).minY
            elementGates.append(ElementGateState(id: o.id, rect: CGRect(x: CGFloat(x) * ts, y: bottom, width: ts, height: h), allows: o.type == .fireGate ? .flare : .frost))
        case .fan:
            // (x, y) = bottom-left tile of the updraft (where a hero stands); it reaches `height` tiles up.
            let w = CGFloat(o.width ?? 1) * ts, h = CGFloat(o.height ?? 4) * ts
            fans.append(FanState(id: o.id, rect: CGRect(x: CGFloat(x) * ts, y: tileRect(x, y).minY, width: w, height: h), activeWhile: o.activeWhile ?? [], liftsBlocks: o.liftsBlocks ?? false))
        case .steamVent, .mirror, .lightEmitter, .crystal:
            break   // Not in this build.
        }
    }

    // MARK: Grid helpers

    func tileRect(_ c: Int, _ r: Int) -> CGRect {
        CGRect(x: CGFloat(c) * ts, y: CGFloat(rows - 1 - r) * ts, width: ts, height: ts)
    }
    func col(_ x: CGFloat) -> Int { Int(floor(x / ts)) }
    func row(_ y: CGFloat) -> Int { rows - 1 - Int(floor(y / ts)) }
    func key(_ c: Int, _ r: Int) -> Int { r * cols + c }
    func tile(_ c: Int, _ r: Int) -> Tile {
        guard r >= 0, r < rows, c >= 0, c < cols else { return .stone }
        return tiles[r][c]
    }
    func isFrozen(_ c: Int, _ r: Int) -> Bool { frozen[key(c, r)] != nil }
    func frozenTimeLeft(_ c: Int, _ r: Int) -> Double { frozen[key(c, r)] ?? 0 }
    private func tileSolid(_ c: Int, _ r: Int) -> Bool {
        let t = tile(c, r)
        return t.isSolid || (t == .water && isFrozen(c, r))
    }

    func fanOn(_ f: FanState) -> Bool { f.activeWhile.isEmpty || f.activeWhile.allSatisfy(isActive) }
    func inFan(_ rect: CGRect) -> Bool { fans.contains { fanOn($0) && $0.rect.intersects(rect.insetBy(dx: 3, dy: 0)) } }

    func isActive(_ id: String) -> Bool {
        if let p = plates.first(where: { $0.id == id }) { return p.pressed }
        if let l = levers.first(where: { $0.id == id }) { return l.on }
        return false
    }

    private func solids(in area: CGRect, for hero: Hero?, excludingBlock: Int? = nil) -> [Solid] {
        var out: [Solid] = []
        let c0 = col(area.minX), c1 = col(area.maxX - 0.001)
        let r0 = row(area.maxY - 0.001), r1 = row(area.minY)
        if r0 <= r1 && c0 <= c1 {
            for r in r0...r1 { for c in c0...c1 where tileSolid(c, r) { out.append(Solid(rect: tileRect(c, r), kind: .tile)) } }
        }
        for g in gates where g.amount < 0.9 && g.rect.intersects(area) { out.append(Solid(rect: g.rect, kind: .gate)) }
        for (i, p) in platforms.enumerated() where p.rect.intersects(area) { out.append(Solid(rect: p.rect, kind: .platform(i))) }
        for (i, b) in blocks.enumerated() where i != excludingBlock && b.rect.intersects(area) { out.append(Solid(rect: b.rect, kind: .block(i))) }
        for e in elementGates where e.allows != hero && e.rect.intersects(area) { out.append(Solid(rect: e.rect, kind: .elementGate)) }
        return out
    }

    // MARK: Step

    func step(_ dt: Double, inputs: [Hero: HeroInput]) {
        guard !completed else { return }
        events.removeAll(keepingCapacity: true)
        time += dt

        if authority { movePlatforms(dt) }
        carryRiders()

        for h in Hero.allCases {
            guard let b = heroes[h], b.alive, !b.remote else { continue }
            stepHero(b, input: inputs[h] ?? HeroInput(), dt: dt)
        }
        if authority {
            pushByRemoteHeroes(dt)
            stepBlocks(dt)
        }
        for h in Hero.allCases { if let b = heroes[h], !b.remote { depenetrate(b) } }

        tickFrozen(dt)
        checkHazards()
        if authority {
            collectGems()
            updateSwitches(initial: false)
            animateGates(dt)
        }
        checkDoors()
        // On the guest, platform movement arrives in snapshots: carry riders by it once, not every step.
        if !authority { for i in platforms.indices { platforms[i].delta = .zero } }
    }

    private func stepHero(_ b: HeroBody, input: HeroInput, dt: Double) {
        b.cooldown = max(0, b.cooldown - dt)
        let onIce = false
        let accel: CGFloat = b.onGround ? (onIce ? Physics.iceAcceleration : Physics.groundAcceleration) : Physics.airAcceleration
        var speed = Physics.runSpeed
        if b.pushing { speed *= 0.65 }
        if inSafeLiquid(b) { speed *= 0.75 }
        let target = max(-1, min(1, input.moveX)) * speed
        let dv = accel * CGFloat(dt)
        if b.vel.dx < target { b.vel.dx = min(target, b.vel.dx + dv) } else if b.vel.dx > target { b.vel.dx = max(target, b.vel.dx - dv) }
        if input.moveX > 0.1 { b.facingRight = true } else if input.moveX < -0.1 { b.facingRight = false }

        // Jump: buffer + coyote time; releasing early cuts the jump.
        if input.jumpPressed { b.buffer = Physics.jumpBuffer }
        if b.onGround { b.coyote = Physics.coyoteTime } else { b.coyote -= dt }
        if b.buffer > 0 && b.coyote > 0 {
            b.vel.dy = Physics.jumpVelocity
            b.buffer = 0
            b.coyote = 0
            b.onGround = false
            b.cutAllowed = true
            events.append(.jumped(b.hero))
        }
        b.buffer = max(0, b.buffer - dt)
        if b.cutAllowed && !input.jumpHeld && b.vel.dy > 0 {
            b.vel.dy *= Physics.jumpCutMultiplier
            b.cutAllowed = false
        }
        if b.vel.dy <= 0 { b.cutAllowed = false }

        let gravity = Physics.gravity * (inSafeLiquid(b) ? 0.8 : 1)
        b.vel.dy = max(-Physics.maxFallSpeed, b.vel.dy - gravity * CGFloat(dt))
        // Updrafts lift a hero who is off the ground (standing in one does nothing; jump into it).
        if !b.onGround && inFan(b.rect) {
            b.vel.dy = min(FanPhysics.maxRise, b.vel.dy + FanPhysics.lift * CGFloat(dt))
            b.cutAllowed = false
        }

        if input.powerPressed && b.cooldown <= 0 { usePower(b.hero) }

        let wasGround = b.onGround
        moveHorizontal(b, dx: b.vel.dx * CGFloat(dt))
        moveVertical(b, dy: b.vel.dy * CGFloat(dt))
        if b.onGround && !wasGround && b.airTime > 0.12 { events.append(.landed(b.hero)) }
        b.airTime = b.onGround ? 0 : b.airTime + dt
    }

    private func moveHorizontal(_ b: HeroBody, dx: CGFloat) {
        guard dx != 0 else { b.pushing = false; return }
        var r = b.rect.offsetBy(dx: dx, dy: 0)
        b.pushing = false
        // Push blocks first (only where this phone owns shared objects).
        if authority {
            for i in blocks.indices where blocks[i].rect.intersects(r.insetBy(dx: 0, dy: 2)) {
                let want = dx > 0 ? r.maxX - blocks[i].rect.minX : r.minX - blocks[i].rect.maxX
                if b.onGround || inFan(b.rect) { moveBlock(i, dx: want); b.pushing = true }   // held up by an updraft counts as standing
            }
        }
        for s in solids(in: r.insetBy(dx: 0, dy: 0.5), for: b.hero) where s.rect.intersects(r.insetBy(dx: 0, dy: 0.5)) {
            if dx > 0 { r.origin.x = min(r.origin.x, s.rect.minX - r.width) } else { r.origin.x = max(r.origin.x, s.rect.maxX) }
            if case .block = s.kind { b.pushing = true }
            b.vel.dx = 0
        }
        b.pos.x = r.midX
    }

    private func moveVertical(_ b: HeroBody, dy: CGFloat) {
        var r = b.rect.offsetBy(dx: 0, dy: dy)
        b.onGround = false
        for s in solids(in: r.insetBy(dx: 0.5, dy: 0), for: b.hero) where s.rect.intersects(r.insetBy(dx: 0.5, dy: 0)) {
            if dy < 0 {
                r.origin.y = max(r.origin.y, s.rect.maxY)
                b.onGround = true
            } else if dy > 0 {
                r.origin.y = min(r.origin.y, s.rect.minY - r.height)
            }
            b.vel.dy = 0
        }
        b.pos.y = r.minY
    }

    /// Moves a block sideways as far as it can (it is stopped by walls and other blocks). Returns the distance moved.
    @discardableResult
    private func moveBlock(_ i: Int, dx: CGFloat) -> CGFloat {
        var r = blocks[i].rect.offsetBy(dx: dx, dy: 0)
        for s in solids(in: r.insetBy(dx: 0, dy: 1), for: nil, excludingBlock: i) where s.rect.intersects(r.insetBy(dx: 0, dy: 1)) {
            if dx > 0 { r.origin.x = min(r.origin.x, s.rect.minX - r.width) } else { r.origin.x = max(r.origin.x, s.rect.maxX) }
        }
        let moved = r.origin.x - blocks[i].origin.x
        blocks[i].origin.x = r.origin.x
        return moved
    }

    private func stepBlocks(_ dt: Double) {
        for i in blocks.indices {
            blocks[i].vy = max(-Physics.maxFallSpeed, blocks[i].vy - Physics.gravity * CGFloat(dt))
            // World 3 (designer R5): a fan marked liftsBlocks carries push blocks up its column, slower than heroes.
            let br = blocks[i].rect
            if let lifter = fans.first(where: { $0.liftsBlocks && fanOn($0) && $0.rect.intersects(br.insetBy(dx: 3, dy: 0)) }) {
                blocks[i].vy = min(FanPhysics.maxRise * 0.6, blocks[i].vy + FanPhysics.lift * CGFloat(dt))
                // Drift to the middle of the column (120 pt/s) so the block rises cleanly through a 1-tile gap.
                let cx = lifter.rect.minX + (lifter.rect.width - br.width) / 2
                if blocks[i].vy > 20 { blocks[i].origin.x += max(-2, min(2, cx - blocks[i].origin.x)) }   // only while rising
            }
            var r = blocks[i].rect.offsetBy(dx: 0, dy: blocks[i].vy * CGFloat(dt))
            for s in solids(in: r.insetBy(dx: 1, dy: 0), for: nil, excludingBlock: i) where s.rect.intersects(r.insetBy(dx: 1, dy: 0)) {
                if blocks[i].vy < 0 { r.origin.y = max(r.origin.y, s.rect.maxY) } else { r.origin.y = min(r.origin.y, s.rect.minY - r.height) }
                blocks[i].vy = 0
            }
            blocks[i].origin.y = r.origin.y
            // A block that sinks into water, lava or ooze pops back to its start, so a misplaced
            // push can never soft-lock the level (live test, 4-11). Levels that sink a block on
            // purpose mark it `sinks`.
            let c = col(blocks[i].origin.x + 16), rr = row(blocks[i].origin.y + 16)
            let t = tile(c, rr)
            if !blocks[i].sinks, (t == .water && !isFrozen(c, rr)) || t == .lava || t == .ooze {
                let from = CGPoint(x: blocks[i].rect.midX, y: blocks[i].rect.midY)
                blocks[i].origin = blocks[i].start
                blocks[i].vy = 0
                events.append(.blockReset(from: from, to: CGPoint(x: blocks[i].rect.midX, y: blocks[i].rect.midY)))
            }
        }
    }

    /// On the host, the partner's hero pushes blocks too (it is not simulated here, so use its reported speed).
    private func pushByRemoteHeroes(_ dt: Double) {
        for b in heroes.values where b.remote && b.alive && abs(b.vel.dx) > 20 {
            let probe = b.rect.offsetBy(dx: b.vel.dx > 0 ? 3 : -3, dy: 0).insetBy(dx: 0, dy: 2)
            for i in blocks.indices where blocks[i].rect.intersects(probe) {
                moveBlock(i, dx: b.vel.dx * 0.65 * CGFloat(dt))
            }
        }
    }

    private func movePlatforms(_ dt: Double) {
        for i in platforms.indices {
            let p = platforms[i]
            let active = p.activeWhile.isEmpty ? true : p.activeWhile.allSatisfy(isActive)
            let target0 = active ? p.to : p.from
            let target = CGPoint(x: target0.x, y: target0.y + ts - p.size.height)
            let dx = target.x - p.origin.x, dy = target.y - p.origin.y
            let dist = hypot(dx, dy)
            let stepLen = p.speed * CGFloat(dt)
            let move: CGVector = dist <= stepLen ? CGVector(dx: dx, dy: dy) : CGVector(dx: dx / dist * stepLen, dy: dy / dist * stepLen)
            platforms[i].origin.x += move.dx
            platforms[i].origin.y += move.dy
            platforms[i].delta = move
        }
    }

    /// Heroes and blocks standing on a moving platform move with it.
    private func carryRiders() {
        for p in platforms where p.delta != .zero {
            let before = p.rect.offsetBy(dx: -p.delta.dx, dy: -p.delta.dy)
            for b in heroes.values where !b.remote && b.alive {
                let r = b.rect
                if abs(r.minY - before.maxY) < 2 && r.maxX > before.minX + 1 && r.minX < before.maxX - 1 {
                    b.pos.x += p.delta.dx
                    b.pos.y += p.delta.dy
                }
            }
            if authority {
                for i in blocks.indices {
                    let r = blocks[i].rect
                    if abs(r.minY - before.maxY) < 2 && r.maxX > before.minX + 1 && r.minX < before.maxX - 1 {
                        blocks[i].origin.x += p.delta.dx
                        blocks[i].origin.y += p.delta.dy
                    }
                }
            }
        }
    }

    /// Pushes a hero out of anything solid that moved into it (a closing gate, a rising platform).
    private func depenetrate(_ b: HeroBody) {
        for _ in 0..<3 {
            let r = b.rect
            guard let s = solids(in: r.insetBy(dx: 1, dy: 1), for: b.hero).first(where: { $0.rect.intersects(r.insetBy(dx: 1, dy: 1)) }) else { return }
            let up = s.rect.maxY - r.minY, down = r.maxY - s.rect.minY
            let left = r.maxX - s.rect.minX, right = s.rect.maxX - r.minX
            let m = min(up, down, left, right)
            if m == up { b.pos.y += up; b.vel.dy = max(0, b.vel.dy); b.onGround = true }
            else if m == right { b.pos.x += right }
            else if m == left { b.pos.x -= left }
            else { b.pos.y -= down; b.vel.dy = min(0, b.vel.dy) }
        }
    }

    private func inSafeLiquid(_ b: HeroBody) -> Bool {
        let r = b.rect.insetBy(dx: 4, dy: 4)
        let c = col(r.midX), rr = row(r.midY)
        let t = tile(c, rr)
        return (t == .water && b.hero == .frost && !isFrozen(c, rr)) || (t == .lava && b.hero == .flare)
    }

    // MARK: Powers

    /// Frost freezes the water surface below; Flare melts ice walls and frozen water near it.
    @discardableResult
    func usePower(_ hero: Hero) -> Bool {
        guard let b = heroes[hero], b.alive else { return false }
        b.cooldown = hero == .frost ? Powers.freezeCooldown : Powers.heatPulseCooldown
        let hit = hero == .frost ? freeze(around: b.pos) : heat(around: CGPoint(x: b.pos.x, y: b.pos.y + HeroBody.height / 2))
        events.append(.power(hero, hit: hit))
        return hit
    }

    private func isSurface(_ c: Int, _ r: Int) -> Bool { tile(c, r) == .water && tile(c, r - 1) != .water }

    private func freeze(around p: CGPoint) -> Bool {
        let hc = col(p.x), hr = row(p.y + 1)
        var seeds: [(Int, Int)] = []
        for dc in -Powers.freezeRadiusTiles...Powers.freezeRadiusTiles {
            for dr in -1...5 {
                let c = hc + dc, r = hr + dr
                if isSurface(c, r) { seeds.append((c, r)) }
            }
        }
        guard !seeds.isEmpty else { return false }
        var done = Set<Int>()
        for (sc, sr) in seeds {
            for dir in [-1, 1] {
                var c = sc
                var n = 0
                while isSurface(c, sr) && n <= Powers.freezeSpreadTiles {
                    let k = key(c, sr)
                    if !done.contains(k) {
                        done.insert(k)
                        let rect = tileRect(c, sr)
                        let occupied = heroes.values.contains { $0.alive && $0.rect.insetBy(dx: 2, dy: 2).intersects(rect) }
                        if !occupied { frozen[k] = Powers.freezeDuration }
                    }
                    c += dir
                    n += 1
                }
            }
        }
        return true
    }

    private func heat(around p: CGPoint) -> Bool {
        let hc = col(p.x), hr = row(p.y)
        let radius = Powers.heatPulseRadiusTiles
        var hit = false
        var stack: [(Int, Int)] = []
        for dc in -radius...radius { for dr in -radius...radius where tile(hc + dc, hr + dr) == .iceWall { stack.append((hc + dc, hr + dr)) } }
        var count = 0
        while count < 40, let next = stack.popLast() {
            let (c, r) = next
            guard tile(c, r) == .iceWall else { continue }
            tiles[r][c] = .empty
            melted.insert(key(c, r))
            hit = true
            count += 1
            for (dc, dr) in [(1, 0), (-1, 0), (0, 1), (0, -1)] where tile(c + dc, r + dr) == .iceWall { stack.append((c + dc, r + dr)) }
        }
        for (k, _) in frozen {
            let c = k % cols, r = k / cols
            if abs(c - hc) <= radius + 1 && abs(r - hr) <= radius + 1 { frozen[k] = nil; hit = true }
        }
        return hit
    }

    private func tickFrozen(_ dt: Double) {
        guard !frozen.isEmpty else { return }
        let slow = assist ? 0.6 : 1.0
        for (k, v) in frozen {
            let left = v - dt * slow
            frozen[k] = left > 0 ? left : nil
        }
    }

    // MARK: Hazards, gems, switches, doors

    private func checkHazards() {
        for b in heroes.values where b.alive && !b.remote {
            let r = b.rect.insetBy(dx: 4, dy: 3)
            let c0 = col(r.minX), c1 = col(r.maxX), r0 = row(r.maxY), r1 = row(r.minY)
            guard r0 <= r1 else { continue }
            var dead = false
            for rr in r0...r1 {
                for c in c0...c1 {
                    let t = tile(c, rr)
                    if t.kills(b.hero) && !isFrozen(c, rr) {
                        // Liquids kill once the hero sinks into them, not when brushing the surface.
                        let tr = tileRect(c, rr)
                        let depth = (t == .ooze) ? 2 : 8
                        if r.minY < tr.maxY - CGFloat(depth) || isSurface(c, rr) == false { dead = true }
                    }
                }
            }
            if b.pos.y < -ts { dead = true }
            if dead {
                b.alive = false
                events.append(.died(b.hero))
            }
        }
    }

    private func collectGems() {
        for i in gems.indices where !gems[i].collected {
            if let b = heroes[gems[i].hero], b.alive, b.rect.intersects(gems[i].rect) {
                gems[i].collected = true
                events.append(.gem(gems[i].hero, i))
            }
        }
    }

    private func updateSwitches(initial: Bool) {
        let bodies = heroes.values.filter { $0.alive }
        for i in plates.indices {
            let zone = plates[i].rect.insetBy(dx: 0, dy: -3)
            let pressed = bodies.contains { $0.rect.intersects(zone) } || blocks.contains { $0.rect.insetBy(dx: 2, dy: 0).intersects(zone) }
            if pressed != plates[i].pressed {
                plates[i].pressed = pressed
                if !initial { events.append(.plate(plates[i].id, pressed)) }
            }
        }
        for i in levers.indices {
            var touching: Set<Hero> = []
            for b in bodies where b.rect.intersects(levers[i].rect) { touching.insert(b.hero) }
            if !initial && !touching.subtracting(levers[i].touching).isEmpty {
                levers[i].on.toggle()
                events.append(.lever(levers[i].id, levers[i].on))
            }
            levers[i].touching = touching
        }
        for i in gates.indices {
            let open = gates[i].openWhen.isEmpty ? false : gates[i].openWhen.allSatisfy(isActive)
            if open != gates[i].open {
                gates[i].open = open
                if !initial { events.append(.gate(gates[i].id, open)) }
            }
        }
    }

    private func animateGates(_ dt: Double) {
        for i in gates.indices {
            let target: CGFloat = gates[i].open ? 1 : 0
            let s = CGFloat(dt) * 4
            if gates[i].amount < target { gates[i].amount = min(target, gates[i].amount + s) }
            else if gates[i].amount > target { gates[i].amount = max(target, gates[i].amount - s) }
        }
    }

    private func checkDoors() {
        var all = true
        for h in Hero.allCases {
            guard let b = heroes[h], let door = doors[h] else { all = false; continue }
            let at = b.alive && (b.onGround || b.remote) && door.insetBy(dx: 2, dy: 0).contains(CGPoint(x: b.pos.x, y: b.pos.y + 4))
            if at != b.atDoor {
                b.atDoor = at
                events.append(.atDoor(h, at))
            }
            if !at { all = false }
        }
        if all && authority && !completed {
            completed = true
            events.append(.completed)
        }
    }

    // MARK: Online

    var gemsCollected: (flare: Int, frost: Int, flareTotal: Int, frostTotal: Int) {
        var a = 0, b = 0, at = 0, bt = 0
        for g in gems {
            if g.hero == .flare { at += 1; if g.collected { a += 1 } } else { bt += 1; if g.collected { b += 1 } }
        }
        return (a, b, at, bt)
    }

    func setRemote(_ hero: Hero, remote: Bool) { heroes[hero]?.remote = remote }

    func applyRemote(_ s: HeroState) {
        guard let b = heroes[s.hero], b.remote else { return }
        b.pos = CGPoint(x: CGFloat(s.x), y: CGFloat(s.y))
        b.vel = CGVector(dx: CGFloat(s.velocityX), dy: CGFloat(s.velocityY))
        b.facingRight = s.facingRight
        b.onGround = s.animation & 1 == 1
        b.alive = true
    }

    func snapshot() -> WorldSnapshot {
        WorldSnapshot(
            time: time,
            plates: plates.map { $0.pressed },
            levers: levers.map { $0.on },
            gates: gates.map { Float($0.amount) * ($0.open ? 1 : -1) },
            platforms: platforms.flatMap { [Float($0.origin.x), Float($0.origin.y)] },
            blocks: blocks.flatMap { [Float($0.origin.x), Float($0.origin.y)] },
            gems: gems.map { $0.collected },
            melted: Array(melted),
            frozen: frozen.map { FrozenTile(key: $0.key, left: Float($0.value)) }
        )
    }

    func apply(_ s: WorldSnapshot) {
        for (i, v) in s.plates.enumerated() where i < plates.count { plates[i].pressed = v }
        for (i, v) in s.levers.enumerated() where i < levers.count { levers[i].on = v }
        for (i, v) in s.gates.enumerated() where i < gates.count { gates[i].amount = CGFloat(abs(v)); gates[i].open = v > 0 }
        for i in platforms.indices where i * 2 + 1 < s.platforms.count {
            let o = CGPoint(x: CGFloat(s.platforms[i * 2]), y: CGFloat(s.platforms[i * 2 + 1]))
            platforms[i].delta = CGVector(dx: o.x - platforms[i].origin.x, dy: o.y - platforms[i].origin.y)
            platforms[i].origin = o
        }
        for i in blocks.indices where i * 2 + 1 < s.blocks.count {
            blocks[i].origin = CGPoint(x: CGFloat(s.blocks[i * 2]), y: CGFloat(s.blocks[i * 2 + 1]))
        }
        for (i, v) in s.gems.enumerated() where i < gems.count {
            if v && !gems[i].collected { events.append(.gem(gems[i].hero, i)) }
            gems[i].collected = v
        }
        for k in s.melted where !melted.contains(k) {
            let c = k % cols, r = k / cols
            if r < rows && c < cols { tiles[r][c] = .empty; melted.insert(k) }
        }
        frozen = Dictionary(uniqueKeysWithValues: s.frozen.map { ($0.key, Double($0.left)) })
        time = s.time
    }
}
