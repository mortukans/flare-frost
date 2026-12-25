import XCTest
import UIKit
@testable import FlareFrost

/// The lobby of version 1.0.0 (live in the App Store), as far as messages go.
private final class Lobby100 {
    var isHost: Bool, guestReady = false, level = "?", hero = Hero.flare, started = false
    let t: LoopbackTransport
    /// `knew`: the match already had the partner in it. If not, 1.0.0 took itself for the guest and its first messages were lost.
    init(_ t: LoopbackTransport, me: String, knew: Bool) {
        self.t = t
        isHost = me < (knew ? t.partner!.id : "")
        t.onMessage = { [unowned self] m in
            switch m {
            case .lobby(let l, let h, _): if !self.isHost { self.level = l; self.hero = h }
            case .ready(let r): if self.isHost { self.guestReady = r }
            case .startLevel: if !self.isHost { self.started = true }
            default: break
            }
        }
        guard knew else { return }
        try? t.send(.hello(protocolVersion: 1, playerName: "Old", skinId: "", unlockedWorld: 1))
        if isHost { try? t.send(.lobby(levelId: "1-2", hostHero: .flare, hostReady: false)) }
    }
}

final class MixedVersionLobbyTests: XCTestCase {
    private func run(_ s: Double, _ a: LoopbackTransport, _ b: LoopbackTransport) {
        let end = Date().addingTimeInterval(s)
        while Date() < end { a.tick(); b.tick(); RunLoop.main.run(until: Date().addingTimeInterval(0.01)) }
    }

    func testAnOldPhoneThatThinksItIsTheGuestStillGetsAHost() {
        let (a, b) = LoopbackTransport.pair(delay: 3)
        let new = MatchService(); new.hostWait = 0.3; new.lobbyLevelId = "1-3"
        new.connected(b, myId: "B")
        let old = Lobby100(a, me: "A", knew: false)
        run(0.15, a, b)
        XCTAssertFalse(new.isHost, "first it waits for the host")
        run(0.4, a, b)
        XCTAssertTrue(new.isHost, "both phones wait for a host for ever")
        XCTAssertEqual(old.level, "1-3")
        try? a.send(.ready(true)); run(0.1, a, b)
        XCTAssertTrue(new.guestReady)
        new.start(); run(0.1, a, b)
        XCTAssertTrue(old.started)
    }

    func testReadyFromAnOldGuestIsNotLost() {
        let (a, b) = LoopbackTransport.pair(delay: 3)
        let new = MatchService(); new.hostWait = 5
        new.connected(b, myId: "B")
        _ = Lobby100(a, me: "A", knew: false)
        try? a.send(.ready(true)); run(0.1, a, b)
        XCTAssertTrue(new.isHost); XCTAssertTrue(new.guestReady)
    }

    func testAnOldHostStaysTheHost() {
        let (a, b) = LoopbackTransport.pair(delay: 3)
        let new = MatchService(); new.hostWait = 0.2
        new.connected(b, myId: "B")
        let old = Lobby100(a, me: "A", knew: true)
        run(0.5, a, b)
        XCTAssertFalse(new.isHost); XCTAssertEqual(new.lobbyLevelId, "1-2")
        new.setReady(true); run(0.1, a, b)
        XCTAssertTrue(old.guestReady)
    }

    /// Two new phones and a very slow network: the guest offers to host, then the real host's lobby arrives.
    func testASlowHostGetsItsRoleBack() {
        let (a, b) = LoopbackTransport.pair(delay: 40)
        let host = MatchService(), guest = MatchService()
        guest.hostWait = 0.1; host.lobbyLevelId = "1-3"
        host.connected(a, myId: "A"); guest.connected(b, myId: "B")
        run(0.2, a, b)
        XCTAssertTrue(guest.isHost)
        run(1.5, a, b)
        XCTAssertTrue(host.isHost); XCTAssertFalse(guest.isHost); XCTAssertEqual(guest.lobbyLevelId, "1-3")
        XCTAssertNotEqual(host.localHero, guest.localHero)
    }
}

