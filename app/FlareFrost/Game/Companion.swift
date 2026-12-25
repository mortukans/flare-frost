// Companion.swift
// Solo companion ("buddy"), designer hand-off FlareAndFrost-Solo-Companion (COMPANION-SPEC.md).
// You play one hero; the game plays the other with the same physics: the brain produces a HeroInput
// that goes into GameWorld.step exactly like the player's.
//
// Pieces:
//  - CompanionScript / CompanionJob / CompanionCondition: the level JSON `companion` block (format v2).
//  - CompanionNav: a tile graph for the buddy's hero. Walk edges between standable tiles; jump and
//    fall edges found by simulating the real jump arc (Physics constants) and kept only if they land
//    without touching a tile that kills that hero. Rebuilt when the world changes (ice, gates, lifts).
//  - CompanionBrain: job runner (when / until / after), follow, catch-up teleport, stuck nudges,
//    line picking with cooldowns.
//  - LineBook: Resources/companion-lines.json.

import Foundation
import CoreGraphics

// MARK: - Level JSON (v2)

struct CompanionScript: Codable, Sendable {
    var version: Int
    var flare: [CompanionJob]?   // used when Flare is the buddy (the player plays Frost)
    var frost: [CompanionJob]?   // used when Frost is the buddy (the player plays Flare)

    func jobs(for buddy: Hero) -> [CompanionJob] { (buddy == .flare ? flare : frost) ?? [] }
}

struct CompanionJob: Codable, Sendable {
    enum Action: String, Codable, Sendable { case usePower, holdPlate, pullLever, pushBlock, collectGem, waitAt, goTo, goToDoor }
    enum Facing: String, Codable, Sendable { case left, right }

    var id: String
    var `do`: Action
    var at: TilePoint?
    var face: Facing?
    var target: String?
    var gem: Int?
    var to: TilePoint?
    var when: CompanionCondition?
    var until: CompanionCondition
    var say: String?
    var hint: String?
    var hintAt: TilePoint?
    var hintPoint: TilePoint?
    var optional: Bool?
    /// Tall levels: `until` only counts once the job has started (and the buddy has reached a `waitAt` spot).
    var strict: Bool?
}

struct CompanionCondition: Codable, Sendable {
    struct Near: Codable, Sendable { var x: Int; var y: Int; var r: Int }
    struct Past: Codable, Sendable { var x: Int; var dir: CompanionJob.Facing? }
    struct Region: Codable, Sendable { var x0: Int; var x1: Int; var y0: Int; var y1: Int }
    struct ObjectAt: Codable, Sendable { var id: String; var end: String }

    var after: [String]?
    var playerNear: Near?
    var playerPast: Past?
    /// The player's tile is inside this rectangle (edges included).
    var playerIn: Region?
    var playerDirection: CompanionJob.Facing?
    /// waterFrozen, iceMelted, leverPulled, platePressed, gem. In `until` it means "since this job started".
    var event: String?
    var objectOn: String?
    var objectAt: ObjectAt?
    var gemCollected: Int?
    var atDoor: Bool?
    var seconds: Double?
}

/// Tuning (spec §12). Kept together so they can move to remote config later.
enum CompanionTuning {
    static let followMinTiles = 2, followMaxTiles = 3
    static let reactionDelay: ClosedRange<Double> = 0.25...0.45
    static let replanInterval = 0.25
    static let catchUpDistanceTiles = 9
    static let noPathSeconds = 3.0
    static let frozenWaterMinSecondsLeft = 2.5
    static let stuckSeconds = 60.0, stuckDeaths = 3
    static let hintLevel2Delay = 45.0
    static let maxNudgesPerAttempt = 3
    static let lineCooldown = 8.0, sameLineCooldown = 300.0, reactionCooldown = 20.0
    static let idleFunAfter = 4.0
    static let usePowerRetry = 1.5
    static let maxGemDetour = 12
}

// MARK: - Navigation

/// A frozen copy of what the graph needs, so it can be built off the main thread.
extension NavMove {
    /// Identifies a move across graph rebuilds (a move that killed the buddy is not tried again).
    var id: String { "\(from)>\(to)\(jump ? "j" : "f")" }
}

struct NavSnapshot {
    let hero: Hero
    let cols: Int, rows: Int, ts: CGFloat
    let tiles: [[Tile]]
    /// Water tiles that are frozen with enough time left to stand on.
    let solidIce: Set<Int>
    /// Solid rectangles of objects: closed gates, element gates the hero can't pass, blocks, lifts.
    let objectSolids: [CGRect]
    /// Lever tiles that are already on (avoid walking through them: touching toggles them back).
    let avoid: Set<Int>
    /// Updrafts that are on (World 3).
    var fans: [CGRect] = []
    /// Tall levels: only these rows are planned, and jumps must work from a little off the middle too.
    var rowLo = 0, rowHi = Int.max, tall = false
    let signature: String
    /// Flat lookups made once: the jump simulation asks these millions of times.
    private let solidGrid: [Bool], lethalGrid: [Bool]

    init(hero: Hero, cols: Int, rows: Int, ts: CGFloat, tiles: [[Tile]], solidIce: Set<Int>, objectSolids: [CGRect], avoid: Set<Int>, signature: String) {
        self.hero = hero; self.cols = cols; self.rows = rows; self.ts = ts; self.tiles = tiles
        self.solidIce = solidIce; self.objectSolids = objectSolids; self.avoid = avoid; self.signature = signature
        var solid = [Bool](repeating: false, count: cols * rows), lethal = solid
        for r in 0..<rows {
            for c in 0..<cols {
                let k = r * cols + c, t = tiles[r][c], iced = t == .water && solidIce.contains(k)
                solid[k] = t.isSolid || iced
                lethal[k] = t.kills(hero) && !iced
            }
        }
        solidGrid = solid; lethalGrid = lethal
    }

    /// Areas (level points) where something the graph depends on differs from another snapshot of the same level.
    func changes(from o: NavSnapshot) -> [CGRect] {
        var out: [CGRect] = []
        for r in 0..<rows {
            for c in 0..<cols {
                let k = key(c, r)
                if tiles[r][c] != o.tiles[r][c] || solidIce.contains(k) != o.solidIce.contains(k) || avoid.contains(k) != o.avoid.contains(k) { out.append(tileRect(c, r)) }
            }
        }
        out += objectSolids.filter { !o.objectSolids.contains($0) } + o.objectSolids.filter { !objectSolids.contains($0) }
        // A fan matters to every tile within 3 columns of it, at any height (long waits before steering).
        for f in fans.filter({ !o.fans.contains($0) }) + o.fans.filter({ !fans.contains($0) }) {
            out.append(CGRect(x: f.minX - 3 * ts, y: -1e6, width: f.width + 6 * ts, height: 2e6))
        }
        return out
    }

    func key(_ c: Int, _ r: Int) -> Int { r * cols + c }
    func tile(_ c: Int, _ r: Int) -> Tile {
        guard r >= 0, r < rows, c >= 0, c < cols else { return .stone }
        return tiles[r][c]
    }
    func tileRect(_ c: Int, _ r: Int) -> CGRect { CGRect(x: CGFloat(c) * ts, y: CGFloat(rows - 1 - r) * ts, width: ts, height: ts) }
    func col(_ x: CGFloat) -> Int { Int(floor(x / ts)) }
    func row(_ y: CGFloat) -> Int { rows - 1 - Int(floor(y / ts)) }

