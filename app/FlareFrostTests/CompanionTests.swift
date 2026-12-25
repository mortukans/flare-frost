import XCTest
@testable import FlareFrost

/// Solo companion (COMPANION-SPEC §10, phase 1): the buddy runs in the real simulation with the same
/// physics as the player. These tests drive it with the player standing still or teleported.
final class CompanionTests: XCTestCase {

    private func level(_ id: String) throws -> Level {
        let url = try XCTUnwrap(Bundle(for: AppModel.self).url(forResource: id, withExtension: "json"), "missing \(id).json")
        return try LevelLoader.decode(Data(contentsOf: url))
    }

    private var allLevelIds: [String] {
        let urls = Bundle(for: AppModel.self).urls(forResourcesWithExtension: "json", subdirectory: nil) ?? []
        return urls.compactMap { try? LevelLoader.decode(Data(contentsOf: $0)) }.map(\.id).sorted { Catalog.order($0) < Catalog.order($1) }
    }

    private func brain(_ w: GameWorld, buddy: Hero, seed: UInt64 = 1) -> CompanionBrain {
        let b = CompanionBrain(buddy: buddy, script: w.level.companion, lines: LineBook())
        b.synchronousNav = true
        b.rng = CompanionRNG(seed: seed)
        b.levelStarted(time: 0)
        return b
    }

    /// Steps the world with the buddy live and the player given `player` input. Returns the job ids started.
    @discardableResult
    private func play(_ w: GameWorld, _ b: CompanionBrain, seconds: Double, player: HeroInput = HeroInput(),
                      label: String = "", stop: (() -> Bool)? = nil) -> [String] {
        var t = 0.0
        var buddyDeaths = 0
        while t < seconds {
            let input = b.tick(world: w)
            w.step(Physics.fixedStep, inputs: [b.buddy: input, b.player: player])
            for e in w.events {
                b.note(e, time: w.time)
                if case .died(let h) = e, h == b.buddy { buddyDeaths += 1; b.revive(w, w.time) }
            }
            t += Physics.fixedStep
            if stop?() == true { break }
        }
        XCTAssertEqual(buddyDeaths, 0, "\(w.level.id) \(label): the buddy (\(b.buddy)) died: \(b.deathNotes)")
        return b.log
    }

    private func place(_ w: GameWorld, _ hero: Hero, _ x: Int, _ y: Int) {
        let b = w.heroes[hero]!
        b.pos = CGPoint(x: (CGFloat(x) + 0.5) * w.ts, y: CGFloat(w.rows - 1 - y) * w.ts)
        b.vel = .zero
    }

    func testCompanionScriptsParseAndReferToRealObjects() throws {
        for id in allLevelIds {
            let l = try level(id)
            let script = try XCTUnwrap(l.companion, "\(id): no companion block")
            let w = GameWorld(level: l)
            let objects = Set(l.objects.map(\.id))
            for hero in Hero.allCases {
                let jobs = script.jobs(for: hero)
                XCTAssertFalse(jobs.isEmpty, "\(id): no script for \(hero)")
                XCTAssertTrue(jobs.contains { $0.do == .goToDoor }, "\(id) \(hero): no goToDoor")
                for j in jobs {
                    if let t = j.target { XCTAssertTrue(objects.contains(t), "\(id) \(j.id): unknown target \(t)") }
                    if let g = j.gem { XCTAssertLessThan(g, l.gems.count, "\(id) \(j.id)") }
                    // A spot may only become standable later (a lift, ice), so only rule out solid stone.
                    if let at = j.at { XCTAssertNotEqual(w.tile(at.x, at.y), .stone, "\(id) \(hero) \(j.id): at \(at.x),\(at.y) is inside stone") }
                }
            }
        }
    }

