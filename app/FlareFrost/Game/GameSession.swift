// GameSession.swift
// One play of one level: owns the simulation and the scene, turns controls into hero input,
// handles deaths, restarts, the finish, the tutorial coach marks and the online sync.

import Foundation
import SwiftUI
import SpriteKit
import GameController

/// Live control state written by the touch controls (not published: it changes every frame).
final class ControlState {
    var moveX: CGFloat = 0
    var jumpHeld = false
    var jumpQueued = false
    var powerQueued = false
}

struct LevelResult: Equatable {
    let levelId: String
    let levelName: String
    let time: Double
    let par: Int
    let gemsFlare: Int
    let gemsFrost: Int
    let gemsTotal: Int
    let stars: Int
    let starFlags: [Bool]       // finished, all gems, under par
    let coins: Int
    let newBest: Bool
    let partnerName: String?
    let nextLevelId: String?
}

enum CoachStep: Int, CaseIterable {
    case move, jump, swap, freeze, cross, melt, doors
    /// The move step names the hero being played, so it is right after a swap (R2-5).
    func text(for hero: Hero) -> String {
        switch self {
        case .move: return "Drag anywhere on the left side to move \(hero.displayName)."
        case .jump: return "Tap Jump. Hold it to jump higher."
        case .swap: return "Tap the portrait at the top right to swap to Frost."
        case .freeze: return "Walk Frost to the water and tap Freeze."
        case .cross: return "Swap back to Flare and cross before the ice melts."
        case .melt: return "Walk Flare to the ice wall and tap Heat pulse."
        case .doors: return "Bring each hero to their own door."
        }
    }
}

final class GameSession: ObservableObject {
    enum Mode: Equatable {
        case solo
        case tutorial
        case daily
        case online(host: Bool, local: Hero)
    }
    enum Phase: Equatable { case playing, paused, dying, complete, stuck, partnerLost }

    let level: Level
    @Published private(set) var mode: Mode
    @Published var phase: Phase = .playing
    @Published private(set) var activeHero: Hero = .flare
    @Published private(set) var clock: Double = 0
    @Published private(set) var gems = (flare: 0, frost: 0, flareTotal: 0, frostTotal: 0)
    @Published private(set) var cooldown: Double = 0
    @Published private(set) var coach: CoachStep?
    @Published private(set) var result: LevelResult?
    @Published private(set) var bubbles: [Hero: String] = [:]
    @Published var disconnectSeconds = 30
    @Published private(set) var hintIndex = 0
    @Published private(set) var connectionBars = 4
    let partnerName: String?
    /// Solo companion: the hero the game plays (nil = swap mode or online).
    let buddyHero: Hero?
    @Published private(set) var buddyStatus: CompanionBrain.Status = .following
    private(set) var brain: CompanionBrain?
    /// Recording only (-autoplay): a second brain plays the player's hero.
    private var autoBrain: CompanionBrain?
    private let lineBook = LineBook.shared.copy()

    /// Tall levels: the last stage entrance both heroes reached, with everything as it was then.
    private var checkpoint: (index: Int, world: WorldSnapshot, done: Set<String>)?
    private var triesHere = 0
    var hasCheckpoint: Bool { checkpoint != nil }

    private(set) var world: GameWorld
    let scene: GameScene
    let controls = ControlState()
    private var transport: MatchTransport?
    private var tick: UInt32 = 0
    private var sendAccumulator = 0.0
    private var snapshotAccumulator = 0.0
    private var remoteTarget: HeroState?
    private var lastRemoteAt = Date()
    private var disconnectTimer: Timer?
    private var lastPublish = 0.0
    private var coachStart: CGPoint = .zero
    private var coachDone: Set<CoachStep> = []
    private var reliableSnapshotAccumulator = 0.0
    private var lastSnapshotTime = -1.0
    private var padPrevious = (jump: false, power: false, swap: false, pause: false)
    private let store = SaveStore.shared
    var onExit: (() -> Void)?
    /// Lobby messages that arrive while we are still on the results screen go to the match service.
    var onLobbyMessage: ((NetMessage) -> Void)?
    /// The clock of the run before the last restart: a late snapshot from it is recognised by its time.
    private var oldRunTime = 0.0
    /// We restarted first, and what the partner sends is still about the old run (until they are back at their start).
    private var awaitingPartner = false
    private var restartTick: UInt32 = 0
    private var partnerSpawn = CGPoint.zero
    private var lastRemoteTick: UInt32 = 0
    private var lastReliableSnapshot: WorldSnapshot?
    private var partnerPaused = false
    /// The day this level belongs to: finished after midnight, it is still that day's challenge.
    var dailyKey = DailyKey.today