    func tileSolid(_ c: Int, _ r: Int) -> Bool {
        guard r >= 0, r < rows, c >= 0, c < cols else { return Tile.stone.isSolid }
        return solidGrid[r * cols + c]
    }
    func lethal(_ c: Int, _ r: Int) -> Bool {
        guard r >= 0, r < rows, c >= 0, c < cols else { return false }
        return lethalGrid[r * cols + c]
    }
    func safeLiquid(_ c: Int, _ r: Int) -> Bool {
        let t = tile(c, r)
        return (t == .water && hero == .frost && !solidIce.contains(key(c, r))) || (t == .lava && hero == .flare)
    }

    func solid(_ rect: CGRect) -> Bool {
        let c0 = col(rect.minX), c1 = col(rect.maxX - 0.001)
        let r0 = row(rect.maxY - 0.001), r1 = row(rect.minY)
        if r0 <= r1 && c0 <= c1 {
            for r in r0...r1 { for c in c0...c1 where tileSolid(c, r) { return true } }
        }
        return objectSolids.contains { $0.intersects(rect) }
    }
    /// Conservative: any lethal tile touching the hero (no "surface brush" leniency).
    func inFan(_ body: CGRect) -> Bool { fans.contains { $0.intersects(body.insetBy(dx: 3, dy: 0)) } }

    func touchesLethal(_ rect: CGRect) -> Bool {
        let r = rect.insetBy(dx: 2, dy: 2)
        let c0 = col(r.minX), c1 = col(r.maxX), r0 = row(r.maxY), r1 = row(r.minY)
        guard r0 <= r1, c0 <= c1 else { return false }
        for rr in r0...r1 { for c in c0...c1 where lethal(c, rr) { return true } }
        return false
    }

    /// Where a hero standing on this tile is (bottom-centre).
    func standPoint(_ c: Int, _ r: Int) -> CGPoint { CGPoint(x: (CGFloat(c) + 0.5) * ts, y: CGFloat(rows - 1 - r) * ts) }

    func heroRect(_ p: CGPoint) -> CGRect { CGRect(x: p.x - HeroBody.width / 2, y: p.y, width: HeroBody.width, height: HeroBody.height) }

    /// A hero can stand here: room for the body, no lethal tile, and support below (ground, ice, a lift
    /// top, or the floor under a liquid the hero is safe in).
    func standable(_ c: Int, _ r: Int) -> Bool {
        guard c >= 0, c < cols, r >= max(0, rowLo), r <= min(rows - 1, rowHi) else { return false }
        let p = standPoint(c, r)
        let body = heroRect(p)
        if solid(body.insetBy(dx: 1, dy: 1)) || touchesLethal(body) { return false }
        let feet = CGRect(x: body.minX + 2, y: body.minY - 3, width: body.width - 4, height: 3)
        return solid(feet)
    }
}

/// Inputs to follow one edge. The steering replays exactly what the simulation did.
struct NavMove: Equatable {
    enum Kind { case walk, air }
    let kind: Kind
    let from: Int
    let to: Int
    let jump: Bool
    let hold: Double        // seconds jump is held (0 = released at once)
    let moveDelay: Double   // seconds before steering sideways (jump straight up first)
    let cost: Double
}

final class CompanionNav {
    let snap: NavSnapshot
    private(set) var nodes: Set<Int> = []
    private(set) var edges: [Int: [NavMove]] = [:]
    /// Per tile: everything its simulated moves touched. While nothing changes in there, its moves stay the same.
    private var areas: [Int: CGRect] = [:]
    /// Tiles simulated anew by this build (the rest were reused).
    private(set) var rebuilt = 0
    private var x0: CGFloat = 0, x1: CGFloat = 0, y0: CGFloat = 0, y1: CGFloat = 0

    /// How many recent maps are kept for reuse (gates open and close between the same few states).
    static let history = 6

    /// `previous`: the last few maps of the same level. Tiles whose surroundings look the same as in one of
    /// them keep its moves; the result is exactly what a full build gives (testReusedNavEqualsFullBuild).
    init(snapshot: NavSnapshot, previous: [CompanionNav] = []) {
        snap = snapshot
        build(previous)
    }

    private static func canReuse(_ area: CGRect, _ changes: [CGRect], _ a: NavSnapshot, _ b: NavSnapshot) -> Bool {
        // Near the edge of the planned rows: moves may appear or disappear.
        let top = max(0, a.row(area.maxY)), bottom = min(a.rows - 1, a.row(area.minY))
        if top < max(a.rowLo, b.rowLo) || bottom > min(a.rowHi, b.rowHi) { return false }
        return !changes.contains { $0.intersects(area) }
    }

    static let holds: [Double] = [0.05, 0.14, 0.26, 1.0]

    private func build(_ previous: [CompanionNav]) {
        let s = snap
        for r in 0..<s.rows { for c in 0..<s.cols where s.standable(c, r) { nodes.insert(s.key(c, r)) } }
        let past = previous.map { (nav: $0, changes: s.changes(from: $0.snap)) }
        for k in nodes {
            if let old = past.first(where: { p in p.nav.areas[k].map { Self.canReuse($0, p.changes, p.nav.snap, s) } ?? false }) {
                edges[k] = old.nav.edges[k]
                areas[k] = old.nav.areas[k]
                continue
            }
            rebuilt += 1
            let c = k % s.cols, r = k / s.cols
            let p0 = s.standPoint(c, r)
            x0 = p0.x - s.ts; x1 = p0.x + s.ts; y0 = p0.y; y1 = p0.y
            var out: [NavMove] = []
            var reached: Set<Int> = [k]
            for dc in [-1, 1] where nodes.contains(s.key(c + dc, r)) {
                out.append(NavMove(kind: .walk, from: k, to: s.key(c + dc, r), jump: false, hold: 0, moveDelay: 0, cost: 1 + avoidCost(c + dc, r)))
                reached.insert(s.key(c + dc, r))
            }
            // Walking off a ledge (fall), then jumps toward each column within 5.
            for dc in [-1, 1] {
                if let land = simulate(c, r, toCol: c + dc, jump: false, hold: 0, delay: 0), !reached.contains(land) {
                    reached.insert(land)
                    out.append(NavMove(kind: .air, from: k, to: land, jump: false, hold: 0, moveDelay: 0, cost: cost(k, land) + 0.5))
                }
            }
            // Seconds before steering sideways; long waits (ride an updraft up first) only from tiles near a fan.
            let x = (CGFloat(c) + 0.5) * s.ts
            let nearFan = s.fans.contains { x > $0.minX - 3 * s.ts && x < $0.maxX + 3 * s.ts }
            let delays: [Double] = nearFan ? [0, 0.22, 0.6, 1.0, 1.5] : [0, 0.22]
            for dc in -5...5 {
                for delay in delays where !(delay > 0 && dc == 0) {
                    for hold in Self.holds {
                        guard let land = simulate(c, r, toCol: c + dc, jump: true, hold: hold, delay: delay) else { continue }
                        if reached.contains(land) { continue }
                        if s.tall, simulate(c, r, toCol: c + dc, jump: true, hold: hold, delay: delay, offset: -3) != land
                            || simulate(c, r, toCol: c + dc, jump: true, hold: hold, delay: delay, offset: 3) != land { continue }
                        reached.insert(land)
                        out.append(NavMove(kind: .air, from: k, to: land, jump: true, hold: hold, moveDelay: delay, cost: cost(k, land) + 1.5))
                    }
                }
            }
            edges[k] = out
            // Margin: half the body + 3 for lethal tiles, and the step tried before a wall, floor or ceiling stopped it.
            areas[k] = CGRect(x: x0 - 24, y: y0 - 24, width: x1 - x0 + 48, height: y1 - y0 + 24 + HeroBody.height + 16)
        }
    }