    func testNavGraphHasNoLethalNodesAndFindsKeyPaths() throws {
        for id in allLevelIds {
            let w = GameWorld(level: try level(id))
            for hero in Hero.allCases {
                let nav = CompanionNav(snapshot: w.navSnapshot(for: hero))
                for k in nav.nodes {
                    let c = k % w.cols, r = k / w.cols
                    XCTAssertFalse(w.tile(c, r).kills(hero), "\(id) \(hero): node \(c),\(r) is lethal")
                }
                print("Companion nav \(id) \(hero): \(nav.nodes.count) nodes, \(nav.edges.values.reduce(0) { $0 + $1.count }) moves")
            }
        }
        // Flare wades through the lava of 1-3 to the lever; Frost climbs onto the wall in 2-4.
        let w13 = GameWorld(level: try level("1-3"))
        let flare = CompanionNav(snapshot: w13.navSnapshot(for: .flare))
        XCTAssertNotNil(flare.path(from: w13.navSnapshot(for: .flare).key(11, 9), to: w13.navSnapshot(for: .flare).key(5, 9)), "1-3: Flare finds the lever")
        let frost = CompanionNav(snapshot: w13.navSnapshot(for: .frost))
        XCTAssertNil(frost.path(from: frost.snap.key(13, 9), to: frost.snap.key(5, 9)), "1-3: Frost must not path through lava")
        let w24 = GameWorld(level: try level("2-4"))
        let f24 = CompanionNav(snapshot: w24.navSnapshot(for: .frost))
        XCTAssertNotNil(f24.path(from: f24.snap.key(7, 9), to: f24.snap.key(8, 7)), "2-4: Frost jumps onto the wall")
    }

    func testFrostBuddyFreezesTheLakeIn1_1() throws {
        let w = GameWorld(level: try level("1-1"))
        let b = brain(w, buddy: .frost)
        let log = play(w, b, seconds: 8) { w.isFrozen(10, 10) }
        XCTAssertTrue(w.isFrozen(10, 10), "1-1: Frost did not freeze the lake (jobs: \(log))")
        XCTAssertEqual(log.first, "fr1")
    }

    func testFlareBuddyPullsTheLeverIn1_3() throws {
        let w = GameWorld(level: try level("1-3"))
        let b = brain(w, buddy: .flare)
        let log = play(w, b, seconds: 15) { w.isActive("lever1") }
        XCTAssertTrue(w.isActive("lever1"), "1-3: Flare did not pull the lever (jobs: \(log))")
    }

    /// Golden runs (companion phase 4): every level, both heroes run by their own buddy scripts at once, must finish
    /// with no death and no teleport. tools/sim/run.mjs does the same on a PC (same seeds).
    func testEveryLevelSolvesWithBothHeroesOnScripts() throws {
        let urls = Bundle(for: AppModel.self).urls(forResourcesWithExtension: "json", subdirectory: nil) ?? []
        let levels = urls.compactMap { try? LevelLoader.decode(Data(contentsOf: $0)) }.sorted { Catalog.order($0.id) < Catalog.order($1.id) }
        XCTAssertGreaterThanOrEqual(levels.count, 50, "levels bundled: \(levels.map(\.id))")
        var failures: [String] = []
        var times: [String] = []
        for l in levels {
            guard l.companion != nil else { failures.append("\(l.id): no companion scripts"); continue }
            // One seed here (Debug builds are slow); tools/sim/run.mjs checks several on a PC and in CI.
            for seed in UInt64(1)...1 {
                let started = Date()
                let r = duoRun(l, seed: seed)
                // Real time per level: the buddy must stay far faster than the game itself.
                let took = Date().timeIntervalSince(started)
                print(String(format: "Golden %@: %.1f s of play took %.1f s", l.id, r.time, took))
                if l.isTall && took > r.time { failures.append(String(format: "%@: the buddy is slower than the game (%.0f s for %.0f s of play)", l.id, took, r.time)) }
                if let problem = r.problem { failures.append("\(l.id) seed \(seed): \(problem)") }
                if seed == 1 { times.append(String(format: "%@ %.1fs", l.id, r.time)) }
            }
        }
        print("Golden runs: " + times.joined(separator: ", "))
        XCTAssertTrue(failures.isEmpty, failures.joined(separator: "\n"))
    }