    var isSolo: Bool { if case .online = mode { return false }; return true }
    var isOnline: Bool { !isSolo }
    var isHost: Bool { if case .online(let host, _) = mode { return host }; return true }
    var localHero: Hero { if case .online(_, let h) = mode { return h }; return activeHero }
    var isSimulating: Bool { phase == .playing || phase == .dying || (isOnline && phase != .complete && phase != .partnerLost) }
    var reducedMotion: Bool { store.settings.reducedMotion }
    var lessShake: Bool { store.settings.lessShake }
    var failedTries: Int { store.data.failedTries[level.id] ?? 0 }

    init(level: Level, mode: Mode, transport: MatchTransport? = nil, partnerName: String? = nil) {
        self.level = level
        self.mode = mode
        self.transport = transport
        self.partnerName = partnerName
        // Companion mode: solo and daily play on levels that have a buddy script for the other hero
        // (prototype: 1-1, 1-3, 2-4). The tutorial keeps swap mode for now.
        let settings = SaveStore.shared.settings
        let player = settings.soloHero
        if mode == .solo || mode == .daily, !(level.companion?.jobs(for: player.other).isEmpty ?? true) {
            buddyHero = player.other
        } else {
            buddyHero = nil
        }
        let w = GameWorld(level: level)
        world = w
        scene = GameScene(world: w)
        if let buddy = buddyHero { activeHero = buddy.other }
        scene.session = self
        scene.load(w)          // rebuild now that the scene can read the equipped skins
        configureWorld()
        if mode == .tutorial { coach = .move }
        if LaunchConfig.screen == "stuck" { store.update { $0.failedTries[level.id] = AdRules.skipOfferAfterFailedTries } }
        if case .online(_, let h) = mode { activeHero = h }
        hookTransport()
        makeBrain()
        if LaunchConfig.autoplay, let buddy = buddyHero {
            let a = CompanionBrain(buddy: buddy.other, script: level.companion, lines: LineBook.shared.copy())
            a.levelStarted(time: world.time)
            autoBrain = a
        }
        publish(force: true)
    }

    var isCompanion: Bool { buddyHero != nil }

    private func makeBrain() {
        guard let buddy = buddyHero else { brain = nil; return }
        lineBook.chatter = store.settings.chatter
        let b = CompanionBrain(buddy: buddy, script: level.companion, lines: lineBook)
        b.onSay = { [weak self] text in self?.show(bubble: text, for: buddy, seconds: LineBook.duration(for: text)) }
        b.onTeleport = { [weak self] from, to in self?.scene.poof(at: from, hero: buddy); self?.scene.poof(at: to, hero: buddy) }
        brain = b
        b.levelStarted(time: world.time)
    }

    /// Tap on the buddy chip: a wave and an idle line (not a command).
    func pokeBuddy() {
        guard let buddy = buddyHero else { return }
        if let l = lineBook.pick("\(buddy.rawValue).idle", now: world.time + 1000, kind: .idle) { show(bubble: l, for: buddy, seconds: LineBook.duration(for: l)) }
    }

    func skin(for hero: Hero) -> Skin { store.equippedSkin(for: hero) }
    func bubble(for hero: Hero) -> String? { bubbles[hero] ?? (partnerPaused && isOnline && hero == localHero.other ? "Paused" : nil) }

    private func configureWorld() {
        world.assist = store.settings.assistMode
        if case .online(let host, let local) = mode {
            world.authority = host
            world.setRemote(local.other, remote: true)
        }
        if let b = world.heroes[activeHero] { coachStart = b.pos }
    }

