import XCTest
import UIKit
@testable import FlareFrost

/// Two phones in one process: what one side sends arrives at the other `delay` ticks later, as real encoded data.
final class LoopbackTransport: MatchTransport {
    var partner: MatchPartner?
    var onConnect: (() -> Void)?
    var onMessage: ((NetMessage) -> Void)?
    var onDisconnect: (() -> Void)?
    weak var other: LoopbackTransport?
    var delay = 0
    private(set) var sent: [NetMessage] = []
    private(set) var disconnected = false
    private var inbox: [(due: Int, data: Data)] = []
    private var now = 0
    /// Bad network: unreliable messages get lost, doubled and overtake each other; reliable ones keep their order (Game
    /// Center promises that) but some take up to 0.4 s longer, so unreliable ones overtake them.
    var rng: CompanionRNG?
    private var lastReliableDue = 0
    private func roll(_ n: Int) -> Int { Int(rng!.next() % UInt64(n)) }

    static func pair(delay: Int = 0) -> (LoopbackTransport, LoopbackTransport) {
        let a = LoopbackTransport(), b = LoopbackTransport()
        a.partner = MatchPartner(id: "B", name: "Bea"); b.partner = MatchPartner(id: "A", name: "Ann")
        a.other = b; b.other = a; a.delay = delay; b.delay = delay
        return (a, b)
    }

    func send(_ message: NetMessage) throws {
        sent.append(message)
        guard let other, !disconnected else { return }
        let data = try JSONEncoder().encode(message)
        guard rng != nil else { other.inbox.append((due: other.now + delay, data: data)); return }
        if message.delivery == .reliable {
            lastReliableDue = max(lastReliableDue, other.now + delay + roll(3) + (roll(6) == 0 ? roll(24) : 0))
            other.inbox.append((due: lastReliableDue, data: data))
        } else {
            for _ in 0..<(roll(5) == 0 ? 0 : roll(8) == 0 ? 2 : 1) { other.inbox.append((due: other.now + delay + roll(9), data: data)) }
        }
    }

    /// One tick passes; everything due is handed over in order.
    func tick() {
        now += 1
        let due = inbox.enumerated().filter { $0.element.due <= now }.sorted { ($0.element.due, $0.offset) < ($1.element.due, $1.offset) }
        inbox.removeAll { $0.due <= now }
        for d in due { if let m = try? JSONDecoder().decode(NetMessage.self, from: d.element.data) { onMessage?(m) } }
    }

    func disconnect() {
        guard !disconnected else { return }
        disconnected = true
        other?.onDisconnect?()
    }
}

final class LobbyTests: XCTestCase {
    private func settle(_ a: LoopbackTransport, _ b: LoopbackTransport) { for _ in 0..<6 { a.tick(); b.tick() } }

    /// Two services in one lobby. Ann ("A") has the lower id, so she hosts.
    private func lobby() -> (host: MatchService, guest: MatchService, a: LoopbackTransport, b: LoopbackTransport) {
        let (a, b) = LoopbackTransport.pair()
        let host = MatchService(), guest = MatchService()
        host.connected(a, myId: "A"); guest.connected(b, myId: "B")
        settle(a, b)
        return (host, guest, a, b)
    }

    func testBothPhonesAgreeOnTheHostAndTheLobbyOpens() {
        let (a, b) = LoopbackTransport.pair()
        let host = MatchService(), guest = MatchService()
        var opened = 0
        host.onLobby = { opened += 1 }; guest.onLobby = { opened += 1 }
        host.lobbyLevelId = "1-3"
        host.connected(a, myId: "A"); guest.connected(b, myId: "B")
        settle(a, b)
        XCTAssertTrue(host.isHost); XCTAssertFalse(guest.isHost)
        XCTAssertEqual(host.status, .lobby); XCTAssertEqual(guest.status, .lobby)
        XCTAssertEqual(guest.lobbyLevelId, "1-3", "the guest sees the host's level")
        XCTAssertNotEqual(host.localHero, guest.localHero)
        XCTAssertEqual(opened, 2, "an accepted invite or a quick match must bring the player to the lobby")
    }