/// Two sessions on a network that loses, doubles, delays and reorders.
final class RoughNetworkTests: XCTestCase {
    private var host: GameSession!, guest: GameSession!
    private var a: LoopbackTransport!, b: LoopbackTransport!

    private func start(_ id: String, delay: Int = 6, host h: Hero = .flare, seed: UInt64? = nil) throws {
        let level = try XCTUnwrap(Catalog.shared.level(id))
        (a, b) = LoopbackTransport.pair(delay: delay)
        if let seed { a.rng = CompanionRNG(seed: seed); b.rng = CompanionRNG(seed: seed + 1000) }
        host = GameSession(level: level, mode: .online(host: true, local: h), transport: a, partnerName: "Bea")
        guest = GameSession(level: level, mode: .online(host: false, local: h.other), transport: b, partnerName: "Ann")
    }
    private func frame() {
        if let host, host.isSimulating { host.fixedStep(Physics.fixedStep) }
        if let guest, guest.isSimulating { guest.fixedStep(Physics.fixedStep) }
        a.tick(); b.tick()
    }
    private func play(_ seconds: Double, _ each: () -> Void = {}) {
        let end = Date().addingTimeInterval(seconds)
        while Date() < end { each(); frame(); RunLoop.main.run(until: Date().addingTimeInterval(Physics.fixedStep)) }
    }
    private func kill(_ s: GameSession) { s.world.heroes[s.localHero]!.pos.y = -200 }

    private func difference() -> String? {
        let h = host.world, g = guest.world
        if host.phase != .playing || guest.phase != .playing { return "phases \(host.phase) \(guest.phase)" }
        if abs(h.time - g.time) > 0.7 { return "clocks \(h.time) \(g.time)" }
        if h.plates.map(\.pressed) != g.plates.map(\.pressed) { return "plates" }
        if h.levers.map(\.on) != g.levers.map(\.on) { return "levers" }
        if h.gates.map(\.open) != g.gates.map(\.open) { return "gates" }
        if h.gems.map(\.collected) != g.gems.map(\.collected) { return "gems" }
        if h.melted != g.melted { return "melted \(h.melted) \(g.melted)" }
        for hero in Hero.allCases {
            let p = h.heroes[hero]!.pos, q = g.heroes[hero]!.pos
            if hypot(p.x - q.x, p.y - q.y) > 6 { return "\(hero) at \(p) and \(q)" }
        }
        return nil
    }

    /// Both players run, jump, use powers, die, pause and restart at random moments. Left alone after that, both
    /// phones must show the same game.
    func testBothPhonesAgreeAfterAnything() throws {
        for (n, id) in ["1-3", "2-4", "2-1", "3-1", "1-3", "2-4", "4-1", "2-2"].enumerated() {
            try start(id, delay: 3 + n * 2 % 9, host: n % 2 == 0 ? .flare : .frost, seed: UInt64(n + 1))
            var r = CompanionRNG(seed: UInt64(77 + n)), log: [String] = []
            func roll(_ k: Int) -> Int { Int(r.next() % UInt64(k)) }
            play(7) {
                for (name, s) in [("host", host!), ("guest", guest!)] {
                    if roll(20) == 0 { s.controls.moveX = CGFloat(roll(3) - 1) }
                    if roll(25) == 0 { s.controls.jumpQueued = true; s.controls.jumpHeld = true }
                    if roll(40) == 0 { s.controls.powerQueued = true }
                    let what = roll(260)
                    if what == 0 { kill(s); log.append("\(name) dies") }
                    if what == 1 { s.pause(); log.append("\(name) pauses") }
                    if what < 5, s.phase == .paused { s.resume() }
                    if what == 5 { s.pause(); if s.phase == .paused { s.restart(); log.append("\(name) restarts") } }
                }
            }
            for s in [host!, guest!] { s.controls.moveX = 0; s.controls.jumpHeld = false }
            var left: String? = "?"
            for _ in 0..<16 where left != nil { for s in [host!, guest!] where s.phase == .paused { s.resume() }; play(0.5); left = difference() }
            print("Golden rough \(id) seed \(n + 1): \(left ?? "same") after \(log)")
            XCTAssertNil(left, "\(id) seed \(n + 1): the phones differ after \(log)")
        }
    }