    private func avoidCost(_ c: Int, _ r: Int) -> Double { snap.avoid.contains(snap.key(c, r)) ? 30 : 0 }

    private func cost(_ a: Int, _ b: Int) -> Double {
        let ca = a % snap.cols, ra = a / snap.cols, cb = b % snap.cols, rb = b / snap.cols
        return Double(abs(ca - cb)) + Double(abs(ra - rb)) * 0.7 + avoidCost(cb, rb)
    }

    /// Steering rule shared by the simulation and the real buddy: after `delay`, run toward the target
    /// column's centre, ease off in the last tile.
    static func steer(x: CGFloat, targetX: CGFloat, t: Double, delay: Double) -> CGFloat {
        guard t >= delay else { return 0 }
        let dx = targetX - x
        if abs(dx) < 3 { return 0 }
        return max(-1, min(1, dx / 20))
    }

    /// Simulates one move from rest at the centre of (c, r). Returns the node it settles on, or nil if
    /// it touches a lethal tile, leaves the level or never lands.
    private func simulate(_ c: Int, _ r: Int, toCol tc: Int, jump: Bool, hold: Double, delay: Double, offset: CGFloat = 0) -> Int? {
        let s = snap
        guard tc >= 0, tc < s.cols else { return nil }
        var p = s.standPoint(c, r)
        p.x += offset
        var v = CGVector.zero
        var onGround = true
        var cut = jump
        let targetX = (CGFloat(tc) + 0.5) * s.ts
        let dt = Physics.fixedStep
        if jump { v.dy = Physics.jumpVelocity; onGround = false }
        var t = 0.0
        var left = false
        var settled = 0.0
        var blocked = 0.0
        // Consecutive frames in the air (a walking hero is never lifted by a one-frame ground glitch).
        var airFrames = jump ? 2 : 0
        let horizon = delay > 0.22 ? 3.2 : 2.4
        while t < horizon {
            let body = s.heroRect(p)
            let liquid = s.safeLiquid(s.col(body.midX), s.row(body.midY))
            let moveX = Self.steer(x: p.x, targetX: targetX, t: t, delay: delay)
            let accel = onGround ? Physics.groundAcceleration : Physics.airAcceleration
            let target = moveX * Physics.runSpeed * (liquid ? 0.75 : 1)
            let dv = accel * CGFloat(dt)
            if v.dx < target { v.dx = min(target, v.dx + dv) } else if v.dx > target { v.dx = max(target, v.dx - dv) }
            if cut && t >= hold && v.dy > 0 { v.dy *= Physics.jumpCutMultiplier; cut = false }
            if v.dy <= 0 { cut = false }
            v.dy = max(-Physics.maxFallSpeed, v.dy - Physics.gravity * (liquid ? 0.8 : 1) * CGFloat(dt))
            if !onGround && airFrames >= 2 && s.inFan(body) { v.dy = min(FanPhysics.maxRise, v.dy + FanPhysics.lift * CGFloat(dt)); cut = false }
            // Horizontal, then vertical, stopping at solids (as GameWorld does).
            var nb = body.offsetBy(dx: v.dx * CGFloat(dt), dy: 0)
            if s.solid(nb.insetBy(dx: 0, dy: 0.5)) { nb = body; v.dx = 0 }
            var vb = nb.offsetBy(dx: 0, dy: v.dy * CGFloat(dt))
            onGround = false
            if s.solid(vb.insetBy(dx: 0.5, dy: 0)) {
                if v.dy < 0 {
                    // Snap onto the top of what is below.
                    var y = vb.minY
                    for _ in 0..<40 where s.solid(CGRect(x: vb.minX + 0.5, y: y, width: vb.width - 1, height: vb.height)) { y += 1 }
                    vb.origin.y = y
                    onGround = true
                } else {
                    vb = nb
                }
                v.dy = 0
            }
            p = CGPoint(x: vb.midX, y: vb.minY)
            x0 = min(x0, p.x); x1 = max(x1, p.x); y0 = min(y0, p.y); y1 = max(y1, p.y)
            // A few points of margin: the real buddy never ends up quite where the simulation did.
            if s.touchesLethal(vb.insetBy(dx: -3, dy: 0).offsetBy(dx: 0, dy: -3)) || p.y < 0 { return nil }
            if !onGround { left = true; airFrames += 1 } else { airFrames = 0 }
            t += dt
            // Pressing against a wall on the ground: this move does not go anywhere new.
            if onGround && abs(v.dx) < 1 && Self.steer(x: p.x, targetX: targetX, t: t, delay: delay) != 0 {
                blocked += dt
                if blocked > 0.15 && (left || !jump) { return nil }
            } else { blocked = 0 }
            if onGround && (left || !jump) {
                let home = s.col(p.x) == c && s.row(p.y + 1) == r
                if abs(v.dx) < 8 && Self.steer(x: p.x, targetX: targetX, t: t, delay: delay) == 0 {
                    settled += dt
                    if settled > 0.05 {
                        let k = s.key(s.col(p.x), s.row(p.y + 1))
                        return home || !nodes.contains(k) ? nil : k
                    }
                }
            }
        }
        return nil
    }

    /// Cheapest moves from `start` to `goal` (Dijkstra; the graph has a few hundred nodes).
    func path(from start: Int, to goal: Int, banned: Set<String> = []) -> [NavMove]? {
        guard nodes.contains(start), nodes.contains(goal) else { return nil }
        if start == goal { return [] }
        var dist: [Int: Double] = [start: 0]
        var prev: [Int: NavMove] = [:]
        var open: Set<Int> = [start]
        var closed: Set<Int> = []
        while let u = open.min(by: { (dist[$0, default: .infinity], $0) < (dist[$1, default: .infinity], $1) }) {
            open.remove(u)
            if u == goal { break }
            closed.insert(u)
            for e in edges[u] ?? [] where !closed.contains(e.to) && !banned.contains(e.id) {
                let d = dist[u, default: .infinity] + e.cost
                if d < dist[e.to, default: .infinity] { dist[e.to] = d; prev[e.to] = e; open.insert(e.to) }
            }
        }
        guard prev[goal] != nil else { return nil }
        var out: [NavMove] = []
        var n = goal
        while n != start, let e = prev[n] { out.append(e); n = e.from }
        return out.reversed()
    }