    // MARK: Fixed step (called by the scene, 60 Hz)

    func fixedStep(_ dt: Double) {
        readController()
        var inputs: [Hero: HeroInput] = [:]
        let controlled = isOnline ? localHero : activeHero
        if phase == .playing {
            var input = HeroInput()
            input.moveX = controls.moveX
            input.jumpHeld = controls.jumpHeld
            input.jumpPressed = controls.jumpQueued
            input.powerPressed = controls.powerQueued
            inputs[controlled] = input
            if let autoBrain { inputs[controlled] = autoBrain.tick(world: world) }
            if let brain, let buddy = buddyHero { inputs[buddy] = brain.tick(world: world) }
        }
        controls.jumpQueued = false
        controls.powerQueued = false

        if isOnline, let t = remoteTarget, let b = world.heroes[localHero.other] {
            // Smooth the partner toward their latest reported state (about 100 ms of easing).
            let k: CGFloat = 0.35
            b.pos.x += (CGFloat(t.x) - b.pos.x) * k
            b.pos.y += (CGFloat(t.y) - b.pos.y) * k
            b.vel = CGVector(dx: CGFloat(t.velocityX), dy: CGFloat(t.velocityY))
            b.facingRight = t.facingRight
            b.onGround = t.animation & 1 == 1
        }

        world.step(dt, inputs: inputs)
        tick &+= 1
        handle(world.events)
        updateCheckpoint()
        if isOnline { sendNet(dt) }
        publish(force: false)
    }

    private func handle(_ events: [GameEvent]) {
        let s = store.settings
        for e in events {
            brain?.note(e, time: world.time)
            autoBrain?.note(e, time: world.time)
            if case .died(let h) = e, h == buddyHero, let brain {
                // The buddy never makes you fail: it pops back next to you (spec §4.5).
                scene.deathEffect(h)
                brain.revive(world, world.time)
                continue
            }
            switch e {
            case .jumped(let h):
                if s.haptics { HapticsPlayer.light() }
                if h == activeHero { complete(.jump) }
            case .landed:
                if s.haptics { HapticsPlayer.soft() }
            case .died(let h):
                scene.deathEffect(h)
                if let brain, let t = world.heroTile(h) {
                    brain.playerDied(x: t.x, time: world.time)
                    let many = store.data.failedTries[level.id, default: 0] >= 2
                    if let buddy = buddyHero, let l = lineBook.pick("\(buddy.rawValue).\(many ? "playerDeathMany" : "playerDeath")", now: world.time, kind: .reaction) {
                        show(bubble: l, for: buddy, seconds: LineBook.duration(for: l))
                    }
                }
                if s.haptics { HapticsPlayer.death() }
                // A hero who also dies while the level is already restarting is no news: it would restart the partner's new run.
                if isOnline, h == localHero, phase == .playing || phase == .paused { send(.death(hero: h, tick: tick)) }
                die()
            case .power(let h, let hit):
                scene.powerEffect(h, hit: hit)
                if isOnline && h == localHero, let b = world.heroes[h] { send(.powerUsed(hero: h, x: Float(b.pos.x), y: Float(b.pos.y), tick: tick)) }
                if hit && s.haptics { HapticsPlayer.medium() }
                if hit && h == .frost { complete(.freeze) }
                if hit && h == .flare { complete(.melt) }
            case .plate, .lever, .gate:
                if s.haptics { HapticsPlayer.click() }
            case .gem:
                if s.haptics { HapticsPlayer.light() }
            case .atDoor(_, let at):
                if at && s.haptics { HapticsPlayer.door() }
            case .completed:
                finish(time: world.time)
            case .blockReset(let from, let to):
                scene.blockPoof(from: from, to: to)
                if s.haptics { HapticsPlayer.soft() }
            }
        }
        if coach != nil, let b = world.heroes[activeHero], abs(b.pos.x - coachStart.x) > 48 { complete(.move) }
        if coach != nil, world.isFrozen(10, 10) || coachDone.contains(.freeze), let b = world.heroes[.flare], b.pos.x > 13.2 * world.ts { complete(.cross) }
    }