    /// Whole levels on that network.
    func testLevelsCanBeFinishedOnABadNetwork() throws {
        for (n, id) in ["1-1", "1-2", "2-1"].enumerated() {
            try start(id, delay: 3, seed: UInt64(40 + n))
            let sessions = [host!, guest!]
            let brains = sessions.enumerated().map { i, s -> CompanionBrain in
                let b = CompanionBrain(buddy: s.localHero, script: s.level.companion, lines: LineBook())
                b.synchronousNav = true; b.rng = CompanionRNG(seed: UInt64(7 + i)); b.levelStarted(time: 0)
                return b
            }
            var steps = 0
            while host.phase == .playing && guest.phase == .playing && steps < 90 * 60 {
                steps += 1
                for (s, b) in zip(sessions, brains) {
                    let i = b.tick(world: s.world)
                    s.controls.moveX = i.moveX; s.controls.jumpHeld = i.jumpHeld
                    if i.jumpPressed { s.controls.jumpQueued = true }
                    if i.powerPressed { s.controls.powerQueued = true }
                }
                frame()
                let events = sessions.flatMap(\.world.events)
                for (s, b) in zip(sessions, brains) { for e in events { b.note(e, time: s.world.time) } }
            }
            for _ in 0..<60 { frame() }
            print("Golden rough finish \(id): \(Double(steps) / 60) s, host \(host.phase), guest \(guest.phase)")
            XCTAssertEqual(host.phase, .complete, id); XCTAssertEqual(guest.phase, .complete, id)
            XCTAssertEqual(host.result?.stars, guest.result?.stars, id)
            XCTAssertEqual(host.result?.gemsFlare, guest.result?.gemsFlare, id); XCTAssertEqual(host.result?.gemsFrost, guest.result?.gemsFrost, id)
        }
    }

    /// The partner still stands on the lever when we restart: that must not pull it in the new run.
    func testThePartnersOldPlaceDoesNothingInTheNewRun() throws {
        try start("1-3", delay: 12)
        let lever = host.world.levers[0].rect
        for _ in 0..<5 { frame() }
        guest.world.heroes[.frost]!.pos = CGPoint(x: lever.midX, y: lever.minY)
        for _ in 0..<40 { frame() }
        XCTAssertTrue(host.world.levers[0].on)
        host.pause(); host.restart()
        for _ in 0..<60 { frame() }
        XCTAssertFalse(host.world.levers[0].on, "pulled by a hero who is not there")
        XCTAssertFalse(guest.world.levers[0].on)
    }

    /// 1.0.0 goes on sending its place until it has restarted too.
    func testAnOldPartnersPlaceDoesNothingAfterTheHostDies() throws {
        try start("1-3", delay: 6)
        guest = nil
        let lever = host.world.levers[0].rect, spawn = host.world.heroes[.frost]!.pos
        var tick: UInt32 = 0, place = CGPoint(x: lever.midX, y: lever.minY), died: Date?
        b.onMessage = { m in if case .death = m { died = Date() } }
        let old = {
            tick += 1
            if let d = died, Date().timeIntervalSince(d) > Physics.deathRestartDelay { place = spawn }
            if tick % 2 == 0 { try? self.b.send(.heroState(HeroState(hero: .frost, x: Float(place.x), y: Float(place.y), velocityX: 0, velocityY: 0, facingRight: true, animation: 1, tick: tick))) }
        }
        play(0.6, old)
        XCTAssertTrue(host.world.levers[0].on)
        kill(host)
        play(Physics.deathRestartDelay + 0.8, old)
        XCTAssertLessThan(host.world.time, 3)
        XCTAssertFalse(host.world.levers[0].on, "pulled by a hero who is not there")
        XCTAssertEqual(host.world.heroes[.frost]!.pos.x, spawn.x, accuracy: 2)
    }