    /// GameKit hands over the match before the other phone is connected. That made both phones the guest.
    func testAMatchWhosePartnerIsStillConnectingWaits() {
        let (a, b) = LoopbackTransport.pair()
        let host = MatchService(), guest = MatchService()
        a.partner = nil
        host.connected(a, myId: "A")
        XCTAssertNotEqual(host.status, .lobby)
        XCTAssertTrue(a.sent.isEmpty, "nothing is sent into the void")
        guest.connected(b, myId: "B")
        a.tick()                                  // Bea's hello is here before Game Center says she is
        XCTAssertNotEqual(host.status, .lobby)
        a.partner = MatchPartner(id: "B", name: "Bea")
        a.onConnect?()
        settle(a, b)
        XCTAssertTrue(host.isHost); XCTAssertFalse(guest.isHost)
        XCTAssertEqual(host.status, .lobby); XCTAssertEqual(guest.status, .lobby)
    }

    func testReadySentWhileTheHostIsStillOnResultsCounts() throws {
        let (host, guest, a, b) = lobby()
        guest.setReady(true); settle(a, b)
        XCTAssertTrue(host.guestReady)
        var hostGame: GameSession?, guestGame: GameSession?
        let level = try XCTUnwrap(Catalog.shared.level("1-1"))
        host.onStart = { _, h, t, p in hostGame = GameSession(level: level, mode: .online(host: true, local: h), transport: t, partnerName: p) }
        guest.onStart = { _, h, t, p in guestGame = GameSession(level: level, mode: .online(host: false, local: h), transport: t, partnerName: p) }
        host.start(); settle(a, b)
        let hg = try XCTUnwrap(hostGame), gg = try XCTUnwrap(guestGame)
        hg.onLobbyMessage = { host.receive($0) }; gg.onLobbyMessage = { guest.receive($0) }
        hg.debugFinish(); settle(a, b)
        XCTAssertEqual(gg.phase, .complete, "the guest finishes with the host")
        // The guest goes back to the lobby first and taps Ready; the host follows.
        guest.hookLobby(); guest.setReady(true); settle(a, b)
        host.hookLobby(); settle(a, b)
        XCTAssertTrue(host.guestReady, "the host's Start button must be on")
        XCTAssertEqual(guest.status, .lobby)
    }

    /// 1.0.0 as host forgets "ready" on its way back to the lobby and then sends the lobby state.
    func testReadyIsRepeatedForAnOlderHost() {
        let (_, guest, a, b) = lobby()
        guest.setReady(true); settle(a, b)
        let before = b.sent.count
        try? a.send(.lobby(levelId: "1-2", hostHero: .flare, hostReady: false)); settle(a, b)
        guard case .ready(true)? = b.sent.dropFirst(before).first else { return XCTFail("ready was not repeated") }
    }

    func testPartnerWhoLeftOnResultsIsNotShownAsWaiting() throws {
        let (host, _, a, b) = lobby()
        let level = try XCTUnwrap(Catalog.shared.level("1-1"))
        let game = GameSession(level: level, mode: .online(host: true, local: .flare), transport: a, partnerName: "Bea")
        game.onLobbyMessage = { host.receive($0) }
        game.debugFinish()
        b.disconnect()
        host.hookLobby()
        XCTAssertEqual(host.status, .failed("\(host.partnerName) left."))
    }

    func testBlockedPlayerIsNotMatchedAgain() {
        let save = SaveStore.shared, before = save.data.blockedPlayers
        defer { save.update { $0.blockedPlayers = before } }
        save.update { $0.blockedPlayers = ["Bea"] }
        let (a, _) = LoopbackTransport.pair()
        let me = MatchService()
        me.connected(a, myId: "A", quick: true)
        guard case .failed = me.status else { return XCTFail("matched with a blocked player") }
        XCTAssertTrue(a.disconnected)
    }

    /// Versions meet: a level only the newer app has must not leave the host alone in it.
    func testALevelThisVersionDoesNotHaveIsRefused() {
        let (_, guest, a, b) = lobby()
        guest.onStart = { _, _, _, _ in XCTFail("started a level that does not exist") }
        try? a.send(.startLevel(levelId: "99-1", hostHero: .flare, seed: 0)); settle(a, b)
        guard case .failed = guest.status else { return XCTFail("no message") }
        guard case .leave? = b.sent.last else { return XCTFail("the host was not told") }
    }