    /// Tutorial steps can be done in any order; the banner shows the first one not done yet.
    private func complete(_ step: CoachStep) {
        guard coach != nil, !coachDone.contains(step) else { return }
        coachDone.insert(step)
        coach = CoachStep.allCases.first { !coachDone.contains($0) }
    }

    var isTutorial: Bool { mode == .tutorial }

    private func publish(force: Bool) {
        let now = world.time
        guard force || now - lastPublish > 0.1 else { return }
        lastPublish = now
        clock = world.time
        if let brain, brain.status != buddyStatus { buddyStatus = brain.status }
        let g = world.gemsCollected
        gems = (g.flare, g.frost, g.flareTotal, g.frostTotal)
        if let b = world.heroes[isOnline ? localHero : activeHero] {
            let total = activeHeroCooldownTotal(isOnline ? localHero : activeHero)
            cooldown = total > 0 ? b.cooldown / total : 0
        }
        if isOnline {
            let gap = Date().timeIntervalSince(lastRemoteAt)
            connectionBars = gap < 0.15 ? 4 : gap < 0.4 ? 3 : gap < 1 ? 2 : 1
        }
    }

    private func activeHeroCooldownTotal(_ h: Hero) -> Double { h == .frost ? Powers.freezeCooldown : Powers.heatPulseCooldown }

    // MARK: Player actions

    func swap() {
        guard isSolo, !isCompanion, phase == .playing else { return }
        activeHero = activeHero.other
        controls.moveX = 0
        if store.settings.haptics { HapticsPlayer.light() }
        complete(.swap)
    }

    func pause() {
        guard phase == .playing else { return }
        phase = .paused
        if isOnline { send(.paused(true)) }
    }

    func resume() {
        guard phase == .paused || phase == .stuck else { return }
        phase = .playing
        if isOnline { send(.paused(false)) }
    }

    private func updateCheckpoint() {
        guard isSolo, phase == .playing, !world.completed, let list = level.checkpoints else { return }
        let next = (checkpoint?.index ?? -1) + 1
        guard next < list.count, Hero.allCases.allSatisfy({ h in
            guard let b = world.heroes[h], b.alive, b.onGround, let t = world.heroTile(h) else { return false }
            return t.y <= list[next].row
        }) else { return }
        checkpoint = (next, world.snapshot(), brain?.doneJobs ?? [])
        triesHere = 0
        scene.checkpointEffect(at: activeHero)
        if store.settings.haptics { HapticsPlayer.medium() }
    }

    /// `partnerFirst`: the partner's death or restart caused this one, so they are in the new run before us.
    func restart(sendToPartner: Bool = true, partnerFirst: Bool = false) {
        oldRunTime = world.time < 3 ? max(oldRunTime, world.time) : world.time
        let w = GameWorld(level: level)
        if let c = checkpoint, let spots = level.checkpoints, isSolo {
            w.apply(c.world)
            w.time = world.time          // the clock keeps running
            for h in Hero.allCases {
                let s = spots[c.index].spot(for: h)
                w.heroes[h]?.pos = CGPoint(x: (CGFloat(s.x) + 0.5) * w.ts, y: CGFloat(w.rows - 1 - s.y) * w.ts)
            }
        }
        world = w
        configureWorld()
        scene.load(w)
        bubbles = [:]
        phase = .playing
        let oldBrain = brain
        makeBrain()
        if let oldBrain, let brain { brain.carryOver(from: oldBrain) }
        if let c = checkpoint { brain?.resume(done: c.done) }
        if mode == .tutorial { coachDone = []; coach = .move; coachStart = w.heroes[activeHero]?.pos ?? .zero }
        lastSnapshotTime = -1
        remoteTarget = nil
        awaitingPartner = isOnline && !partnerFirst
        restartTick = tick
        partnerSpawn = w.heroes[localHero.other]?.pos ?? .zero
        if isOnline && sendToPartner { send(.restart) }
        publish(force: true)
    }