    /// The buddy's map reuses tiles whose surroundings did not change: it must equal a map made from scratch.
    func testReusedNavEqualsFullBuild() throws {
        for (id, seconds) in [("2-12", 15.0), ("4-12", 16.0), ("5-1", 40.0)] {
            let l = try level(id)
            let w = GameWorld(level: l)
            let brains: [CompanionBrain] = Hero.allCases.map { hero in
                let b = CompanionBrain(buddy: hero, script: l.companion, lines: LineBook())
                b.synchronousNav = true
                b.rng = CompanionRNG(seed: 7)
                b.levelStarted(time: 0)
                return b
            }
            var past: [Hero: [CompanionNav]] = [:]
            var frame = 0, tiles = 0, rebuilt = 0
            while w.time < seconds && !w.completed {
                if frame % 15 == 0 {
                    for hero in Hero.allCases {
                        let snap = w.navSnapshot(for: hero)
                        let old = past[hero] ?? []
                        if old.first?.snap.signature == snap.signature { continue }
                        let reused = CompanionNav(snapshot: snap, previous: old), full = CompanionNav(snapshot: snap)
                        XCTAssertEqual(reused.nodes, full.nodes, "\(id) \(hero) at \(w.time)")
                        XCTAssertTrue(reused.edges == full.edges, "\(id) \(hero) at \(w.time): the reused map differs from a full build")
                        tiles += full.nodes.count; rebuilt += reused.rebuilt
                        past[hero] = Array(([reused] + old).prefix(CompanionNav.history))
                    }
                }
                frame += 1
                var inputs: [Hero: HeroInput] = [:]
                for b in brains { inputs[b.buddy] = b.tick(world: w) }
                w.step(Physics.fixedStep, inputs: inputs)
                for e in w.events { for b in brains { b.note(e, time: w.time) } }
            }
            print("Golden nav reuse \(id): \(rebuilt) of \(tiles) tiles simulated")
            XCTAssertLessThan(rebuilt, tiles * 3 / 4, "\(id): hardly anything is reused")
        }
    }

    private func duoRun(_ level: Level, seed: UInt64) -> (problem: String?, time: Double) {
        let w = GameWorld(level: level)
        var teleports: [String] = []
        let brains: [CompanionBrain] = Hero.allCases.enumerated().map { i, hero in
            let b = CompanionBrain(buddy: hero, script: level.companion, lines: LineBook())
            b.synchronousNav = true
            b.rng = CompanionRNG(seed: seed &* 7 &+ UInt64(i))
            b.levelStarted(time: 0)
            b.onTeleport = { from, to in teleports.append("\(hero) teleported at t=\(String(format: "%.2f", w.time)) (\(Int(from.x)),\(Int(from.y)))->(\(Int(to.x)),\(Int(to.y)))") }
            return b
        }
        let limit = max(90, Double(level.parSeconds) * 3)
        while w.time < limit && !w.completed {
            var inputs: [Hero: HeroInput] = [:]
            for b in brains { inputs[b.buddy] = b.tick(world: w) }
            w.step(Physics.fixedStep, inputs: inputs)
            for e in w.events {
                for b in brains { b.note(e, time: w.time) }
                if case .died(let h) = e, let b = brains.first(where: { $0.buddy == h }) { b.revive(w, w.time) }
            }
        }
        let deaths = brains.flatMap { b in b.deathNotes.map { note in "\(b.buddy) died: \(note.prefix(400))" } }
        var problems = deaths + teleports.filter { !$0.isEmpty }
        if !w.completed {
            let jobs = brains.map { b in "\(b.buddy): \(b.log)" }
            let states = brains.map { b -> String in
                let tile = w.heroTile(b.buddy).map { p in "\(p.x),\(p.y)" } ?? "?"
                return "\(b.buddy) \(b.state) at \(tile)"
            }
            problems.append("not finished after \(Int(limit)) s; jobs \(jobs), states \(states)")
        }
        return (problems.isEmpty ? nil : problems.prefix(4).joined(separator: " | "), w.time)
    }

