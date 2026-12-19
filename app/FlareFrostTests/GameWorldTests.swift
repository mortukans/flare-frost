import XCTest
@testable import FlareFrost

/// Mechanics checks on the real level files: these run the same simulation the game runs.
final class GameWorldTests: XCTestCase {

    private func level(_ id: String) throws -> Level {
        let url = try XCTUnwrap(Bundle(for: AppModel.self).url(forResource: id, withExtension: "json"), "missing \(id).json")
        return try LevelLoader.decode(Data(contentsOf: url))
    }

    private func run(_ w: GameWorld, seconds: Double, _ inputs: [Hero: HeroInput] = [:]) {
        var t = 0.0
        while t < seconds { w.step(Physics.fixedStep, inputs: inputs); t += Physics.fixedStep }
    }

    func testAllBundledLevelsLoad() throws {
        for id in ["1-1", "1-2", "1-3", "1-4", "1-5", "1-6", "1-7", "2-1", "2-2", "2-3", "2-4"] {
            let l = try level(id)
            XCTAssertEqual(l.tiles.count, l.height, id)
            XCTAssertNotNil(l.spawn(for: .flare), id)
            XCTAssertNotNil(l.door(for: .frost), id)
        }
    }

    func testHeroesStandStillOnSpawnAndNobodyDiesInFirstThreeSeconds() throws {
        for id in ["1-1", "1-2", "1-3", "1-4", "1-5", "1-6", "1-7", "2-1", "2-2", "2-3", "2-4"] {
            let w = GameWorld(level: try level(id))
            let start = w.heroes[.flare]!.pos
            run(w, seconds: Physics.spawnSafeTime)
            XCTAssertTrue(w.heroes[.flare]!.alive && w.heroes[.frost]!.alive, "\(id): a hero died at spawn")
            XCTAssertTrue(w.heroes[.flare]!.onGround, "\(id): Flare is not standing")
            XCTAssertEqual(w.heroes[.flare]!.pos.y, start.y, accuracy: 1, "\(id): Flare fell from spawn")
        }
    }

    func testFlareDiesInWaterFrostDoesNot() throws {
        let w = GameWorld(level: try level("1-1"))
        // Walk Flare right into the pool (cols 7-11).
        run(w, seconds: 3, [.flare: HeroInput(moveX: 1)])
        XCTAssertFalse(w.heroes[.flare]!.alive, "Flare should die in water")

        let w2 = GameWorld(level: try level("1-1"))
        run(w2, seconds: 2.0, [.frost: HeroInput(moveX: 1)])
        XCTAssertTrue(w2.heroes[.frost]!.alive, "Frost is safe in water")
    }

    func testFreezeMakesABridgeFlareCanCross() throws {
        let w = GameWorld(level: try level("1-1"))
        // Frost spawns next to the pool (cols 8-12) and freezes it.
        run(w, seconds: 0.3)
        w.step(Physics.fixedStep, inputs: [.frost: HeroInput(powerPressed: true)])
        XCTAssertTrue(w.isFrozen(10, 10), "the pool surface should be ice")
        // Flare runs across the ice.
        run(w, seconds: 2.4, [.flare: HeroInput(moveX: 1)])
        XCTAssertTrue(w.heroes[.flare]!.alive, "Flare crossed on the bridge")
        XCTAssertGreaterThan(w.heroes[.flare]!.pos.x, 13 * w.ts)
    }

    func testHeatPulseMeltsTheWholeIceWall() throws {
        let w = GameWorld(level: try level("2-1"))
        XCTAssertEqual(w.tile(15, 7), .iceWall)
        w.heroes[.flare]!.pos = CGPoint(x: 14.5 * w.ts, y: 2 * w.ts)
        _ = w.usePower(.flare)
        for r in 4...9 { XCTAssertEqual(w.tile(15, r), .empty, "row \(r) melted") }
    }

    func testPlateRaisesTheLift() throws {
        let w = GameWorld(level: try level("1-2"))
        let startY = w.platforms[0].origin.y
        // Flare stands on the plate on the left ledge.
        let plate = w.plates[0].rect
        w.heroes[.flare]!.pos = CGPoint(x: plate.midX, y: plate.minY)
        run(w, seconds: 1.5)
        XCTAssertTrue(w.plates[0].pressed, "Flare is on the plate")
        XCTAssertGreaterThan(w.platforms[0].origin.y, startY + 50, "lift rose")
    }

    /// Designer review round 1 (G1, G3, G8): nothing interactive under the controls, the HUD or the screen edge.
    func testNothingInteractiveUnderTheControls() throws {
        for id in ["1-1", "1-2", "1-3", "1-4", "1-5", "1-6", "1-7", "2-1", "2-2", "2-3", "2-4"] {
            let l = try level(id)
            func blocked(_ x: Int, _ y: Int) -> Bool {
                (y >= l.height - 4 && x <= 4) || (y >= l.height - 4 && x >= l.width - 6) || y <= 1 || x == 0 || x == l.width - 1
            }
            for h in Hero.allCases {
                let s = l.spawn(for: h)!, d = l.door(for: h)!
                XCTAssertFalse(blocked(s.x, s.y), "\(id) \(h) spawn")
                XCTAssertFalse(blocked(d.x, d.y) || blocked(d.x, d.y + 1), "\(id) \(h) door")
            }
            for g in l.gems { XCTAssertFalse(blocked(g.x, g.y), "\(id) gem \(g.x),\(g.y)") }
            for o in l.objects where [.pressurePlate, .lever, .pushBlock].contains(o.type) {
                for i in 0..<(o.width ?? 1) { XCTAssertFalse(blocked(o.x! + i, o.y!), "\(id) \(o.id)") }
            }
        }
    }

    func testJumpIsAboutThreeTilesHigh() throws {
        let w = GameWorld(level: try level("1-1"))
        let y0 = w.heroes[.flare]!.pos.y
        var top = y0
        w.step(Physics.fixedStep, inputs: [.flare: HeroInput(jumpHeld: true, jumpPressed: true)])
        for _ in 0..<40 {
            w.step(Physics.fixedStep, inputs: [.flare: HeroInput(jumpHeld: true)])
            top = max(top, w.heroes[.flare]!.pos.y)
        }
        XCTAssertGreaterThan(top - y0, 96, "can clear a 3-tile ledge")
        XCTAssertLessThan(top - y0, 4 * 32, "cannot clear 4 tiles")
    }

    func testBothAtDoorsCompletes() throws {
        let w = GameWorld(level: try level("1-1"))
        for h in Hero.allCases {
            let d = w.doors[h]!
            w.heroes[h]!.pos = CGPoint(x: d.midX, y: d.minY)
        }
        run(w, seconds: 0.2)
        XCTAssertTrue(w.completed)
    }

    func testSnapshotRoundTripsOnline() throws {
        let host = GameWorld(level: try level("2-4"))
        host.plates[0].pressed = true
        _ = host.usePower(.flare)
        let data = try JSONEncoder().encode(NetMessage.worldSnapshot(host.snapshot()))
        guard case .worldSnapshot(let s) = try JSONDecoder().decode(NetMessage.self, from: data) else { return XCTFail("wrong message") }
        let guest = GameWorld(level: try level("2-4"))
        guest.authority = false
        guest.apply(s)
        XCTAssertEqual(guest.plates[0].pressed, true)
    }

    func testRoomCodeGroupIsStable() {
        XCTAssertEqual(RoomCode.playerGroup(for: "kx7q2m"), RoomCode.playerGroup(for: "KX7Q2M"))
        XCTAssertNotEqual(RoomCode.playerGroup(for: "KX7Q2M"), 0)
    }
}