    func useHint() -> String? {
        guard let hints = level.hints, !hints.isEmpty else { return nil }
        // Tall levels have one hint per stage.
        if level.isTall { return hints[min(checkpoint?.index ?? 0, hints.count - 1)] }
        let h = hints[min(hintIndex, hints.count - 1)]
        hintIndex = min(hintIndex + 1, hints.count - 1)
        return h
    }

    func skipLevel() {
        // Build 1: skipping is free (the plan puts it behind a rewarded ad).
        store.update { $0.records[level.id, default: LevelRecord()].completed = true }
        result = LevelResult(levelId: level.id, levelName: level.name, time: 0, par: level.parSeconds, gemsFlare: 0, gemsFrost: 0,
                             gemsTotal: level.gems.count, stars: 0, starFlags: [false, false, false], coins: 0, newBest: false,
                             partnerName: nil, nextLevelId: Catalog.shared.next(after: level.id)?.id)
        phase = .complete
    }

    func sendEmote(_ e: Emote) {
        show(bubble: EmoteText.text(e), for: localHero)
        send(.emote(e))
    }

    func ping(atWorld p: CGPoint) {
        scene.pingMarker(at: p)
        send(.ping(x: Float(p.x), y: Float(p.y)))
    }

    private func show(bubble text: String, for hero: Hero, seconds: Double = 2.5) {
        bubbles[hero] = text
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { [weak self] in
            if self?.bubbles[hero] == text { self?.bubbles[hero] = nil }
        }
    }

    // MARK: Death and finish

    private func die(partnerFirst: Bool = false) {
        // Online the level runs on behind the pause menu, so a death there counts too (or the two phones drift apart).
        let behindPause = isOnline && phase == .paused
        guard phase == .playing || behindPause else { return }
        phase = .dying
        store.noteDeath(level: level.id)
        triesHere += 1
        DispatchQueue.main.asyncAfter(deadline: .now() + Physics.deathRestartDelay) { [weak self] in
            guard let self, self.phase == .dying else { return }
            self.restart(sendToPartner: false, partnerFirst: partnerFirst)
            if behindPause { self.phase = .paused }
            // Tall levels count tries per checkpoint and offer help once each time.
            let stuck = self.level.isTall ? self.triesHere == AdRules.skipOfferAfterFailedTries : self.failedTries >= AdRules.skipOfferAfterFailedTries
            if self.isSolo && stuck && self.mode != .tutorial {
                self.phase = .stuck
            }
        }
    }

    private func finish(time: Double) {
        guard phase != .complete else { return }
        let g = world.gemsCollected
        let allGems = g.flare == g.flareTotal && g.frost == g.frostTotal
        let saved = store.finish(level: level, time: time, allGems: allGems, assist: world.assist)
        if mode == .daily {
            let key = dailyKey
            store.update { d in
                if d.dailyBest[key].map({ time < $0 }) ?? true { d.dailyBest[key] = time }
            }
        }
        if mode == .tutorial { store.update { $0.tutorialDone = true } }
        if isOnline {
            let partner = partnerName ?? "Partner"
            store.update { $0.onlineGames += 1; $0.onlineWins += 1; $0.partners.insert(partner) }
        }
        let flags = [true, allGems, !world.assist && time <= Double(level.parSeconds)]
        result = LevelResult(levelId: level.id, levelName: level.name, time: time, par: level.parSeconds,
                             gemsFlare: g.flare, gemsFrost: g.frost, gemsTotal: g.flareTotal + g.frostTotal,
                             stars: saved.stars, starFlags: flags, coins: saved.coins, newBest: saved.newBest,
                             partnerName: isOnline ? partnerName : nil, nextLevelId: Catalog.shared.next(after: level.id)?.id)
        phase = .complete
        coach = nil
        if isOnline && isHost {
            send(.worldSnapshotReliable(world.snapshot()))   // so both phones count the same gems
            send(.levelComplete(timeSeconds: time, gems: g.flare + g.frost))
        }
        if store.settings.haptics { HapticsPlayer.success() }
    }

    /// Test hook: finish the level now (UI tests use it for the results screen).
    func debugFinish() {
        finish(time: Double(level.parSeconds) * 0.8)
    }

    /// Unit tests: the level ends now, with the clock as it is.
    func debugFinishNow() { finish(time: world.time) }

