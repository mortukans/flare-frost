// MatchService.swift
// Game Center sign-in and the three ways to start an online match (no server of our own):
//  • Invite a friend: Apple's matchmaker sheet (Game Center friends, iMessage).
//  • Room code: both phones search with GKMatchRequest.playerGroup made from the 6-letter code.
//    The phone that made the code is the host.
//  • Quick match: automatch in a group per world, so players are paired by unlocked world.
// After connecting, the lobby runs over the same messages as the game (NetMessage).

import Foundation
import GameKit
import UIKit

/// Game Center's local player, as much of it as signing in needs. Tests use a stand-in.
protocol GameCenterAccount: AnyObject {
    var isAuthenticated: Bool { get }
    var displayName: String { get }
    var authenticateHandler: ((UIViewController?, Error?) -> Void)? { get set }
}
extension GKLocalPlayer: GameCenterAccount {}

final class MatchService: NSObject, ObservableObject {
    enum Status: Equatable {
        case idle
        case searching(String)
        case lobby
        case failed(String)
    }

    @Published private(set) var authenticated = false
    /// Game Center display name; "Player" when not signed in. The only source for the name on every screen.
    @Published private(set) var playerName = LaunchConfig.isUITest ? "Sam" : "Player"
    @Published private(set) var status: Status = .idle
    @Published private(set) var roomCode: String?
    @Published private(set) var partnerName = LaunchConfig.isUITest ? "Liga" : "Partner"
    @Published private(set) var isHost = false
    @Published var lobbyLevelId = "1-1"
    @Published var hostHero: Hero = .flare
    @Published private(set) var hostReady = false
    @Published private(set) var guestReady = false
    @Published private(set) var searchStarted: Date?
    @Published var authError: String?
    /// Steps for signing in through Settings, shown when iOS won't show its own sheet again.
    @Published var showSignInHelp = false
    private var signInSheet: UIViewController?
    private var signInRequested = false
    private var signInTap = 0
    private let account: GameCenterAccount
    private let presentSheet: (UIViewController) -> Bool
    /// How long a tap on "Sign in" waits for iOS before showing our own steps.
    private let answerWait: TimeInterval

    private(set) var transport: MatchTransport?
    private var searchId = 0
    private var quickMatching = false
    /// The partner left while we were still on the results screen.
    private var partnerGone = false
    /// Guest: the host has shown itself (it sends the lobby as soon as we are connected).
    private var hostHeard = false
    private var tookOver = false
    var hostWait: TimeInterval = 4
    /// A match was found and the other phone is still connecting to it.
    var connecting: Bool { if case .searching = status { return transport != nil }; return false }
    /// Both phones are connected: the app shows the lobby, wherever the player is.
    var onLobby: (() -> Void)?
    /// Called when the host starts the level: (levelId, local hero, transport, partner name).
    var onStart: ((String, Hero, MatchTransport, String) -> Void)?
    /// Called when the partner leaves the lobby.
    var onPartnerLeft: (() -> Void)?

    var localHero: Hero { isHost ? hostHero : hostHero.other }

    init(account: GameCenterAccount = GKLocalPlayer.local, answerWait: TimeInterval = 2.5, presentSheet: @escaping (UIViewController) -> Bool = { MatchService.present($0) }) {
        self.account = account
        self.answerWait = answerWait
        self.presentSheet = presentSheet
        super.init()
        // Screenshot state for the lobby: you host a room, your partner is ready.
        if LaunchConfig.screen == "lobby" { isHost = true; roomCode = "KX7Q2M"; status = .lobby; guestReady = true }
        // … and one whose partner has just left.
        if LaunchConfig.screen == "lobbyLeft" { isHost = true; roomCode = "KX7Q2M"; partnerLeft() }
    }
    var bothReady: Bool { hostReady && guestReady }

    // MARK: Game Center

    /// Signed in, as the screens see it. UI tests count as signed in unless they ask for the signed-out state.
    var signedIn: Bool { authenticated || (LaunchConfig.isUITest && !LaunchConfig.isSignedOutTest) }

    /// Quiet sign-in at launch. iOS hands over its sign-in sheet at most once; after a cancel it only reports an error.
    func authenticate() {
        guard !LaunchConfig.isUITest else { return }
        account.authenticateHandler = { [weak self] vc, error in
            DispatchQueue.main.async { self?.handleAuth(vc, error) }
        }
    }

    /// The player tapped "Sign in": always ends in something visible, either Apple's sheet or our steps for Settings.
    func signIn() {
        guard !signedIn else { return }
        if LaunchConfig.isUITest { showSignInHelp = true; return }
        if account.isAuthenticated { handleAuth(nil, nil); return }
        if presentSignInSheet() { return }
        signInTap += 1
        let tap = signInTap
        signInRequested = true
        authenticate()
        // iOS may also stay silent, so don't wait for an answer forever.
        DispatchQueue.main.asyncAfter(deadline: .now() + answerWait) { [weak self] in
            guard let self, self.signInRequested, self.signInTap == tap else { return }
            self.signInRequested = false
            if !self.authenticated { self.showSignInHelp = true }
        }
    }

