// FlareFrostApp.swift
// Flare & Frost — a two-hero co-op puzzle platformer. Landscape, SwiftUI menus, SpriteKit gameplay.

import SwiftUI

@main
struct FlareFrostApp: App {
    @StateObject private var app = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(app)
                .environmentObject(app.save)
                .environmentObject(app.store)
                .environmentObject(app.match)
                .preferredColorScheme(.dark)
                .statusBarHidden()
        }
    }
}

struct RootView: View {
    @EnvironmentObject var app: AppModel
    @EnvironmentObject var save: SaveStore
    @EnvironmentObject var match: MatchService
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack {
            FFColor.midnight.ignoresSafeArea()
            Group {
                // The game and the button editor scale only their HUD, so the level stays sharp.
                switch app.top {
                case .game, .layoutEditor: screen(app.top)
                default: screen(app.top).padScaled()
                }
            }
                .id(app.stack.count)
                .transition(.opacity)
            if app.showSplash {
                SplashView().padScaled().transition(.opacity).zIndex(10)
            }
            if LaunchConfig.isUITest { OrientationProbe() }
        }
        .tint(FFColor.glacier)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .alert("Sign in to Game Center", isPresented: $match.showSignInHelp) {
            Button("Open Settings") { match.openSettings() }
            Button("Not now", role: .cancel) {}
        } message: {
            Text("In the Settings app, search for “Game Center” and sign in there. Then come back to Flare & Frost.")
        }
        .onAppear {
            if LaunchConfig.isUnitTest { return }
            app.match.authenticate()
            let store = app.store
            Ads.shared.isPro = { store.isPro }
            // Returning players: consent was already asked after their tutorial, so start ads at launch.
            // Only once we know whether they have Pro: Pro players get no ads and no questions about them.
            Task {
                await store.appBecameActive()
                if save.data.consentAsked { Ads.shared.start() }
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active, !LaunchConfig.isUnitTest { Task { await app.store.appBecameActive() } }
        }
    }

    @ViewBuilder
    private func screen(_ r: Route) -> some View {
        switch r {
        case .home: HomeView()
        case .worlds: WorldMapView()
        case .levels(let w): LevelSelectView(world: w)
        case .game:
            if let s = app.session { GameScreen(session: s) } else { HomeView() }
        case .results(let r): ResultsView(result: r)
        case .worldUnlocked(let w): WorldUnlockedView(world: w)
        case .onlineHub: OnlineHubView()
        case .joinCode: JoinCodeView()
        case .quickMatch(let w): QuickMatchView(world: w)
        case .lobby: LobbyView()
        case .report: ReportPlayerView()
        case .paywall: PaywallView()
        case .welcomePro: WelcomeProView()
        case .skins: ShopSkinsView()
        case .packs: ShopPacksView()
        case .daily: DailyView()
        case .profile: ProfileView()
        case .settings: SettingsView()
        case .layoutEditor: LayoutEditorView()
        }
    }
}

/// UI tests only (R5-1): tells the screenshot code which landscape side the interface is on, so it can turn
/// the simulator's portrait capture upright.
private struct OrientationProbe: View {
    @State private var side = "unknown"
    var body: some View {
        Text(side)
            .font(.system(size: 1)).opacity(0.02).frame(width: 2, height: 2)
            .allowsHitTesting(false)
            .accessibilityIdentifier("ui.orientation")
            .accessibilityLabel(side)
            .onAppear(perform: read)
            .task { while !Task.isCancelled { read(); try? await Task.sleep(nanoseconds: 500_000_000) } }
    }
    private func read() {
        let o = (UIApplication.shared.connectedScenes.first as? UIWindowScene)?.interfaceOrientation
        side = o == .landscapeLeft ? "landscapeLeft" : o == .landscapeRight ? "landscapeRight" : "other"
    }
}