    /// The standable node nearest to a tile (for goals that sit in the air).
    func nearestNode(to c: Int, _ r: Int, within: Int = 4) -> Int? {
        var best: (Int, Int)?
        for k in nodes {
            let d = abs(k % snap.cols - c) * 2 + abs(k / snap.cols - r)
            if d <= within * 2, best == nil || (d, k) < (best!.1, best!.0) { best = (k, d) }
        }
        return best?.0
    }
}

extension GameWorld {
    /// What the buddy's graph needs, copied from the live world.
    func navSnapshot(for hero: Hero) -> NavSnapshot {
        // Tall levels: only the rows around the buddy are planned (re-made when it has climbed on).
        let tall = level.isTall
        let base = tall ? (heroTile(hero)?.y ?? 0) / 4 * 4 : 0
        let lo = tall ? base - 10 : 0, hi = tall ? base + 11 : rows - 1
        let top = CGFloat(rows - (lo - 4)) * ts, bottom = CGFloat(rows - 1 - (hi + 4)) * ts
        func near(_ r: CGRect) -> Bool { !tall || (r.minY < top && r.maxY > bottom) }
        var ice: Set<Int> = []
        for r in 0..<rows { for c in 0..<cols where tile(c, r) == .water && frozenTimeLeft(c, r) >= CompanionTuning.frozenWaterMinSecondsLeft { ice.insert(key(c, r)) } }
        var solids: [CGRect] = []
        for g in gates where g.amount < 0.9 && near(g.rect) { solids.append(g.rect) }
        for e in elementGates where e.allows != hero && near(e.rect) { solids.append(e.rect) }
        for b in blocks where near(b.rect) { solids.append(b.rect) }
        for p in platforms where near(p.rect) { solids.append(p.rect) }
        var avoid: Set<Int> = []
        for l in levers where l.on { avoid.insert(key(col(l.rect.midX), row(l.rect.midY))) }
        let grid = (0..<rows).map { r in (0..<cols).map { c in tile(c, r) } }
        var sig = "\(ice.sorted())|\(gates.map { $0.amount < 0.9 })|\(melted.count)|\(avoid.sorted())|"
        // A moving lift is planned for once it stops (the buddy rides it meanwhile).
        sig += platforms.map { $0.delta != .zero ? "m" : "\(Int($0.origin.x / 2)),\(Int($0.origin.y / 2))" }.joined(separator: ";")
        sig += "|" + blocks.map { "\(Int($0.origin.x / 16)),\(Int($0.origin.y / 16))" }.joined(separator: ";")
        let fanRects = fans.filter(fanOn).map(\.rect)
        sig += "|" + fans.map { fanOn($0) ? "1" : "0" }.joined()
        if tall { sig += "|r\(base)" }
        var snap = NavSnapshot(hero: hero, cols: cols, rows: rows, ts: ts, tiles: grid, solidIce: ice, objectSolids: solids, avoid: avoid, signature: sig)
        snap.fans = fanRects
        snap.rowLo = lo; snap.rowHi = hi; snap.tall = tall
        return snap
    }

    /// The tile a hero stands in (x from the left, y from the top, as in the level files).
    func heroTile(_ hero: Hero) -> TilePoint? {
        guard let b = heroes[hero] else { return nil }
        return TilePoint(x: col(b.pos.x), y: row(b.pos.y + 1))
    }
}

// MARK: - Line book

final class LineBook {
    enum Kind { case job, reaction, hint, idle }
    private var lines: [String: [String]] = [:]
    private var lastAny = -Double.infinity
    private var lastReaction = -Double.infinity
    private var lastUse: [String: Double] = [:]
    var chatter = "normal"

    static let shared = LineBook()

    init(data: Data? = nil) {
        let d = data ?? Bundle.main.url(forResource: "companion-lines", withExtension: "json").flatMap { try? Data(contentsOf: $0) }
        guard let d, let root = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else { return }
        for hero in ["flare", "frost"] {
            for (moment, value) in root[hero] as? [String: Any] ?? [:] {
                if let list = value as? [String] { lines["\(hero).\(moment)"] = list }
            }
        }
    }

    func has(_ key: String) -> Bool { lines[key] != nil }

    /// A fresh session keeps the book but forgets cooldowns.
    func copy() -> LineBook { let b = LineBook(); b.lines = lines; b.chatter = chatter; return b }

    /// A line to show now, or nil when cooldowns or the chatter setting say no (spec §6.2).
    func pick(_ key: String, now: Double, kind: Kind) -> String? {
        guard let options = lines[key], !options.isEmpty else { return nil }
        if kind != .hint {
            if chatter == "quiet" { return nil }
            let gap = chatter == "lots" ? CompanionTuning.lineCooldown / 2 : CompanionTuning.lineCooldown
            if now - lastAny < gap { return nil }
            if kind == .reaction, now - lastReaction < (chatter == "lots" ? 10 : CompanionTuning.reactionCooldown) { return nil }
        }
        let fresh = options.filter { now - (lastUse[$0] ?? -.infinity) > CompanionTuning.sameLineCooldown }
        guard let line = (fresh.isEmpty ? options : fresh).randomElement() else { return nil }
        lastAny = now
        lastUse[line] = now
        if kind == .reaction { lastReaction = now }
        return line
    }

    static func duration(for line: String) -> Double { 2.2 + 0.05 * Double(line.count) }
}

// MARK: - Brain

/// Small seeded generator so a test can replay the same buddy run (SplitMix64).
struct CompanionRNG: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

final class CompanionBrain {
    enum Status: Equatable { case following, working, idea, atDoor }
    enum State: Equatable { case follow, job(String), hint(String), door }

    let buddy: Hero
    var player: Hero { buddy.other }
    private(set) var state: State = .follow
    private let jobs: [CompanionJob]
    private var done: Set<String> = []
    private var startedAt: [String: Double] = [:]
    private var lastPower: [String: Double] = [:]
    private var pendingJob: (id: String, at: Double)?
    private var events: [(name: String, time: Double)] = []
    private var lastProgress: Double = 0
    private var deaths: [(x: Int, time: Double)] = []
    private var nudges = 0
    private var hintSince: Double = 0
    private var noPathSince: Double?
    private var dirSince: (dir: Int, time: Double) = (0, 0)
    private var playerIdleSince: Double = 0
    private var lastPlayerTile = TilePoint(x: -1, y: -1)

    private var nav: CompanionNav?
    private var navSignature = ""
    /// The last few maps, newest first; a new one reuses what did not change.
    private var navPast: [CompanionNav] = []
    private var navBuilding = false
    var hasMap: Bool { nav != nil }
    private var lastNavCheck = -1.0
    /// Tests build the graph on the calling thread.
    var synchronousNav = false
    /// Reaction delays come from here; tests set a fixed seed.
    var rng = CompanionRNG(seed: UInt64.random(in: 1...UInt64.max))
    /// Jobs whose spot was reached once (pushing and pulling move the buddy off it).
    private var arrived: Set<String> = []
    /// The gem job whose hop is in the air (keep Jump held for full height).
    private var hopping: String?
    /// A jump or fall is in progress this frame (it is finished even if the job changes).
    private var flying = false
    /// When a lift last moved and when the map was last made (a lift that stopped since makes the map stale).
    private var lastLiftMove = -1.0
    private var navBuiltAt = 0.0
    /// What the movement code did last, and a short trail of it, for death notes.
    private var mode = "idle"
    private var trail: [String] = []
    var debugTrail: String { trail.joined(separator: " | ") }
    private var lastTrail = -1.0

