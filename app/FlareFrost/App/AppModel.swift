// AppModel.swift
// Navigation (a simple stack of routes, landscape menus without a navigation bar) and the
// long-lived services: progress, purchases, Game Center matches and the current game.

import Foundation
import SwiftUI

enum Route: Equatable {
    case home
    case worlds
    case levels(Int)
    case game
    case results(LevelResult)
    case worldUnlocked(Int)
    case onlineHub
    case joinCode
    case quickMatch(Int)
    case lobby
    case report
    case paywall
    case welcomePro
    case skins
    case packs
    case daily
    case profile
    case settings
    case layoutEditor
}

final class AppModel: ObservableObject {
    @Published private(set) var stack: [Route] = [.home]
    @Published var showSplash = true
    @Published private(set) var session: GameSession?
    @Published var consentPrompt = false
    let save = SaveStore.shared
    let store = StoreService(loadNow: !LaunchConfig.isUnitTest)
    let match = MatchService()

    var top: Route { stack.last ?? .home }

    init() {
        match.onStart = { [weak self] levelId, hero, transport, partner in
            guard let self, let level = Catalog.shared.level(levelId) else { return }
            self.startGame(level: level, mode: .online(host: self.match.isHost, local: hero), transport: transport, partner: partner)
        }
        match.onLobby = { [weak self] in self?.openLobby() }
        applyLaunchScreen()
    }

    // MARK: Navigation

    /// A quick double tap must not open the same screen twice.
    func push(_ r: Route) {
        guard stack.last != r else { return }
        withAnimation(.easeOut(duration: 0.2)) { stack.append(r) }
    }
    func pop() {
        withAnimation(.easeOut(duration: 0.2)) {
            if stack.count > 1 { stack.removeLast() }
            if top == .game, session == nil { stack.removeLast() }
        }
    }
    func popToHome() { withAnimation(.easeOut(duration: 0.2)) { stack = [.home] } }
    func replaceTop(_ r: Route) { withAnimation(.easeOut(duration: 0.2)) { if stack.count > 1 { stack.removeLast() }; stack.append(r) } }

    // MARK: Games

    func play(_ level: Level, mode: GameSession.Mode = .solo) {
        startGame(level: level, mode: mode, transport: nil, partner: nil)
    }

    func startGame(level: Level, mode: GameSession.Mode, transport: MatchTransport?, partner: String?) {
        let s = GameSession(level: level, mode: mode, transport: transport, partnerName: partner)
        s.onExit = { [weak self] in self?.endGame() }
        s.onLobbyMessage = { [weak self] m in self?.match.receive(m) }
        session = s
        if top == .game || isResults(top) {
            // Replay / next level: swap the game in place.
            while top == .game || isResults(top) { stack.removeLast() }
        }
        push(.game)
    }

    private func isResults(_ r: Route) -> Bool { if case .results = r { return true }; return false }

    func showResults(_ r: LevelResult) {
        replaceTop(.results(r))
        // A newly opened world gets its own screen after the results.
        let pro = store.isPro
        for w in 2...4 where save.isWorldUnlocked(w, pro: pro) && !save.data.seenWorldUnlock.contains(w) {
            save.update { $0.seenWorldUnlock.insert(w) }
            push(.worldUnlocked(w))
            break
        }
        // Ads: count finished solo levels for the interstitial rule (never the tutorial, a skip or online).
        if let s = session, !s.isOnline, s.mode != .tutorial, r.time > 0 { Ads.shared.noteCompletion() }
        // The ad consent form comes after the tutorial (plan § First launch), then the SDK starts.
        if !save.data.consentAsked { save.update { $0.consentAsked = true } }
        Ads.shared.start()
    }

    /// Leaving the results, maybe after an ad. If a partner connected behind the ad, the lobby is open now and stays:
    /// going on would start a solo level over it or end the match.
    func leaveResults(_ r: LevelResult, ads: Ads = .shared, then next: @escaping () -> Void) {
        ads.showInterstitialIfDue(online: r.partnerName != nil || store.isPro) { [weak self] in
            guard let self, self.isResults(self.top) else { return }
            next()
        }
    }