    // MARK: Game controller

    private var padMoving = false

    private func readController() {
        guard let pad = GCController.current?.extendedGamepad else { return }
        let x = CGFloat(pad.leftThumbstick.xAxis.value)
        let d = CGFloat(pad.dpad.xAxis.value)
        let move: CGFloat = abs(x) > 0.2 ? x : (abs(d) > 0.2 ? d : 0)
        if move != 0 { controls.moveX = move; padMoving = true } else if padMoving { controls.moveX = 0; padMoving = false }
        let jump = pad.buttonA.isPressed
        if jump && !padPrevious.jump { controls.jumpQueued = true; controls.jumpHeld = true }
        if !jump && padPrevious.jump { controls.jumpHeld = false }
        let power = pad.buttonX.isPressed || pad.buttonB.isPressed
        if power && !padPrevious.power { controls.powerQueued = true }
        let swapBtn = pad.buttonY.isPressed || pad.rightShoulder.isPressed
        if swapBtn && !padPrevious.swap { swap() }
        let pauseBtn = pad.buttonMenu.isPressed
        if pauseBtn && !padPrevious.pause { pause() }
        padPrevious = (jump, power, swapBtn, pauseBtn)
    }

    // MARK: Online

    private func hookTransport() {
        transport?.onMessage = { [weak self] m in self?.receive(m) }
        transport?.onDisconnect = { [weak self] in self?.partnerLost() }
    }

    private func send(_ m: NetMessage) {
        guard let transport else { return }
        try? transport.send(m)
    }

    private func sendNet(_ dt: Double) {
        // This run is over. Sent on, its last moments would arrive in the partner's new run (1.0.0 then shuts out the new one).
        guard phase != .dying else { return }
        sendAccumulator += dt
        snapshotAccumulator += dt
        if sendAccumulator >= 1 / NetRates.heroStatePerSecond, let b = world.heroes[localHero] {
            sendAccumulator = 0
            send(.heroState(HeroState(hero: localHero, x: Float(b.pos.x), y: Float(b.pos.y), velocityX: Float(b.vel.dx), velocityY: Float(b.vel.dy),
                                      facingRight: b.facingRight, animation: b.onGround ? 1 : 0, tick: tick)))
        }
        reliableSnapshotAccumulator += dt
        if isHost && snapshotAccumulator >= NetRates.snapshotInterval {
            snapshotAccumulator = 0
            // Unreliable 15x/s (a lost one is replaced by the next); a reliable copy every 2 s fixes any drift.
            if reliableSnapshotAccumulator >= NetRates.reliableSnapshotInterval {
                reliableSnapshotAccumulator = 0
                send(.worldSnapshotReliable(world.snapshot()))
            } else {
                send(.worldSnapshot(world.snapshot()))
            }
        }
    }

    private func receive(_ m: NetMessage) {
        lastRemoteAt = Date()
        switch m {
        case .heroState(let s):
            if s.hero == localHero.other && isCurrent(s) { lastRemoteTick = s.tick; remoteTarget = s }
        case .worldSnapshot(let s), .worldSnapshotReliable(let s):
            if case .worldSnapshotReliable = m { lastReliableSnapshot = s }
            if !isHost && isCurrent(s) { lastSnapshotTime = s.time; world.apply(s) }
        case .powerUsed(let h, let x, let y, _):
            if partnerInOldRun { break }
            if isHost && h == localHero.other {
                // From where the partner stood: here they are drawn a little behind, and could miss the wall they melted.
                world.heroes[h]?.pos = CGPoint(x: CGFloat(x), y: CGFloat(y))
                _ = world.usePower(h); scene.powerEffect(h, hit: true)
            }
            else if !isHost { scene.powerEffect(h, hit: true) }
        case .death(let h, _):
            if partnerInOldRun { break }   // they died in the run we have already restarted
            scene.deathEffect(h)
            die(partnerFirst: true)
        case .restart:
            guard phase != .complete, phase != .partnerLost else { return }
            partnerPaused = false   // they restarted from their pause menu
            let paused = phase == .paused
            restart(sendToPartner: false, partnerFirst: true)
            if paused { phase = .paused }
        case .levelComplete(let t, _):
            guard !isHost else { break }
            // The host's last word on the gems, even if we had just restarted and held it for an old one.
            if let s = lastReliableSnapshot, abs(s.time - t) < 0.01 { world.apply(s) }
            finish(time: t)
        case .emote(let e):
            show(bubble: EmoteText.text(e), for: localHero.other)
            if store.settings.haptics { HapticsPlayer.light() }
        case .ping(let x, let y):
            scene.pingMarker(at: CGPoint(x: CGFloat(x), y: CGFloat(y)))
        case .paused(let on):
            partnerPaused = on
        case .leave:
            if phase == .complete { onLobbyMessage?(m) } else { partnerLost() }
        case .hello, .lobby, .ready:
            if phase == .complete { onLobbyMessage?(m) }
        case .startLevel, .worldEvent:
            break
        }
    }