    private func handleAuth(_ vc: UIViewController?, _ error: Error?) {
        signInSheet = vc
        authenticated = account.isAuthenticated
        if authenticated {
            signInRequested = false
            showSignInHelp = false
            playerName = account.displayName
            (account as? GKLocalPlayer)?.register(self)
            authError = nil
        } else if vc != nil {
            if presentSignInSheet() { signInRequested = false }
        } else {
            authError = error?.localizedDescription
            if signInRequested {
                signInRequested = false
                showSignInHelp = true
            }
        }
    }

    /// Shows Apple's sheet if we hold one. Kept for the next tap if there was no window to show it in yet.
    private func presentSignInSheet() -> Bool {
        guard let vc = signInSheet else { return false }
        if vc.presentingViewController != nil { return true }
        return presentSheet(vc)
    }

    func openSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
    }

    func openGameCenterSettings() {
        if let url = URL(string: "gamecenter:") ?? URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }

    // MARK: Start a match

    func createRoom() -> String {
        let code = RoomCode.random()
        roomCode = code
        isHost = true
        search(request: RoomCode.matchRequest(for: code), label: "Waiting for your friend to join \(code)")
        return code
    }

    func join(code: String) {
        roomCode = code.uppercased()
        isHost = false
        search(request: RoomCode.matchRequest(for: code), label: "Joining room \(code.uppercased())")
    }

    func quickMatch(world: Int) {
        roomCode = nil
        let request = GKMatchRequest()
        request.minPlayers = 2
        request.maxPlayers = 2
        request.playerGroup = 90_000 + world
        isHost = false
        search(request: request, label: "Looking for a partner in World \(world)", quick: true)
    }

    func inviteFriend() {
        guard authenticated else { status = .failed("Sign in to Game Center to invite a friend."); return }
        let request = GKMatchRequest()
        request.minPlayers = 2
        request.maxPlayers = 2
        request.inviteMessage = "Play Flare & Frost with me!"
        guard let vc = GKMatchmakerViewController(matchRequest: request) else { return }
        vc.matchmakerDelegate = self
        roomCode = nil
        MatchService.present(vc)
    }

    private func search(request: GKMatchRequest, label: String, quick: Bool = false) {
        guard authenticated else {
            status = .failed("Sign in to Game Center first: Settings › Game Center.")
            return
        }
        status = .searching(label)
        searchStarted = Date()
        searchId += 1
        let id = searchId
        GKMatchmaker.shared().findMatch(for: request) { [weak self] match, error in
            // Listen from the first moment, so no message is missed on the way to the main thread.
            let transport = match.map { GameKitTransport(match: $0) }
            DispatchQueue.main.async {
                guard let self, self.searchId == id else { transport?.disconnect(); return }   // cancelled meanwhile
                if let transport { self.connected(transport, myId: GKLocalPlayer.local.gamePlayerID, quick: quick) }
                else if let error, (error as NSError).code != GKError.cancelled.rawValue { self.status = .failed(error.localizedDescription) }
            }
        }
    }

    func cancel() {
        searchId += 1
        GKMatchmaker.shared().cancel()
        transport?.disconnect()
        transport = nil
        partnerGone = false
        status = .idle
        roomCode = nil
        searchStarted = nil
        hostReady = false
        guestReady = false
    }

    /// A match was found. The lobby opens once the other phone is really there (at once, or a moment later).
    func connected(_ t: MatchTransport, myId: String, quick: Bool = false) {
        if let old = transport, old !== t { old.disconnect() }
        transport = t
        searchId += 1            // a search still running (an invite was accepted meanwhile) no longer counts
        quickMatching = quick
        partnerGone = false
        t.onDisconnect = { [weak self] in
            self?.status = .failed("The connection failed. Please try again.")
        }
        if t.partner != nil { partnerJoined(t, myId: myId); return }
        t.onConnect = { [weak self, weak t] in
            guard let self, let t, self.transport === t, t.partner != nil else { return }
            self.partnerJoined(t, myId: myId)
        }
        status = .searching("Connecting to your partner")
        // A first message also means they are here (then the lobby takes over the messages).
        t.onMessage = { [weak self, weak t] m in t?.onConnect?(); if self?.status == .lobby { self?.receive(m) } }
    }

    private func partnerJoined(_ t: MatchTransport, myId: String) {
        guard let partner = t.partner else { return }
        t.onConnect = nil
        partnerName = partner.name
        if quickMatching && SaveStore.shared.data.blockedPlayers.contains(partner.name) {
            cancel()
            status = .failed("The only player waiting is someone you blocked. Please try again later.")
            return
        }
        // Invite or quick match: the lower player id hosts, so both phones agree without talking.
        if roomCode == nil { isHost = myId < partner.id }
        hostReady = false
        guestReady = false
        searchStarted = nil
        hostHeard = false
        tookOver = false
        hookLobby()
        try? t.send(.hello(protocolVersion: netProtocolVersion, playerName: playerName, skinId: SaveStore.shared.equippedSkin(for: .flare).id, unlockedWorld: 1))
        onLobby?()
        guard !isHost, roomCode == nil else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + hostWait) { [weak self, weak t] in
            guard let self, let t, self.transport === t, self.status == .lobby else { return }
            self.takeOverIfNobodyHosts()
        }
    }

    /// 1.0.0 makes itself the guest when its match arrives before we are connected. Then both wait for a host: we become it.
    private func takeOverIfNobodyHosts() {
        guard !isHost, !hostHeard, roomCode == nil else { return }
        tookOver = true
        isHost = true
        hostReady = false
        guestReady = false
        sendLobby()
    }

    /// The lobby owns the transport until the level starts (and again after "Play again together").
    /// The ready flags are cleared when a level starts, not here: the partner may be back in the lobby first.
    func hookLobby() {
        transport?.onMessage = { [weak self] m in self?.receive(m) }
        transport?.onDisconnect = { [weak self] in self?.partnerLeft() }
        if transport == nil { status = .idle } else if partnerGone { partnerLeft() } else {
            status = .lobby
            if isHost { sendLobby() }
        }
    }

    private func partnerLeft() {
        partnerGone = true
        hostReady = false
        guestReady = false
        status = .failed("\(partnerName) left.")
        onPartnerLeft?()
    }

    func sendLobby() {
        guard isHost else { return }
        try? transport?.send(.lobby(levelId: lobbyLevelId, hostHero: hostHero, hostReady: hostReady))
    }

    func setReady(_ ready: Bool) {
        if isHost {
            hostReady = ready
            sendLobby()
        } else {
            guestReady = ready
            try? transport?.send(.ready(ready))
        }
    }

    /// Host taps Start once the partner is ready.
    func start() {
        guard isHost, guestReady, status == .lobby, let t = transport else { return }
        try? t.send(.startLevel(levelId: lobbyLevelId, hostHero: hostHero, seed: 0))
        hostReady = false
        guestReady = false
        onStart?(lobbyLevelId, hostHero, t, partnerName)
    }

    private static let versionProblem = "Your partner has a different version of the game. Both of you need the latest update."

    /// Lobby messages. The game passes them on too: the partner may leave the results screen before us.
    func receive(_ m: NetMessage) {
        switch m {
        case .hello(let version, let name, _, _):
            partnerName = name
            if version != netProtocolVersion { status = .failed(Self.versionProblem) } else if isHost { sendLobby() }
        case .lobby(let levelId, let hero, let ready):
            if tookOver { tookOver = false; isHost = false; guestReady = false }   // there was a host after all, only slow
            guard !isHost else { return }
            hostHeard = true
            lobbyLevelId = levelId; hostHero = hero; hostReady = ready
            // A host on 1.0.0 forgets our "ready" when it comes back to the lobby after us: say it again.
            if guestReady { try? transport?.send(.ready(true)) }
        case .ready(let r):
            takeOverIfNobodyHosts()   // only a guest says "ready"
            if isHost { guestReady = r }
        case .startLevel(let levelId, let hero, _):
            if tookOver { tookOver = false; isHost = false }
            if !isHost, let t = transport {
                lobbyLevelId = levelId
                hostHero = hero
                hostReady = false
                guestReady = false
                guard Catalog.shared.level(levelId) != nil else {
                    // A level only the newer version has: tell both players instead of leaving the host alone in it.
                    try? t.send(.leave)
                    status = .failed(Self.versionProblem)
                    return
                }
                onStart?(levelId, hero.other, t, partnerName)
            }
        case .leave:
            partnerLeft()
        default:
            break
        }
    }

    func leaveRoom() {
        try? transport?.send(.leave)
        cancel()
    }

    // MARK: Presenting Apple's view controllers from SwiftUI

    @discardableResult
    static func present(_ vc: UIViewController) -> Bool {
        guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first,
              var top = scene.windows.first(where: { $0.isKeyWindow })?.rootViewController ?? scene.windows.first?.rootViewController else { return false }
        while let next = top.presentedViewController { top = next }
        top.present(vc, animated: true)
        return true
    }
}

extension MatchService: GKMatchmakerViewControllerDelegate, GKLocalPlayerListener {
    func matchmakerViewControllerWasCancelled(_ viewController: GKMatchmakerViewController) {
        viewController.dismiss(animated: true)
    }

    func matchmakerViewController(_ viewController: GKMatchmakerViewController, didFailWithError error: Error) {
        viewController.dismiss(animated: true)
        DispatchQueue.main.async { self.status = .failed(error.localizedDescription) }
    }

    func matchmakerViewController(_ viewController: GKMatchmakerViewController, didFind match: GKMatch) {
        viewController.dismiss(animated: true)
        let transport = GameKitTransport(match: match)
        DispatchQueue.main.async { self.roomCode = nil; self.connected(transport, myId: GKLocalPlayer.local.gamePlayerID) }
    }

    /// A friend's invite was accepted from a notification or Messages.
    func player(_ player: GKPlayer, didAccept invite: GKInvite) {
        guard let vc = GKMatchmakerViewController(invite: invite) else { return }
        vc.matchmakerDelegate = self
        // An open room keeps its code (and its host) until the invite really turns into a match.
        DispatchQueue.main.async { MatchService.present(vc) }
    }
}