    /// 1.0.0 as guest takes every snapshot newer than the last. One from the old run after its restart shuts out the new run.
    func testAnOldGuestIsNotShutOutAfterItsDeath() throws {
        try start("1-2", delay: 6)
        guest = nil
        var last = -1.0, dead = false
        b.onMessage = { m in
            switch m {
            case .worldSnapshot(let s), .worldSnapshotReliable(let s): if s.time > last { last = s.time }
            default: break
            }
        }
        host.world.time = 40
        play(0.4)
        XCTAssertGreaterThan(last, 39)
        try? b.send(.death(hero: .frost, tick: 1)); dead = true
        play(Physics.deathRestartDelay)
        last = -1
        play(0.8)
        XCTAssertTrue(dead); XCTAssertLessThan(last, 5, "the old guest no longer sees plates and gates")
    }

    /// A hero who falls into the lava while the level is already restarting is not a second death for the partner.
    func testASecondDeathDuringTheRestartIsNotSent() throws {
        try start("1-2", delay: 6)
        for _ in 0..<20 { frame() }
        kill(guest)
        play(0.5)
        XCTAssertEqual(host.phase, .dying)
        kill(host)
        play(0.2)
        XCTAssertFalse(a.sent.contains { if case .death = $0 { return true }; return false })
        play(1.2)
        XCTAssertEqual(host.phase, .playing); XCTAssertEqual(guest.phase, .playing)
        XCTAssertEqual(host.world.time, guest.world.time, accuracy: 0.6)
    }

    /// The guest runs up to an ice wall and melts it the moment it is in reach. The host draws the guest a little behind.
    func testAWallMeltedByARunningGuestIsMeltedOnBothPhones() throws {
        var spot: (String, Int, Int)?
        for l in Catalog.shared.levels where spot == nil && l.companion != nil {
            let w = GameWorld(level: l)
            for r in 1..<(w.rows - 1) where spot == nil {
                for c in 8..<w.cols where w.tile(c, r) == .iceWall && w.tile(c, r + 1) == .stone
                    && (1...7).allSatisfy({ w.tile(c - $0, r) == .empty && w.tile(c - $0, r + 1) == .stone })
                    && l.objects.allSatisfy({ abs(($0.x ?? -99) - c) > 9 || abs(($0.y ?? -99) - r) > 2 }) { spot = (l.id, c, r); break }
            }
        }
        let (id, c, r) = try XCTUnwrap(spot, "no level with a wall to run up to")
        print("Golden wall \(id) at \(c), \(r)")
        try start(id, delay: 6, host: .frost)
        let at = CGPoint(x: guest.world.tileRect(c - 6, r).midX, y: guest.world.tileRect(c, r).minY)
        guest.world.heroes[.flare]!.pos = at
        for _ in 0..<40 { frame() }
        guest.controls.moveX = 1
        for _ in 0..<120 {
            if guest.world.melted.isEmpty, guest.world.col(guest.world.heroes[.flare]!.pos.x) == c - 2 { guest.controls.powerQueued = true }
            frame()
            if !guest.world.melted.isEmpty { guest.controls.moveX = 0 }
        }
        XCTAssertFalse(guest.world.melted.isEmpty)
        XCTAssertEqual(host.world.melted, guest.world.melted, "the wall is gone on one phone and stands on the other")
    }

    /// The host finishes in the same moment the guest taps Restart.
    func testTheGuestsGemsCountWhenARestartCrossesTheFinish() throws {
        try start("1-2", delay: 6)
        host.world.time = 20
        for _ in 0..<20 { frame() }
        for i in host.world.gems.indices { host.world.gems[i].collected = true }
        host.debugFinishNow()
        guest.pause(); guest.restart()
        for _ in 0..<20 { frame() }
        XCTAssertEqual(guest.phase, .complete)
        XCTAssertEqual(guest.result?.gemsFlare, host.result?.gemsFlare); XCTAssertEqual(guest.result?.gemsFrost, host.result?.gemsFrost)
    }
}

/// Full-screen ads and the game under them.
final class AdsAndGameTests: XCTestCase {
    private func dueAds() -> Ads { let ads = Ads(); ads.standIn = {}; for _ in 0..<AdRules.interstitialEveryNthCompletion { ads.noteCompletion() }; return ads }