    private var partnerInOldRun: Bool { awaitingPartner && tick &- restartTick < 90 }

    /// Is this where the partner is now? Not if a newer state came first, and not if they have yet to restart: their old
    /// place would pull levers and collect gems in our new run.
    private func isCurrent(_ s: HeroState) -> Bool {
        if s.tick < lastRemoteTick && lastRemoteTick - s.tick < 120 { return false }
        if hypot(CGFloat(s.x) - partnerSpawn.x, CGFloat(s.y) - partnerSpawn.y) < 2 * world.ts { awaitingPartner = false }
        return !partnerInOldRun
    }

    /// Guest: is this snapshot from the run we are in? Late ones are dropped, and after a restart the old run's last ones:
    /// their clock is far ahead, and what had melted there would stay melted here.
    private func isCurrent(_ s: WorldSnapshot) -> Bool {
        if world.time < 3 && s.time > world.time + 1 && oldRunTime > 0 && s.time > oldRunTime - 3 { return false }
        return s.time > lastSnapshotTime || s.time < lastSnapshotTime - 1   // far back: the host has restarted
    }

    private func partnerLost() {
        if isOnline, phase == .complete { onLobbyMessage?(.leave) }
        guard isOnline, phase != .complete, phase != .partnerLost else { return }
        phase = .partnerLost
        disconnectSeconds = Int(NetRates.disconnectWait)
        disconnectTimer?.invalidate()
        disconnectTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] t in
            guard let self else { t.invalidate(); return }
            if self.phase != .partnerLost { t.invalidate(); return }
            self.disconnectSeconds -= 1
            if self.disconnectSeconds <= 0 { t.invalidate() }
        }
    }

    /// After a partner leaves: keep playing from the same point, alone, with swap.
    func continueSolo() {
        disconnectTimer?.invalidate()
        transport?.disconnect()
        transport = nil
        let local = localHero
        mode = .solo
        world.authority = true
        world.setRemote(local.other, remote: false)
        activeHero = local
        phase = .playing
        // The partner left during a death: nobody else will restart the level.
        if world.heroes.values.contains(where: { !$0.alive }) { restart(sendToPartner: false) }
    }

    func leave() {
        disconnectTimer?.invalidate()
        if isOnline { send(.leave) }
        transport?.disconnect()
        transport = nil
        onExit?()
    }
}

enum DailyKey {
    static var today: String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: Date())
    }
}

enum EmoteText {
    static func text(_ e: Emote) -> String {
        switch e {
        case .nice: return "Nice!"
        case .wait: return "Wait"
        case .yourTurn: return "Your turn"
        case .oops: return "Oops"
        case .go: return "Go!"
        case .thanks: return "Thanks"
        case .gg: return "GG"
        case .hurry: return "Hurry!"
        }
    }
    static func symbol(_ e: Emote) -> String {
        switch e {
        case .nice: return "hand.thumbsup.fill"
        case .wait: return "hand.raised.fill"
        case .yourTurn: return "arrow.right.circle.fill"
        case .oops: return "exclamationmark.bubble.fill"
        case .go: return "flag.checkered"
        case .thanks: return "heart.fill"
        case .gg: return "star.fill"
        case .hurry: return "timer"
        }
    }
}
