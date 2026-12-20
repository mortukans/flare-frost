import XCTest
@testable import FlareFrost

/// Solo companion (COMPANION-SPEC §10, phase 1): the buddy runs in the real simulation with the same
/// physics as the player. These tests drive it with the player standing still or teleported.
final class CompanionTests: XCTestCase {

    private func level(_ id: String) throws -> Level {
        let url = try XCTUnwrap(Bundle(for: AppModel.self).url(forResource: id, withExtension: "json"), "missing \(id).json")
        return try LevelLoader.decode(Data(contentsOf: url))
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
        for id in ["1-1", "1-3", "2-4"] {
            let l = try level(id)
            let script = try XCTUnwrap(l.companion, "\(id): no companion block")
            let w = GameWorld(level: l)
            let objects = Set(l.objects.map(\.id))
            for hero in Hero.allCases {
                let jobs = script.jobs(for: hero)
                XCTAssertFalse(jobs.isEmpty, "\(id): no script for \(hero)")
                XCTAssertTrue(jobs.contains { $0.do == .goToDoor }, "\(id) \(hero): no goToDoor")
                let snap = w.navSnapshot(for: hero)
                for j in jobs {
                    if let t = j.target { XCTAssertTrue(objects.contains(t), "\(id) \(j.id): unknown target \(t)") }
                    if let g = j.gem { XCTAssertLessThan(g, l.gems.count, "\(id) \(j.id)") }
                    if let at = j.at { XCTAssertTrue(snap.standable(at.x, at.y), "\(id) \(hero) \(j.id): at \(at.x),\(at.y) is not standable") }
                }
            }
        }
    }

    func testNavGraphHasNoLethalNodesAndFindsKeyPaths() throws {
        for id in ["1-1", "1-3", "2-4"] {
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

    func testFrostBuddyFreezesFromTheWallIn2_4() throws {
        let w = GameWorld(level: try level("2-4"))
        let b = brain(w, buddy: .frost)
        let log = play(w, b, seconds: 10) { w.isFrozen(11, 10) }
        XCTAssertTrue(w.isFrozen(11, 10), "2-4: Frost did not freeze the water (jobs: \(log))")
    }

    func testFlareBuddyHoldsThePlateIn2_4() throws {
        let w = GameWorld(level: try level("2-4"))
        let b = brain(w, buddy: .flare)
        // Flare waits by the water; the player (Frost) freezes it from the wall and walks on to the lava.
        play(w, b, seconds: 1)
        place(w, .frost, 8, 7)
        _ = w.usePower(.frost)
        b.note(.power(.frost, hit: true), time: w.time)
        place(w, .frost, 15, 9)
        let log = play(w, b, seconds: 15) { w.isActive("plate1") }
        XCTAssertTrue(w.isActive("plate1"), "2-4: Flare did not hold the plate (jobs: \(log))")
    }

    func testBuddyTeleportsBackWhenLeftFarBehind() throws {
        let w = GameWorld(level: try level("2-4"))
        let b = brain(w, buddy: .frost)
        // Freeze done, then the player runs far ahead onto the right side.
        place(w, .flare, 22, 9)
        play(w, b, seconds: 6)
        let p = w.heroTile(.flare)!, me = w.heroTile(.frost)!
        XCTAssertLessThanOrEqual(abs(p.x - me.x) + abs(p.y - me.y), CompanionTuning.catchUpDistanceTiles + 1, "the buddy did not catch up")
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