    func testASecondTapDoesNotStartTheGameBehindTheAd() {
        let ads = dueAds()
        var went = 0
        ads.showInterstitialIfDue(online: false) { went += 1 }
        ads.showInterstitialIfDue(online: false) { went += 1 }
        XCTAssertEqual(went, 0, "the next level started under the ad")
        ads.finishFullScreen(failed: false)
        XCTAssertEqual(went, 1)
        ads.showInterstitialIfDue(online: false) { went += 1 }
        XCTAssertEqual(went, 2, "no ad due: straight on")
    }

    func testASecondTapDoesNotGiveTheRewardBeforeTheAd() {
        let ads = Ads(); var shown = 0, given = 0
        ads.standIn = { shown += 1 }
        ads.showRewarded { if $0 { given += 1 } }
        ads.showRewarded { if $0 { given += 1 } }
        XCTAssertEqual(shown, 1); XCTAssertEqual(given, 0)
        ads.finishFullScreen(failed: false)
        XCTAssertEqual(given, 0, "closed early: no reward")
        ads.showRewarded { if $0 { given += 1 } }
        ads.finishFullScreen(failed: true)
        XCTAssertEqual(given, 1, "an ad that fails never costs the player the reward")
    }

    func testOnlineGamesNeverShowAnAd() {
        let ads = dueAds(); var shown = 0, went = 0
        ads.standIn = { shown += 1 }
        ads.showInterstitialIfDue(online: true) { went += 1 }
        XCTAssertEqual(shown, 0); XCTAssertEqual(went, 1)
    }

    private func appOnResults() throws -> (AppModel, LevelResult) {
        SaveStore.shared.update { $0.isProDebug = false }
        let app = AppModel()
        app.play(try XCTUnwrap(Catalog.shared.level("1-1")))
        app.session?.debugFinish()
        let r = try XCTUnwrap(app.session?.result)
        app.showResults(r)
        return (app, r)
    }

    /// "Play solo while waiting", an ad after the level, and the partner is found behind the ad.
    func testAPartnerFoundBehindAnAdIsNotSentAway() throws {
        for goOn in ["levels", "next"] {
            let (app, r) = try appOnResults(), ads = dueAds()
            let (a, b) = LoopbackTransport.pair()
            app.leaveResults(r, ads: ads) { if goOn == "levels" { app.endGame() } else { app.play(Catalog.shared.level("1-2")!) } }
            app.match.connected(a, myId: "A", quick: true)
            XCTAssertEqual(app.top, .lobby)
            ads.finishFullScreen(failed: false)
            XCTAssertEqual(app.top, .lobby, goOn); XCTAssertNil(app.session, goOn)
            XCTAssertFalse(a.disconnected, "\(goOn): the ad ended the match")
            withExtendedLifetime(b) {}
        }
    }

    func testLeavingTheSoloLevelWhileThePartnerConnectsKeepsTheMatch() throws {
        let (app, _) = try appOnResults()
        let (a, b) = LoopbackTransport.pair()
        a.partner = nil
        app.match.connected(a, myId: "A", quick: true)
        app.endGame()
        XCTAssertFalse(a.disconnected)
        a.partner = MatchPartner(id: "B", name: "Bea"); a.onConnect?()
        XCTAssertEqual(app.top, .lobby); XCTAssertEqual(app.match.status, .lobby)
        withExtendedLifetime(b) {}
    }
}

final class DailyTests: XCTestCase {
    func testADailyFinishedAfterMidnightCountsForItsOwnDay() throws {
        let save = SaveStore.shared, before = save.data
        defer { save.update { $0 = before } }
        save.update { $0.dailyBest = [:] }
        let s = GameSession(level: try XCTUnwrap(Catalog.shared.level("1-1")), mode: .daily)
        s.dailyKey = "2000-01-01"     // it was started yesterday
        s.debugFinish()
        XCTAssertEqual(Array(save.data.dailyBest.keys), ["2000-01-01"], "today's challenge looks done, and it was never played")
    }
}