    func testFlareBuddyCrossesIceAndMeltsTheWallIn1_1() throws {
        // Several seeds: the reaction delay is random in the app, and one lucky run proves little.
        for seed in UInt64(1)...6 {
            let w = GameWorld(level: try level("1-1"))
            let b = brain(w, buddy: .flare, seed: seed)
            // The player (Frost) freezes the lake from the shore.
            place(w, .frost, 7, 9)
            play(w, b, seconds: 1, label: "seed \(seed)")
            _ = w.usePower(.frost)
            b.note(.power(.frost, hit: true), time: w.time)
            let log = play(w, b, seconds: 14, label: "seed \(seed)") { w.tile(15, 8) == .empty }
            XCTAssertEqual(w.tile(15, 8), .empty, "1-1 seed \(seed): Flare did not melt the ice wall (jobs: \(log)) trail: \(b.debugTrail)")
        }
    }

    func testBuddyTeleportsBackWhenLeftFarBehind() throws {
        let w = GameWorld(level: try level("2-4"))
        // No script: the buddy only follows, so this does not depend on the level's jobs.
        let b = CompanionBrain(buddy: .frost, script: nil, lines: LineBook())
        b.synchronousNav = true
        b.levelStarted(time: 0)
        // The player runs far ahead onto the right side.
        place(w, .flare, 22, 9)
        play(w, b, seconds: 6)
        let p = w.heroTile(.flare)!, me = w.heroTile(.frost)!
        XCTAssertLessThanOrEqual(abs(p.x - me.x) + abs(p.y - me.y), CompanionTuning.catchUpDistanceTiles + 1, "the buddy did not catch up")
    }

    /// The first map used to be made inside the first frame: the picture froze at the start and after every death.
    func testFirstMapIsNotMadeInsideTheFrame() throws {
        for id in ["1-2", "4-12", allLevelIds.last!] {
            let w = GameWorld(level: try level(id))
            let b = CompanionBrain(buddy: .frost, script: w.level.companion, lines: LineBook())
            b.levelStarted(time: 0)
            let spot = w.heroes[.frost]!.pos
            XCTAssertEqual(b.tick(world: w), HeroInput(), "\(id): the buddy waits for its map")
            XCTAssertFalse(b.hasMap, "\(id): the first frame made the whole map")
            let began = Date()
            while !b.hasMap && Date().timeIntervalSince(began) < 20 {
                RunLoop.main.run(until: Date().addingTimeInterval(0.005))
                w.step(Physics.fixedStep, inputs: [.frost: b.tick(world: w)])
            }
            XCTAssertTrue(b.hasMap, "\(id): the map never came")
            print(String(format: "Golden first map %@: %.0f ms, off the game's thread", id, Date().timeIntervalSince(began) * 1000))
            XCTAssertEqual(w.heroes[.frost]!.pos.x, spot.x, accuracy: 1, "\(id): the buddy moved without a map")
            guard id == "1-2" else { continue }   // here the first job needs nothing from the player, only a path
            for _ in 0..<600 where b.log.isEmpty { w.step(Physics.fixedStep, inputs: [.frost: b.tick(world: w)]) }
            XCTAssertFalse(b.log.isEmpty, "\(id): the buddy starts working once it has a map")
        }
    }

    func testLineCooldowns() throws {
        let book = LineBook()
        var shown = 0
        var t = 0.0
        while t < 300 {
            if book.pick("frost.idle", now: t, kind: .idle) != nil { shown += 1 }
            t += 1
        }
        XCTAssertGreaterThan(shown, 0)
        XCTAssertLessThanOrEqual(shown, Int(300 / CompanionTuning.lineCooldown) + 1, "at most one line per 8 s")
        book.chatter = "quiet"
        XCTAssertNil(book.pick("frost.idle", now: 10_000, kind: .idle))
        XCTAssertNotNil(book.pick("frost.hint.freeze", now: 10_001, kind: .hint), "hints ignore Quiet")
    }
}
