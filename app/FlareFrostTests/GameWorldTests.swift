import XCTest
import UIKit
@testable import FlareFrost

/// Mechanics checks on the real level files: these run the same simulation the game runs.
final class GameWorldTests: XCTestCase {

    private func level(_ id: String) throws -> Level {
        let url = try XCTUnwrap(Bundle(for: AppModel.self).url(forResource: id, withExtension: "json"), "missing \(id).json")
        return try LevelLoader.decode(Data(contentsOf: url))
    }

    /// Every level bundled with the app ("1-1" … "4-12").
    private var allLevelIds: [String] {
        let urls = Bundle(for: AppModel.self).urls(forResourcesWithExtension: "json", subdirectory: nil) ?? []
        return urls.compactMap { try? LevelLoader.decode(Data(contentsOf: $0)) }.map(\.id).sorted { Catalog.order($0) < Catalog.order($1) }
    }

    private func run(_ w: GameWorld, seconds: Double, _ inputs: [Hero: HeroInput] = [:]) {
        var t = 0.0
        while t < seconds { w.step(Physics.fixedStep, inputs: inputs); t += Physics.fixedStep }
    }

    func testAllBundledLevelsLoad() throws {
        for id in allLevelIds {
            let l = try level(id)
            XCTAssertEqual(l.tiles.count, l.height, id)
            XCTAssertNotNil(l.spawn(for: .flare), id)
            XCTAssertNotNil(l.door(for: .frost), id)
        }
    }

