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

    private(set) var transport: GameKitTransport?
    /// Called when the host starts the level: (levelId, local hero, transport, partner name).
    var onStart: ((String, Hero, MatchTransport, String) -> Void)?
    /// Called when the partner leaves the lobby.
    var onPartnerLeft: (() -> Void)?

    var localHero: Hero { isHost ? hostHero : hostHero.other }

    override init() {
        super.init()
        // Screenshot state for the lobby: you host a room, your partner is ready.
        if LaunchConfig.screen == "lobby" { isHost = true; roomCode = "KX7Q2M"; status = .lobby; guestReady = true }
    }
    var bothReady: Bool { hostReady && guestReady }

    // MARK: Game Center

    /// Signed in, as the screens see it. UI tests count as signed in unless they ask for the signed-out state.
    var signedIn: Bool { authenticated || (LaunchConfig.isUITest && !LaunchConfig.isSignedOutTest) }

    /// Quiet sign-in at launch. iOS hands over its sign-in sheet at most once; after a cancel it only reports an error.
    func authenticate() {
        guard !LaunchConfig.isUITest else { return }
        GKLocalPlayer.local.authenticateHandler = { [weak self] vc, error in
            DispatchQueue.main.async { self?.handleAuth(vc, error) }
        }
    }

    /// The player tapped "Sign in": always ends in something visible, either Apple's sheet or our steps for Settings.
    func signIn() {
        guard !signedIn else { return }
        if LaunchConfig.isUITest { showSignInHelp = true; return }
        if GKLocalPlayer.local.isAuthenticated { handleAuth(nil, nil); return }
        if presentSignInSheet() { return }
        signInTap += 1
        let tap = signInTap
        signInRequested = true
        authenticate()
        // iOS may also stay silent, so don't wait for an answer forever.
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in
            guard let self, self.signInRequested, self.signInTap == tap else { return }
            self.signInRequested = false
            if !self.authenticated { self.showSignInHelp = true }
        }
    }

    private func handleAuth(_ vc: UIViewController?, _ error: Error?) {
        signInSheet = vc
        authenticated = GKLocalPlayer.local.isAuthenticated
        if authenticated {
            signInRequested = false
            showSignInHelp = false
            playerName = GKLocalPlayer.local.displayName
            GKLocalPlayer.local.register(self)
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
        return MatchService.present(vc)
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
        search(request: request, label: "Looking for a partner in World \(world)")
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

    private func search(request: GKMatchRequest, label: String) {
        guard authenticated else {
            status = .failed("Sign in to Game Center first: Settings › Game Center.")
            return
        }
        status = .searching(label)
        searchStarted = Date()
        GKMatchmaker.shared().findMatch(for: request) { [weak self] match, error in
            DispatchQueue.main.async {
                guard let self else { return }
                if let match { self.connected(match) }
                else if let error, (error as NSError).code != GKError.cancelled.rawValue { self.status = .failed(error.localizedDescription) }
            }
        }
    }

    func cancel() {
        GKMatchmaker.shared().cancel()
        transport?.disconnect()
        transport = nil
        status = .idle
        roomCode = nil
        searchStarted = nil
        hostReady = false
        guestReady = false
    }

    private func connected(_ match: GKMatch) {
        let t = GameKitTransport(match: match)
        transport = t
        if roomCode == nil {
            // Invite or quick match: the lower player id hosts, so both phones agree without talking.
            let me = GKLocalPlayer.local.gamePlayerID
            let other = match.players.first?.gamePlayerID ?? ""
            isHost = me < other
        }
        partnerName = match.players.first?.displayName ?? "Partner"
        hostReady = false
        guestReady = false
        status = .lobby
        searchStarted = nil
        hookLobby()
        try? t.send(.hello(protocolVersion: netProtocolVersion, playerName: playerName, skinId: SaveStore.shared.equippedSkin(for: .flare).id, unlockedWorld: 1))
        if isHost { sendLobby() }
    }

    /// The lobby owns the transport until the level starts (and again after "Play again together").
    func hookLobby() {
        transport?.onMessage = { [weak self] m in self?.receive(m) }
        transport?.onDisconnect = { [weak self] in
            self?.status = .failed("\(self?.partnerName ?? "Your partner") left.")
            self?.onPartnerLeft?()
        }
        status = transport == nil ? .idle : .lobby
        hostReady = false
        guestReady = false
        if isHost { sendLobby() }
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
        guard isHost, guestReady, let t = transport else { return }
        try? t.send(.startLevel(levelId: lobbyLevelId, hostHero: hostHero, seed: 0))
        onStart?(lobbyLevelId, hostHero, t, partnerName)
    }

    private func receive(_ m: NetMessage) {
        switch m {
        case .hello(let version, let name, _, _):
            partnerName = name
            if version != netProtocolVersion { status = .failed("Your partner has a different version of the game. Both of you need the latest update.") }
        case .lobby(let levelId, let hero, let ready):
            if !isHost { lobbyLevelId = levelId; hostHero = hero; hostReady = ready }
        case .ready(let r):
            if isHost { guestReady = r }
        case .startLevel(let levelId, let hero, _):
            if !isHost, let t = transport {
                lobbyLevelId = levelId
                hostHero = hero
                onStart?(levelId, hero.other, t, partnerName)
            }
        case .leave:
            status = .failed("\(partnerName) left the room.")
            onPartnerLeft?()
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
        DispatchQueue.main.async { self.connected(match) }
    }

    /// A friend's invite was accepted from a notification or Messages.
    func player(_ player: GKPlayer, didAccept invite: GKInvite) {
        guard let vc = GKMatchmakerViewController(invite: invite) else { return }
        vc.matchmakerDelegate = self
        DispatchQueue.main.async {
            self.roomCode = nil
            MatchService.present(vc)
        }
    }
}