    func endGame() {
        let wasOnline = session?.isOnline ?? false
        session = nil
        withAnimation(.easeOut(duration: 0.2)) {
            while stack.count > 1 && (top == .game || isResults(top)) { stack.removeLast() }
        }
        // Also after "Keep playing solo", when the match is over but not yet cleared away.
        // Not while a partner found during a solo level is still connecting.
        if wasOnline || (match.transport != nil && !match.connecting) { match.cancel() }
    }

    /// A partner connected: by room code, quick match (maybe while playing solo) or an accepted invite (from any screen).
    private func openLobby() {
        guard top != .lobby else { return }
        session = nil
        withAnimation(.easeOut(duration: 0.2)) { stack = [.home, .onlineHub, .lobby] }
    }

    /// "Play again together": back to the lobby with the same partner.
    func backToLobby() {
        session = nil
        match.hookLobby()
        withAnimation(.easeOut(duration: 0.2)) {
            while stack.count > 1 && (top == .game || isResults(top)) { stack.removeLast() }
            if top != .lobby { stack.append(.lobby) }
        }
    }

    // MARK: First launch and UI test entry points

    func finishSplash() {
        showSplash = false
        guard top != .lobby || LaunchConfig.isUITest else { return }   // an invite was accepted during the splash
        if !save.data.tutorialDone && !LaunchConfig.isUITest, let first = Catalog.shared.level("1-1") {
            play(first, mode: .tutorial)
        }
    }

    private func applyLaunchScreen() {
        if LaunchConfig.isUITest { showSplash = LaunchConfig.screen == "splash" }
        guard let screen = LaunchConfig.screen else { return }
        let level = Catalog.shared.level(LaunchConfig.levelId) ?? Catalog.shared.levels.first
        switch screen {
        case "home", "splash": break
        case "worlds": stack = [.home, .worlds]
        case "levels": stack = [.home, .worlds, .levels(level?.world ?? 2)]
        case "unlocked": stack = [.home, .worldUnlocked(2)]
        case "online": stack = [.home, .onlineHub]
        case "join": stack = [.home, .onlineHub, .joinCode]
        case "quick": stack = [.home, .onlineHub, .quickMatch(2)]
        case "lobby", "lobbyLeft": stack = [.home, .onlineHub, .lobby]
        case "report": stack = [.home, .report]
        case "paywall": stack = [.home, .paywall]
        case "welcomePro": stack = [.home, .welcomePro]
        case "skins": stack = [.home, .skins]
        case "packs": stack = [.home, .packs]
        case "daily": stack = [.home, .daily]
        case "profile": stack = [.home, .profile]
        case "settings": stack = [.home, .settings]
        case "layout": stack = [.home, .settings, .layoutEditor]
        case "tutorial":
            if let l = Catalog.shared.level("1-1") { session = GameSession(level: l, mode: .tutorial); stack = [.home, .game] }
        case "game", "pause", "stuck", "emotes", "disconnected", "duo":
            if let level {
                let duo = ["emotes", "disconnected", "duo"].contains(screen)
                let s = GameSession(level: level, mode: duo ? .online(host: true, local: .flare) : .solo, partnerName: duo ? "Liga" : nil)
                s.onExit = { [weak self] in self?.endGame() }
                session = s
                stack = [.home, .worlds, .levels(level.world), .game]
            }
        case "results", "resultsDuo":
            if let level {
                let duo = screen == "resultsDuo"
                let s = GameSession(level: level, mode: duo ? .online(host: true, local: .flare) : .solo, partnerName: duo ? "Liga" : nil)
                session = s
                stack = [.home, .worlds, .levels(level.world), .game]
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { s.debugFinish() }
            }
        default: break
        }
    }
}