    // Steering along the current path.
    private var move: (NavMove, start: Double)?
    /// The current air move has left the ground (a fall starts by walking to the edge).
    private var moveAirborne = false
    /// Air moves that killed the buddy this attempt.
    private var banned: Set<String> = []
    /// Jumps that missed their landing tile, and how often.
    private var failed: [String: Int] = [:]
    /// Tall levels: scripts in strict order; the buddy stays in its lane (no teleport past gates).
    private let strict: Bool
    /// The last solid ground the buddy stood on.
    private var lastSafe: TilePoint?
    /// What happened at each buddy death (tests print it).
    private(set) var deathNotes: [String] = []

    let lines: LineBook
    var onSay: ((String) -> Void)?
    var onTeleport: ((CGPoint, CGPoint) -> Void)?
    /// Job ids started, for the debug overlay and tests.
    private(set) var log: [String] = []

    init(buddy: Hero, script: CompanionScript?, lines: LineBook) {
        self.buddy = buddy
        let list = script?.jobs(for: buddy) ?? []
        self.jobs = list
        self.strict = list.contains { $0.strict == true }
        self.lines = lines
    }

    var status: Status {
        switch state {
        case .follow: return .following
        case .job: return .working
        case .hint: return .idea
        case .door: return .atDoor
        }
    }

    private func clearMove() { if !flying { move = nil } }

    var currentJobId: String? { if case .job(let id) = state { return id }; if case .hint(let id) = state { return id }; return nil }
    var hintTarget: TilePoint? {
        guard case .hint(let id) = state, let j = jobs.first(where: { $0.id == id }) else { return nil }
        return j.hintPoint ?? j.at
    }

    // MARK: Events from the session

    func note(_ e: GameEvent, time: Double) {
        switch e {
        case .power(.frost, hit: true): events.append((name: "waterFrozen", time: time)); progress(time)
        case .power(.flare, hit: true): events.append((name: "iceMelted", time: time)); progress(time)
        case .lever(_, true): events.append((name: "leverPulled", time: time)); progress(time)
        case .plate(_, true): events.append((name: "platePressed", time: time))
        case .gem: events.append((name: "gem", time: time)); progress(time)
        case .atDoor(_, true): progress(time)
        default: break
        }
    }

    /// After a restart the new brain remembers deaths and nudges (the stuck detector spans attempts).
    func carryOver(from old: CompanionBrain) {
        deaths = old.deaths.map { (x: $0.x, time: 0.0) }
        nudges = 0
        navPast = old.navPast   // the level is the same: most of the map can be reused
    }

    /// Jobs finished so far, saved with a checkpoint.
    var doneJobs: Set<String> { done }
    func resume(done jobs: Set<String>) { done = jobs }

    /// A jump that misses its landing tile three times is not used again (the plan and the real jump differ by a hair).
    private func noteLanding(_ me: HeroBody) {
        guard let m = move?.0, m.jump, let s = nav?.snap, s.key(s.col(me.pos.x), s.row(me.pos.y + 1)) != m.to else { return }
        failed[m.id, default: 0] += 1
        if failed[m.id, default: 0] >= 3 { banned.insert(m.id) }
    }

    func playerDied(x: Int, time: Double) {
        deaths = deaths.filter { abs($0.x - x) <= 6 } + [(x: x, time: time)]
    }

    func levelStarted(time: Double) {
        lastProgress = time
        playerIdleSince = time
        if let l = lines.pick("\(buddy.rawValue).start", now: time, kind: .reaction) { onSay?(l) }
    }

    private func progress(_ t: Double) { lastProgress = t; if case .hint = state { state = .follow } }

    // MARK: Tick (60 Hz)

    func tick(world w: GameWorld) -> HeroInput {
        let t = w.time
        guard let me = w.heroes[buddy], me.alive, let pTile = w.heroTile(player), let pb = w.heroes[player] else { return HeroInput() }
        if w.platforms.contains(where: { $0.delta != .zero }) { lastLiftMove = t }
        if strict, me.onGround, let m = w.heroTile(buddy), w.tile(m.x, m.y + 1) == .stone, w.tile(m.x, m.y) == .empty { lastSafe = m }
        refreshNav(w, t)
        // No map yet (the first moment of a level): stand still, and do not give up jobs for want of a path.
        guard hasMap else { return HeroInput() }
        trackPlayer(pb, tile: pTile, t)
        flying = false
        if let current = move, current.0.kind == .air {
            if !me.onGround { moveAirborne = true }
            let landed = me.onGround && moveAirborne && t - current.start > 0.1
            if !landed && t - current.start < 3.4 { flying = true } else { noteLanding(me); move = nil }
        }
        markDone(w, pTile, t)
        if flying, let current = move {
            chooseJob(w, pTile, t)
            return drive(current.0, current.start, me, t)
        }
        // Pick the next job before the catch-up check, so finishing a job far from the player is not a 'far' teleport.
        chooseJob(w, pTile, t)
        if let input = catchUpIfNeeded(w, me: me, pTile: pTile, t) { return input }
        if t - lastTrail >= 0.25 {
            lastTrail = t
            trail.append(String(format: "%.2f (%.0f,%.0f) ", t, me.pos.x, me.pos.y) + mode)
            if trail.count > 10 { trail.removeFirst() }
        }
        if let input = escapeThinIce(w, me, t) { return input }
        chooseJob(w, pTile, t)
        checkStuck(t)
        // Between jobs (the short reaction pause): stand still rather than wander off following.
        if state == .follow && pendingJob != nil { noPathSince = nil; return HeroInput() }

        switch state {
        case .job(let id):
            if let job = jobs.first(where: { $0.id == id }) { return perform(job, w, me, t) }
            state = .follow
        case .hint(let id):
            if let job = jobs.first(where: { $0.id == id }) {
                let spot = job.hintAt ?? job.at ?? pTile
                // Hint level 1: go there; then do the job if the buddy can (spec §5).
                if let input = go(to: spot, w, me, t, face: job.face) { return input }
                return perform(job, w, me, t)
            }
            state = .follow
        case .door:
            if let d = w.level.door(for: buddy) { return go(to: TilePoint(x: d.x, y: d.y + 1), w, me, t, face: nil) ?? HeroInput() }
        case .follow:
            break
        }
        return follow(w, me, pTile, pb, t)
    }

    // MARK: Navigation upkeep