    /// Players on 1.0.0 and 1.0.1 do not have Storm Peaks, and tall levels are made for one player and a buddy.
    func testTallLevelsAreNotOfferedForTheDailyDuo() {
        XCTAssertTrue(Catalog.shared.levels.contains(where: \.isTall))
        XCTAssertFalse(SaveStore.shared.dailyLevel(pro: true)?.isTall ?? false)
    }

    func testADifferentProtocolIsRefusedOnBothPhones() {
        let (host, _, a, b) = lobby()
        try? b.send(.hello(protocolVersion: netProtocolVersion + 1, playerName: "Bea", skinId: "", unlockedWorld: 1)); settle(a, b)
        guard case .failed(let msg) = host.status else { return XCTFail("no message") }
        XCTAssertTrue(msg.contains("version"))
    }

    /// The messages 1.0.0 sends, byte for byte in shape: 1.0.1 and 1.1.0 must keep reading them.
    func testMessagesFromVersion100StillDecode() throws {
        let old = [
            #"{"hello":{"protocolVersion":1,"playerName":"Ann","skinId":"flare.classic","unlockedWorld":1}}"#,
            #"{"lobby":{"levelId":"1-1","hostHero":"flare","hostReady":false}}"#,
            #"{"ready":{"_0":true}}"#,
            #"{"startLevel":{"levelId":"1-1","hostHero":"flare","seed":0}}"#,
            #"{"heroState":{"_0":{"hero":"frost","x":1,"y":2,"velocityX":0,"velocityY":0,"facingRight":true,"animation":1,"tick":7}}}"#,
            #"{"worldSnapshot":{"_0":{"time":1.5,"plates":[true],"levers":[],"gates":[-0.5],"platforms":[1,2],"blocks":[],"gems":[false],"melted":[3],"frozen":[{"key":4,"left":2}]}}}"#,
            #"{"death":{"hero":"frost","tick":9}}"#, #"{"restart":{}}"#, #"{"leave":{}}"#, #"{"paused":{"_0":true}}"#,
            #"{"levelComplete":{"timeSeconds":12.5,"gems":3}}"#, #"{"emote":{"_0":"nice"}}"#, #"{"ping":{"x":1,"y":2}}"#,
        ]
        XCTAssertEqual(netProtocolVersion, 1)
        for s in old { XCTAssertNoThrow(try JSONDecoder().decode(NetMessage.self, from: Data(s.utf8)), s) }
    }
}

/// A whole online game: two real sessions, 100 ms apart.
final class OnlineGameTests: XCTestCase {
    private var host: GameSession!, guest: GameSession!
    private var a: LoopbackTransport!, b: LoopbackTransport!

    private func start(_ id: String, delay: Int = 6) throws {
        let level = try XCTUnwrap(Catalog.shared.level(id))
        (a, b) = LoopbackTransport.pair(delay: delay)
        host = GameSession(level: level, mode: .online(host: true, local: .flare), transport: a, partnerName: "Bea")
        guest = GameSession(level: level, mode: .online(host: false, local: .frost), transport: b, partnerName: "Ann")
    }

    private func frame() {
        if host.isSimulating { host.fixedStep(Physics.fixedStep) }
        if guest.isSimulating { guest.fixedStep(Physics.fixedStep) }
        a.tick(); b.tick()
    }

    /// Real time, because a death restarts the level by the clock.
    private func play(seconds: Double) {
        let end = Date().addingTimeInterval(seconds)
        while Date() < end { frame(); RunLoop.main.run(until: Date().addingTimeInterval(Physics.fixedStep)) }
    }

    private func kill(_ s: GameSession) { s.world.heroes[s.localHero]!.pos.y = -200 }

    private func expectGuestSeesThePlate(_ why: String) {
        for _ in 0..<30 { frame() }
        XCTAssertFalse(guest.world.plates[0].pressed, why)
        let plate = host.world.plates[0].rect
        host.world.heroes[.flare]!.pos = CGPoint(x: plate.midX, y: plate.minY)
        for _ in 0..<30 { frame() }
        XCTAssertTrue(host.world.plates[0].pressed)
        XCTAssertTrue(guest.world.plates[0].pressed, "\(why): the guest no longer sees the shared objects")
    }