    func testHeroesStandStillOnSpawnAndNobodyDiesInFirstThreeSeconds() throws {
        for id in allLevelIds {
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
        // R3-11 moved the wall of 2-1 one tile left (column 14).
        XCTAssertEqual(w.tile(14, 7), .iceWall)
        w.heroes[.flare]!.pos = CGPoint(x: 13.5 * w.ts, y: 2 * w.ts)
        _ = w.usePower(.flare)
        for r in 4...9 { XCTAssertEqual(w.tile(14, r), .empty, "row \(r) melted") }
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
        for id in allLevelIds {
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

    /// Designer review round 2 (R2-1): the real Jump and Power frames, on real screen sizes, never cover a
    /// spawn, door, gem, plate, lever or block. Landscape sizes and safe areas in points.
    func testControlsNeverCoverAnythingInteractiveOnAnyDevice() throws {
        // Last value: the UI scale (iPad HUD and buttons x1.3, R3-2).
        let devices: [(String, CGSize, UIEdgeInsets, CGFloat)] = [
            ("iPhone SE", CGSize(width: 667, height: 375), .zero, 1),
            ("iPhone 17 Pro", CGSize(width: 874, height: 402), UIEdgeInsets(top: 0, left: 62, bottom: 20, right: 62), 1),
            ("iPhone 17 Pro Max", CGSize(width: 956, height: 440), UIEdgeInsets(top: 0, left: 62, bottom: 20, right: 62), 1),
            ("iPad 11-inch", CGSize(width: 1180, height: 820), UIEdgeInsets(top: 0, left: 0, bottom: 20, right: 0), 1.3),
            ("iPad Pro 13-inch", CGSize(width: 1376, height: 1032), UIEdgeInsets(top: 0, left: 0, bottom: 20, right: 0), 1.3),
        ]
        for (name, screen, safe, k) in devices {
            for leftHanded in [false, true] {
                let frame = LevelFrame.make(screen: screen, fit: LevelFrame.insets(safe: safe, hudScale: k), cols: 26, rows: 12)
                let g = ControlGeometry.make(screen: screen, level: frame, layout: .standard, leftHanded: leftHanded, uiScale: k)
                // Left-handed on iPhone SE the 5-column move zone is narrow: Power is 52 pt there (still
                // above Apple's 44 pt minimum); everywhere else it stays at least 56 pt.
                XCTAssertGreaterThanOrEqual(g.powerSize, leftHanded && name == "iPhone SE" ? 50 : 56, "\(name): Power too small to tap")
                XCTAssertTrue(CGRect(origin: .zero, size: screen).insetBy(dx: 15, dy: 0).contains(g.jumpRect), "\(name): Jump closer than 16 pt to the screen edge (R3-13)")
                XCTAssertGreaterThanOrEqual(hypot(g.jump.x - g.power.x, g.jump.y - g.power.y), (g.jumpSize + g.powerSize) / 2, "\(name): buttons overlap")
                for id in allLevelIds {
                    let l = try level(id)
                    if l.isTall { continue }   // the camera keeps the player above the buttons
                    var things: [(String, CGRect)] = []
                    for h in Hero.allCases {
                        let s = l.spawn(for: h)!, d = l.door(for: h)!
                        things.append(("\(h) spawn", frame.tileRect(s.x, s.y)))
                        // R4-8: half a tile of clear space around each door, so the Power ring never touches it.
                        things.append(("\(h) door", frame.tileRect(d.x, d.y, height: 2).insetBy(dx: -frame.tile / 2, dy: -frame.tile / 2)))
                    }
                    for gem in l.gems { things.append(("gem \(gem.x),\(gem.y)", frame.tileRect(gem.x, gem.y))) }
                    for o in l.objects where [.pressurePlate, .lever, .pushBlock].contains(o.type) {
                        things.append((o.id, frame.tileRect(o.x!, o.y!, width: o.width ?? 1)))
                    }
                    // R5-5: a fan's housing and its whole air column.
                    for o in l.objects where o.type == .fan {
                        let h = o.height ?? 4
                        things.append(("\(o.id) (fan)", frame.tileRect(o.x!, o.y! - h + 1, width: o.width ?? 1, height: h)))
                    }
                    // R3-11: water, lava and ooze in the bottom rows, plus one tile past each end of a pool.
                    for (y, row) in l.tiles.enumerated() where y >= l.height - 4 {
                        for (x, c) in row.enumerated() where "WLO".contains(c) {
                            things.append(("\(c) at \(x),\(y)", frame.tileRect(x - 1, y, width: 3)))
                        }
                    }
                    for (what, r) in things {
                        let hit = ControlGeometry.circle(center: g.jump, diameter: g.jumpSize, intersects: r)
                            || ControlGeometry.circle(center: g.power, diameter: g.powerSize, intersects: r)
                        XCTAssertFalse(hit, "\(name)\(leftHanded ? " left-handed" : ""): a control covers \(id) \(what)")
                    }
                }
                print("R2-1 \(name)\(leftHanded ? " (left-handed)" : ""): tile \(Int(frame.tile)) pt, Jump \(Int(g.jumpSize)) pt, Power \(Int(g.powerSize)) pt, \(allLevelIds.count) levels clear (hazards, door margins and fans included; tools/control-check.mjs is the JS copy)")
            }
        }
    }

    /// Storm Peaks: a death goes back to the last stage entrance, with everything below it as it was.
    func testTallLevelsHaveReachableCheckpointsAndAHintPerStage() throws {
        let tall = try allLevelIds.map(level).filter(\.isTall)
        XCTAssertGreaterThanOrEqual(tall.count, 3)
        for l in tall {
            let cps = try XCTUnwrap(l.checkpoints, l.id)
            XCTAssertEqual(l.hints?.count, cps.count, "\(l.id): one hint per stage")
            for (i, c) in cps.enumerated() {
                let w = GameWorld(level: l)
                for h in Hero.allCases { let s = c.spot(for: h); w.heroes[h]!.pos = CGPoint(x: (CGFloat(s.x) + 0.5) * w.ts, y: CGFloat(w.rows - 1 - s.y) * w.ts) }
                run(w, seconds: 1)
                for h in Hero.allCases {
                    XCTAssertTrue(w.heroes[h]!.alive && w.heroes[h]!.onGround, "\(l.id) checkpoint \(i): \(h) stands safely")
                    XCTAssertLessThanOrEqual(w.heroTile(h)!.y, c.row, "\(l.id) checkpoint \(i): \(h) did not fall")
                }
            }
        }
    }

    func testRestartGoesBackToTheCheckpoint() throws {
        let l = try level("5-1"), cp = try XCTUnwrap(l.checkpoints?.first)
        let s = GameSession(level: l, mode: .solo)
        for h in Hero.allCases { let p = cp.spot(for: h); s.world.heroes[h]!.pos = CGPoint(x: (CGFloat(p.x) + 0.5) * s.world.ts, y: CGFloat(s.world.rows - 1 - p.y) * s.world.ts) }
        for _ in 0..<10 { s.fixedStep(Physics.fixedStep) }
        XCTAssertTrue(s.hasCheckpoint)
        let time = s.world.time
        s.restart()
        XCTAssertEqual(s.world.heroTile(s.activeHero), cp.spot(for: s.activeHero), "back at the stage entrance, not the start")
        XCTAssertEqual(s.world.time, time, accuracy: 0.01, "the clock keeps running")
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