    private func refreshNav(_ w: GameWorld, _ t: Double) {
        guard t - lastNavCheck >= CompanionTuning.replanInterval || nav == nil else { return }
        lastNavCheck = t
        guard !navBuilding else { return }
        let snap = w.navSnapshot(for: buddy)
        guard snap.signature != navSignature else { return }
        navSignature = snap.signature
        // The first map too is made off the game's thread: on a tall level it takes long enough to freeze the picture.
        if synchronousNav {
            keep(CompanionNav(snapshot: snap, previous: navPast), builtAt: t)
            return
        }
        navBuilding = true
        let past = navPast
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let n = CompanionNav(snapshot: snap, previous: past)
            DispatchQueue.main.async { self?.keep(n, builtAt: t); self?.navBuilding = false }
        }
    }

    private func keep(_ n: CompanionNav, builtAt t: Double) {
        nav = n
        navBuiltAt = t
        navPast = Array(([n] + navPast).prefix(CompanionNav.history))
    }

    private func trackPlayer(_ pb: HeroBody, tile: TilePoint, _ t: Double) {
        let dir = pb.vel.dx > 20 ? 1 : (pb.vel.dx < -20 ? -1 : 0)
        if dir != dirSince.dir { dirSince = (dir: dir, time: t) }
        if tile != lastPlayerTile { lastPlayerTile = tile; playerIdleSince = t }
    }

    // MARK: Jobs

    private func markDone(_ w: GameWorld, _ p: TilePoint, _ t: Double) {
        for job in jobs where !done.contains(job.id) {
            let started = startedAt[job.id]
            // Event conditions and the door only count once the job has started.
            if (job.until.event != nil || job.do == .goToDoor || job.strict == true) && started == nil { continue }
            if job.strict == true && job.do == .waitAt && !arrived.contains(job.id) { continue }   // it has to get there first
            if evaluate(job.until, w, p, since: started ?? 0, t) {
                done.insert(job.id)
                progress(t)
                if currentJobId == job.id { state = .follow; clearMove() }
            }
        }
        // Once the buddy has reached its door it stays there (and waves) until the level ends.
        if state != .door, jobs.contains(where: { $0.do == .goToDoor && done.contains($0.id) }) {
            state = .door
            clearMove()
        }
    }

    private func chooseJob(_ w: GameWorld, _ p: TilePoint, _ t: Double) {
        if case .hint = state { return }
        if state == .door { return }
        guard let job = jobs.first(where: { j in
            !done.contains(j.id) && (j.when?.after ?? []).allSatisfy(done.contains) && evaluate(j.when, w, p, since: 0, t)
        }) else { pendingJob = nil; return }
        if currentJobId == job.id { return }
        if pendingJob?.id != job.id { pendingJob = (id: job.id, at: t + Double.random(in: CompanionTuning.reactionDelay, using: &rng)) }
        guard let pj = pendingJob, t >= pj.at else { return }
        pendingJob = nil
        // collectGem only if the detour is short and safe; otherwise skip it.
        if job.do == .collectGem {
            let spot = gemSpot(job, w)
            let n = spot.flatMap { pathLength(from: w.heroTile(buddy), to: $0) }
            // Tall levels: no path yet may only mean that the gate is still sliding open.
            if spot == nil || (n == nil && !strict) || (n ?? 0) > CompanionTuning.maxGemDetour {
                done.insert(job.id)
                return
            }
        }
        startedAt[job.id] = t
        state = .job(job.id)
        clearMove()
        log.append(job.id)
        if let key = job.say, let l = lines.pick(key, now: t, kind: .job) { onSay?(l) }
    }

    private func perform(_ job: CompanionJob, _ w: GameWorld, _ me: HeroBody, _ t: Double) -> HeroInput {
        // Optional jobs (gems) never hold the buddy up for long.
        if job.optional == true, t - (startedAt[job.id] ?? t) > 6 {
            done.insert(job.id); state = .follow; clearMove()
            return HeroInput()
        }
        var spot = job.at
        if job.do == .collectGem { spot = gemSpot(job, w) }
        if job.do == .goToDoor, let d = w.level.door(for: buddy) { spot = TilePoint(x: d.x, y: d.y + 1) }
        if job.do == .holdPlate, spot == nil, let o = w.level.objects.first(where: { $0.id == job.target }), let x = o.x, let y = o.y {
            spot = TilePoint(x: x, y: y)
        }
        if job.do == .collectGem && !me.onGround && hopping == job.id { var hold = HeroInput(); hold.jumpHeld = true; return hold }
        // Pushing and pulling move the buddy off its spot: once there, keep leaning in.
        let leaning = (job.do == .pushBlock || job.do == .pullLever) && arrived.contains(job.id)
        if let spot, !leaning {
            if let input = go(to: spot, w, me, t, face: job.face) { return input }
            arrived.insert(job.id)
        }
        var input = HeroInput()
        switch job.do {
        case .usePower:
            input.moveX = job.face == .left ? -0.05 : (job.face == .right ? 0.05 : 0)
            if t - (lastPower[job.id] ?? -.infinity) >= CompanionTuning.usePowerRetry && me.cooldown <= 0 {
                input.powerPressed = true
                lastPower[job.id] = t
            }
        case .pullLever:
            // Lean into the lever only until it is on (never toggle it back).
            if let id = job.target, w.isActive(id) { break }
            input.moveX = job.face == .left ? -1 : 1
        case .pushBlock:
            input.moveX = job.face == .left ? -1 : 1
        case .collectGem:
            // The gem floats above the spot: hop for it.
            if me.onGround, let g = job.gem, g < w.gems.count, !w.gems[g].collected {
                hopping = job.id
                input.jumpPressed = true
                input.jumpHeld = true
            }
        case .waitAt, .goTo, .holdPlate, .goToDoor:
            input.moveX = job.face == .left ? -0.05 : (job.face == .right ? 0.05 : 0)
        }
        return input
    }

    // MARK: Following and moving

    /// Standing on ice that will melt soon: run to the nearest safe ground before anything else.
    private func escapeThinIce(_ w: GameWorld, _ me: HeroBody, _ t: Double) -> HeroInput? {
        guard me.onGround, let nav else { return nil }
        if let m = move, m.0.kind == .air { return nil }
        let feetRow = w.row(me.pos.y - 1)
        let c0 = w.col(me.pos.x - HeroBody.width / 2 + 1), c1 = w.col(me.pos.x + HeroBody.width / 2 - 1)
        let thin = (c0...c1).contains { c in
            w.tile(c, feetRow) == .water && w.frozenTimeLeft(c, feetRow) > 0
                && w.frozenTimeLeft(c, feetRow) < CompanionTuning.frozenWaterMinSecondsLeft && w.tile(c, feetRow).kills(buddy)
        }
        guard thin else { return nil }
        let s = nav.snap
        let r = feetRow - 1
        let here = w.col(me.pos.x)
        // Nearest node on this row; ties go toward the player.
        let toward = (w.heroes[player]?.pos.x ?? me.pos.x) >= me.pos.x ? 1 : -1
        var best: (c: Int, d: Int)?
        for dc in 1...10 {
            for c in [here + dc * toward, here - dc * toward] where nav.nodes.contains(s.key(c, r)) && s.tile(c, r + 1) != .water {
                if best == nil { best = (c, dc) }
            }
            if best != nil { break }
        }
        guard let target = best else { return nil }
        mode = "escape-ice ->\(target.c)"
        move = nil
        var i = HeroInput()
        i.moveX = s.standPoint(target.c, r).x > me.pos.x ? 1 : -1
        return i
    }

    /// Input toward a tile, or nil once the buddy stands on it (centred). Records "no path" time.
    private func go(to tile: TilePoint, _ w: GameWorld, _ me: HeroBody, _ t: Double, face: CompanionJob.Facing?) -> HeroInput? {
        guard let nav else { return HeroInput() }
        let s = nav.snap
        let goal = nav.nodes.contains(s.key(tile.x, tile.y)) ? s.key(tile.x, tile.y) : nav.nearestNode(to: tile.x, tile.y)
        // In the middle of a jump or fall: finish it first.
        if let current = move, current.0.kind == .air {
            if !me.onGround { moveAirborne = true }
            let landed = me.onGround && moveAirborne && t - current.start > 0.1
            if !landed && t - current.start < 3.4 { return drive(current.0, current.start, me, t) }
            move = nil
        }
        guard me.onGround else { return HeroInput() }
        // On a lift that is moving: ride it; the map is rebuilt when it stops.
        if onMovingLift(w, me) { mode = "riding"; noPathSince = nil; return HeroInput() }
        let here = s.key(s.col(me.pos.x), s.row(me.pos.y + 1))
        guard let goal else { noPath(t); return HeroInput() }
        if here == goal {
            noPathSince = nil
            let cx = s.standPoint(goal % s.cols, goal / s.cols).x
            if abs(cx - me.pos.x) > 4 { var i = HeroInput(); i.moveX = max(-1, min(1, (cx - me.pos.x) / 20)); return i }
            return nil
        }
        guard let path = nav.path(from: here, to: goal, banned: banned), let first = path.first else {
            noPath(t)
            // On the graph but the goal is cut off (the ice melted): wait where it is safe.
            if nav.nodes.contains(here) { mode = "nopath-wait"; return HeroInput() }
            // Off the graph (mid-slope, edge of a ledge): edge toward the goal, never into a liquid.
            // On a lift that stopped after the map was made: it is rebuilt within a moment, so wait rather than walk off.
            if lastLiftMove >= navBuiltAt && onLift(w, me, moving: false) { mode = "lift-wait"; return HeroInput() }
            mode = "offgraph"
            var i = HeroInput()
            let gx = s.standPoint(goal % s.cols, goal / s.cols).x
            let dir: CGFloat = gx > me.pos.x ? 1 : -1
            let ahead = w.col(me.pos.x + dir * (HeroBody.width / 2 + 6))
            let feetRow = w.row(me.pos.y - 1)
            if w.tile(ahead, feetRow).kills(buddy) && w.frozenTimeLeft(ahead, feetRow) < 1 { return HeroInput() }
            i.moveX = max(-1, min(1, (gx - me.pos.x) / 20)) * 0.6
            return i
        }
        noPathSince = nil
        mode = "path \(first.kind) ->(\(goal % s.cols),\(goal / s.cols))"
        if first.kind == .walk {
            // Run through consecutive walk moves; stop at the start of an air move.
            var last = first.to
            for m in path.dropFirst() { if m.kind == .walk { last = m.to } else { break } }
            let tx = s.standPoint(last % s.cols, last / s.cols).x
            var i = HeroInput()
            i.moveX = max(-1, min(1, (tx - me.pos.x) / 20))
            if abs(tx - me.pos.x) < 3 { i.moveX = 0 }
            return i
        }
        // Air move: start from rest at the centre of the start tile, as the simulation did.
        let cx = s.standPoint(here % s.cols, here / s.cols).x
        // Line up on the tile before a jump, unless already airborne (e.g. held up by an updraft under a ceiling).
        if me.onGround && (abs(cx - me.pos.x) > 3 || abs(me.vel.dx) > 25) {
            var i = HeroInput()
            i.moveX = abs(cx - me.pos.x) > 3 ? max(-1, min(1, (cx - me.pos.x) / 20)) : 0
            return i
        }
        move = (first, start: t)
        moveAirborne = false
        return drive(first, t, me, t)
    }

    private func onMovingLift(_ w: GameWorld, _ me: HeroBody) -> Bool { onLift(w, me, moving: true) }

    private func onLift(_ w: GameWorld, _ me: HeroBody, moving: Bool) -> Bool {
        let r = me.rect
        return w.platforms.contains { p in
            (!moving || p.delta != .zero) && abs(r.minY - p.rect.maxY) < 2 && r.maxX > p.rect.minX + 1 && r.minX < p.rect.maxX - 1
        }
    }

    private func drive(_ m: NavMove, _ start: Double, _ me: HeroBody, _ t: Double) -> HeroInput {
        guard let nav else { return HeroInput() }
        let s = nav.snap
        let tx = s.standPoint(m.to % s.cols, m.to / s.cols).x
        let e = t - start
        var i = HeroInput()
        i.moveX = CompanionNav.steer(x: me.pos.x, targetX: tx, t: e, delay: m.moveDelay)
        if m.jump {
            i.jumpPressed = e < Physics.fixedStep * 0.5
            i.jumpHeld = e < m.hold
        }
        if e > 3.4 { move = nil }
        return i
    }

    /// Where to stand for a gem: its own tile if standable, else up to 2 tiles below it.
    private func gemSpot(_ job: CompanionJob, _ w: GameWorld) -> TilePoint? {
        guard let g = job.gem, g < w.level.gems.count, let nav else { return nil }
        let gem = w.level.gems[g]
        for dy in 0...2 where nav.nodes.contains(nav.snap.key(gem.x, gem.y + dy)) {
            // Not on ice: the buddy would hop there while it melts.
            if nav.snap.tile(gem.x, gem.y + dy + 1) == .water { return nil }
            return TilePoint(x: gem.x, y: gem.y + dy)
        }
        return nil
    }

    private func noPath(_ t: Double) { if noPathSince == nil { noPathSince = t } }

    private func pathLength(from a: TilePoint?, to b: TilePoint) -> Int? {
        guard let nav, let a else { return nil }
        let s = nav.snap
        guard let goal = nav.nodes.contains(s.key(b.x, b.y)) ? s.key(b.x, b.y) : nav.nearestNode(to: b.x, b.y, within: 1) else { return nil }
        return nav.path(from: s.key(a.x, a.y), to: goal, banned: banned)?.count
    }

    private func follow(_ w: GameWorld, _ me: HeroBody, _ p: TilePoint, _ pb: HeroBody, _ t: Double) -> HeroInput {
        guard let myTile = w.heroTile(buddy) else { return HeroInput() }
        let dx = p.x - myTile.x
        let sameLevel = abs(p.y - myTile.y) <= 1
        if sameLevel && abs(dx) >= CompanionTuning.followMinTiles && abs(dx) <= CompanionTuning.followMaxTiles && move == nil {
            noPathSince = nil
            var i = HeroInput()
            i.moveX = dx > 0 ? 0.05 : -0.05   // face the player
            return i
        }
        if sameLevel && abs(dx) < CompanionTuning.followMinTiles && move == nil { noPathSince = nil; return HeroInput() }
        let behind = pb.facingRight ? -CompanionTuning.followMinTiles : CompanionTuning.followMinTiles
        let goal = TilePoint(x: max(0, min(w.cols - 1, p.x + behind)), y: p.y)
        return go(to: goal, w, me, t, face: nil) ?? HeroInput()
    }

    // MARK: Catch-up teleport (spec §4.4)

    private func catchUpIfNeeded(_ w: GameWorld, me: HeroBody, pTile: TilePoint, _ t: Double) -> HeroInput? {
        guard let myTile = w.heroTile(buddy) else { return nil }
        // Only when following: a buddy at a job spot may be far away on purpose.
        let following = state == .follow
        let far = following && pendingJob == nil && abs(pTile.x - myTile.x) + abs(pTile.y - myTile.y) > CompanionTuning.catchUpDistanceTiles
        let stuck = noPathSince.map { t - $0 > CompanionTuning.noPathSeconds } ?? false
        guard far || stuck, !strict, let target = teleportTile(w, near: pTile) else { return nil }
        teleport(w, me: me, to: target, t)
        if let l = lines.pick("\(buddy.rawValue).teleport", now: t, kind: .reaction) { onSay?(l) }
        return HeroInput()
    }

    /// A standable tile about 2 behind the player, never the player's own tile.
    func teleportTile(_ w: GameWorld, near p: TilePoint) -> TilePoint? {
        guard let nav else { return nil }
        let s = nav.snap
        let facingRight = w.heroes[player]?.facingRight ?? true
        let prefer = TilePoint(x: p.x + (facingRight ? -2 : 2), y: p.y)
        let candidates = nav.nodes.filter { $0 != s.key(p.x, p.y) && abs($0 / s.cols - p.y) <= 2 && abs($0 % s.cols - p.x) <= 4 && !s.solidIce.contains($0 + s.cols) }
        let best = candidates.min { a, b in
            let da = abs(a % s.cols - prefer.x) * 2 + abs(a / s.cols - prefer.y)
            let db = abs(b % s.cols - prefer.x) * 2 + abs(b / s.cols - prefer.y)
            return (da, a) < (db, b)
        }
        return best.map { TilePoint(x: $0 % s.cols, y: $0 / s.cols) }
    }

    func teleport(_ w: GameWorld, me: HeroBody, to tile: TilePoint, _ t: Double) {
        let from = me.pos
        me.pos = CGPoint(x: (CGFloat(tile.x) + 0.5) * w.ts, y: CGFloat(w.rows - 1 - tile.y) * w.ts)
        me.vel = .zero
        me.alive = true
        me.onGround = true
        move = nil
        noPathSince = nil
        onTeleport?(from, me.pos)
    }

    /// The buddy died (a level bug): back next to the player, no restart (spec §4.5).
    func revive(_ w: GameWorld, _ t: Double) {
        guard let me = w.heroes[buddy], let p = w.heroTile(player) else { return }
        let c = w.col(me.pos.x), r = w.row(me.pos.y + 1)
        var note = String(format: "t=%.2f pos=(%.0f,%.0f) tile=(%ld,%ld) ice=%.2f/%.2f state=\(state) mode=\(mode) nodes=\(nav?.nodes.count ?? -1)",
                          t, me.pos.x, me.pos.y, c, r, w.frozenTimeLeft(c, r), w.frozenTimeLeft(c, r + 1))
        note += " trail=[" + trail.joined(separator: " | ") + "]"
        if let m = move?.0, let s = nav?.snap {
            note += " move=\(m.kind) (\(m.from % s.cols),\(m.from / s.cols))->(\(m.to % s.cols),\(m.to / s.cols)) hold=\(m.hold) delay=\(m.moveDelay)"
            if m.kind == .air { banned.insert(m.id) }
        }
        deathNotes.append(note)
        guard let tile = (strict ? lastSafe : nil) ?? teleportTile(w, near: p) else { return }
        teleport(w, me: me, to: tile, t)
        if let l = lines.pick("\(buddy.rawValue).oops", now: t, kind: .hint) { onSay?(l) }
    }

    // MARK: Stuck nudge (spec §5)

    private func checkStuck(_ t: Double) {
        if case .hint = state {
            if t - hintSince > 5 + CompanionTuning.hintLevel2Delay { state = .follow }
            return
        }
        guard nudges < CompanionTuning.maxNudgesPerAttempt, state != .door else { return }
        let idle = t - lastProgress > (nudges == 0 ? CompanionTuning.stuckSeconds : CompanionTuning.hintLevel2Delay)
        let died = deaths.count >= CompanionTuning.stuckDeaths
        // The job it is on, else one whose turn it is, else any that is left.
        let open = jobs.filter { !done.contains($0.id) && $0.optional != true && $0.do != .goToDoor }
        guard idle || died, let job = open.first(where: { $0.id == currentJobId })
            ?? open.first(where: { ($0.when?.after ?? []).allSatisfy(done.contains) }) ?? open.first else { return }
        nudges += 1
        hintSince = t
        lastProgress = t
        deaths.removeAll()
        state = .hint(job.id)
        startedAt[job.id] = startedAt[job.id] ?? t
        clearMove()
        let key = job.hint ?? "\(buddy.rawValue).hint.generic"
        if let l = lines.pick(lines.has(key) ? key : "\(buddy.rawValue).hint.generic", now: t, kind: .hint) { onSay?(l) }
    }

    // MARK: Conditions

    private func evaluate(_ c: CompanionCondition?, _ w: GameWorld, _ p: TilePoint, since: Double, _ t: Double) -> Bool {
        guard let c else { return true }
        if let n = c.playerNear, abs(p.x - n.x) > n.r || abs(p.y - n.y) > n.r { return false }
        if let r = c.playerIn, p.x < r.x0 || p.x > r.x1 || p.y < r.y0 || p.y > r.y1 { return false }
        if let past = c.playerPast { if past.dir == .left ? p.x > past.x : p.x < past.x { return false } }
        if let d = c.playerDirection {
            let want = d == .left ? -1 : 1
            if dirSince.dir != want || t - dirSince.time < 0.5 { return false }
        }
        if let e = c.event, !events.contains(where: { $0.name == e && $0.time >= since }) { return false }
        if let id = c.objectOn {
            let on = w.isActive(id) || w.gates.contains { $0.id == id && $0.open }
            if !on { return false }
        }
        if let oa = c.objectAt {
            guard let pl = w.platforms.first(where: { $0.id == oa.id }) else { return false }
            let end = oa.end == "from" ? pl.from : pl.to
            let target = CGPoint(x: end.x, y: end.y + w.ts - pl.size.height)
            if hypot(pl.origin.x - target.x, pl.origin.y - target.y) > 2 { return false }
        }
        if let g = c.gemCollected, g >= w.gems.count || !w.gems[g].collected { return false }
        if c.atDoor == true, !(w.heroes[buddy]?.atDoor ?? false) { return false }
        if let s = c.seconds, t - since < s { return false }
        return true
    }

    // MARK: Reactions (spec §6.3)

    func playerIdle(_ t: Double) -> Bool { t - playerIdleSince > CompanionTuning.idleFunAfter }
}