    /// The guest restarts a moment before the host. The host's last old snapshot shut out all new ones for as long
    /// as the old run had lasted: plates, gates and lifts stood still on the guest's phone.
    func testSharedObjectsStillWorkAfterTheGuestDies() throws {
        try start("1-2")
        for _ in 0..<60 { frame() }
        host.world.time = 40
        for _ in 0..<20 { frame() }
        XCTAssertEqual(guest.world.time, 40, accuracy: 1)
        kill(guest)
        play(seconds: Physics.deathRestartDelay + 0.8)
        XCTAssertEqual(host.phase, .playing); XCTAssertEqual(guest.phase, .playing)
        XCTAssertLessThan(host.world.time, 3); XCTAssertLessThan(guest.world.time, 3)
        expectGuestSeesThePlate("after the guest's death")
    }

    func testSharedObjectsStillWorkAfterTheHostDiesOrTheGuestRestarts() throws {
        try start("1-2")
        host.world.time = 40
        for _ in 0..<20 { frame() }
        kill(host)
        play(seconds: Physics.deathRestartDelay + 0.8)
        expectGuestSeesThePlate("after the host's death")
        host.world.time = 40
        for _ in 0..<20 { frame() }
        guest.restart()
        for _ in 0..<20 { frame() }
        expectGuestSeesThePlate("after the guest's restart")
    }

    func testADeathWhileThePartnerIsPausedRestartsBothPhones() throws {
        try start("1-2")
        host.world.time = 40
        for _ in 0..<20 { frame() }
        host.pause()
        for _ in 0..<20 { frame() }
        XCTAssertEqual(guest.bubble(for: .flare), "Paused", "the pause menu promises that the partner sees it")
        kill(guest)
        play(seconds: Physics.deathRestartDelay + 0.8)
        XCTAssertLessThan(host.world.time, 3, "the paused host plays on in the old run")
        XCTAssertLessThan(guest.world.time, 3)
        XCTAssertEqual(host.phase, .paused, "and it is still paused")
        host.resume()
        for _ in 0..<20 { frame() }
        XCTAssertNil(guest.bubble(for: .flare))
        expectGuestSeesThePlate("after a death behind the pause menu")
    }

    func testKeepPlayingSoloAfterThePartnerDropsOutDuringADeath() throws {
        try start("1-2")
        for _ in 0..<10 { frame() }
        kill(host); host.fixedStep(Physics.fixedStep)
        XCTAssertEqual(host.phase, .dying)
        b.disconnect()
        XCTAssertEqual(host.phase, .partnerLost)
        host.continueSolo()
        XCTAssertTrue(host.world.heroes[.flare]!.alive, "a dead hero cannot play on")
        XCTAssertEqual(host.phase, .playing)
        host.debugFinish()
        XCTAssertNil(host.result?.partnerName, "a level finished alone offers the next level, not 'Play again together'")
    }

    /// The guest takes over with everything as it was: same plates, gates and gems, now simulated on this phone.
    func testGuestTakesOverWhenTheHostDropsOut() throws {
        try start("1-2")
        for _ in 0..<60 { frame() }
        a.disconnect()
        XCTAssertEqual(guest.phase, .partnerLost)
        guest.continueSolo()
        let plate = guest.world.plates[0].rect
        guest.world.heroes[.flare]!.pos = CGPoint(x: plate.midX, y: plate.minY)
        for _ in 0..<20 { guest.fixedStep(Physics.fixedStep) }
        XCTAssertTrue(guest.world.plates[0].pressed)
        XCTAssertTrue(guest.isSolo)
    }

    /// Real levels from start to finish: each phone plays its own hero (on the buddy's script) and sees the other's
    /// moves 50 ms late.
    func testTwoPhonesFinishLevelsTogether() throws {
        for id in ["1-1", "1-2", "2-1", "2-4", "3-1"] {
            try start(id, delay: 3)
            let sessions = [host!, guest!]
            let brains = sessions.enumerated().map { i, s -> CompanionBrain in
                let b = CompanionBrain(buddy: s.localHero, script: s.level.companion, lines: LineBook())
                b.synchronousNav = true
                b.rng = CompanionRNG(seed: UInt64(7 + i))
                b.levelStarted(time: 0)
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
            for _ in 0..<10 { frame() }
            print("Golden online \(id): \(Double(steps) / 60) s, host \(host.phase), guest \(guest.phase), jobs \(brains.map(\.log)), notes \(brains.map(\.deathNotes))")
            XCTAssertEqual(host.phase, .complete, "\(id): the host did not finish")
            XCTAssertEqual(guest.phase, .complete, "\(id): the guest did not finish")
            XCTAssertEqual(host.result?.stars, guest.result?.stars, "\(id): both phones give the same stars")
            XCTAssertEqual(host.result?.gemsFrost, guest.result?.gemsFrost, id)
        }
    }
}

/// Game Center sign-in: every way iOS can answer (or not) must end in something the player can see.
final class SignInTests: XCTestCase {
    private final class Account: GameCenterAccount {
        var isAuthenticated = false
        var displayName = "Ann"
        /// What iOS does each time a handler is set.
        var answer: ((UIViewController?, Error?) -> Void) -> Void = { _ in }
        var authenticateHandler: ((UIViewController?, Error?) -> Void)? { didSet { if let h = authenticateHandler { answer(h) } } }
    }
    private let cancelled = NSError(domain: "GKErrorDomain", code: 2)
    private var shown: [UIViewController] = []
    private var hasWindow = true

    private func service(_ account: Account) -> MatchService {
        shown = []; hasWindow = true
        return MatchService(account: account, answerWait: 0.2) { [unowned self] vc in
            if self.hasWindow { self.shown.append(vc) }
            return self.hasWindow
        }
    }
    private func wait(_ s: Double = 0.05) { RunLoop.main.run(until: Date().addingTimeInterval(s)) }

    func testAlreadySignedIn() {
        let a = Account(); a.isAuthenticated = true; a.answer = { $0(nil, nil) }
        let m = service(a)
        m.authenticate(); wait()
        XCTAssertTrue(m.signedIn); XCTAssertEqual(m.playerName, "Ann"); XCTAssertFalse(m.showSignInHelp)
    }

    func testAppleSheetIsShownAndSigningInWorks() {
        let a = Account(), sheet = UIViewController()
        a.answer = { $0(sheet, nil) }
        let m = service(a)
        m.authenticate(); wait()
        XCTAssertEqual(shown, [sheet])
        a.isAuthenticated = true; a.authenticateHandler?(nil, nil); wait()
        XCTAssertTrue(m.signedIn)
    }

    /// The bug in 1.0.0: after one cancel iOS never shows its sheet again, and the button did nothing.
    func testTapAfterACancelShowsTheSteps() {
        let a = Account()
        a.answer = { [cancelled] in $0(nil, cancelled) }
        let m = service(a)
        m.authenticate(); wait()
        XCTAssertFalse(m.showSignInHelp, "quiet at launch")
        m.signIn(); wait()
        XCTAssertTrue(m.showSignInHelp)
        m.showSignInHelp = false
        m.signIn(); wait()
        XCTAssertTrue(m.showSignInHelp, "and every time after that")
    }

    func testTapWhileIOSStaysSilentShowsTheSteps() {
        let m = service(Account())
        m.signIn()
        XCTAssertFalse(m.showSignInHelp)
        wait(0.4)
        XCTAssertTrue(m.showSignInHelp)
    }

    func testSheetThatArrivedBeforeAnyWindowIsKeptForTheTap() {
        let a = Account(), sheet = UIViewController()
        a.answer = { $0(sheet, nil) }
        let m = service(a)
        hasWindow = false
        m.authenticate(); wait()
        XCTAssertTrue(shown.isEmpty)
        hasWindow = true
        m.signIn(); wait(0.4)
        XCTAssertEqual(shown, [sheet]); XCTAssertFalse(m.showSignInHelp)
    }

    /// Back from the Settings app: iOS calls the handler again, and the steps go away by themselves.
    func testSigningInThroughSettings() {
        let a = Account()
        a.answer = { [cancelled] in $0(nil, cancelled) }
        let m = service(a)
        m.signIn(); wait()
        XCTAssertTrue(m.showSignInHelp)
        a.isAuthenticated = true
        a.authenticateHandler?(nil, nil); wait()
        XCTAssertTrue(m.signedIn); XCTAssertFalse(m.showSignInHelp); XCTAssertEqual(m.playerName, "Ann")
        // Signed out again in Settings.
        a.isAuthenticated = false
        a.authenticateHandler?(nil, cancelled); wait()
        XCTAssertFalse(m.signedIn)
    }
}
