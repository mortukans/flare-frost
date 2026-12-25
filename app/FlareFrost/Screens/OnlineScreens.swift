// OnlineScreens.swift
// 13 Play online hub · 14 Join with code · 15 Quick match search · 16 Room lobby · 18 Report player

import SwiftUI

// MARK: - 13 Play online hub

struct OnlineHubView: View {
    @EnvironmentObject var app: AppModel
    @EnvironmentObject var match: MatchService
    @EnvironmentObject var save: SaveStore
    @EnvironmentObject var store: StoreService
    @State private var code = ""
    @State private var quickWorld = 1

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            ScreenHeader(title: "Play online") {
                if match.signedIn {
                    (Text("Game Center: ").foregroundColor(FFColor.textSecondary) + Text(match.playerName).foregroundColor(FFColor.snow).bold())
                        .font(FFFont.name(14, weight: .regular)).oneLine()
                } else {
                    Button("Sign in to Game Center") { match.signIn() }
                        .font(FFFont.body(15, weight: .semibold)).foregroundStyle(FFColor.glacier)
                        .accessibilityIdentifier("online.signin")
                }
            }
            if case .failed(let msg) = match.status {
                Text(msg).font(FFFont.body(14)).foregroundStyle(FFColor.ember)
            }
            HStack(alignment: .top, spacing: 14) {
                card(icon: "person.badge.plus", iconTint: FFColor.ember, iconBg: Color(hex: "#3A1A0C"),
                     title: "Invite a friend", text: "Share a room code or send an invite.") {
                    VStack(spacing: 8) {
                        Button("Game Center invite") { online { match.inviteFriend() } }
                            .font(FFFont.body(14, weight: .semibold)).foregroundStyle(FFColor.emberText).oneLine()
                        Button("Create room") { online { _ = match.createRoom(); app.push(.lobby) } }
                            .buttonStyle(FFButtonStyle(height: 48))
                            .accessibilityIdentifier("online.create")
                    }
                }
                card(icon: "ellipsis.rectangle", iconTint: Color(hex: "#C9A8FF"), iconBg: Color(hex: "#2A1E45"),
                     title: "Join with code", text: "Enter the 6-letter room code") {
                    VStack(spacing: 12) {
                        CodeBoxes(code: $code)
                        Button("Join") { online { app.push(.joinCode); match.join(code: code) } }
                            .buttonStyle(FFButtonStyle(fill: code.count == 6 ? FFColor.emberButton : FFColor.stoneLight, edge: code.count == 6 ? FFColor.emberShadow : FFColor.stone, height: 48))
                            .disabled(code.count != 6)
                            .accessibilityIdentifier("online.join")
                    }
                }
                card(icon: "bolt", iconTint: FFColor.glacier, iconBg: Color(hex: "#0E2E52"), highlight: true,
                     title: "Quick match", text: "A random partner. Emotes only.") {
                    VStack(alignment: .leading, spacing: 8) {
                        Menu {
                            ForEach(unlockedWorlds, id: \.self) { w in
                                Button(WorldInfo.named(w).name) { quickWorld = w }
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Text(WorldInfo.named(quickWorld).name).font(FFFont.body(14, weight: .semibold)).oneLine()
                                Image(systemName: "chevron.down").font(.system(size: 11, weight: .bold))
                            }
                            .foregroundStyle(FFColor.midnight)
                            .padding(.horizontal, 12).frame(height: 34)
                            .background(Capsule().fill(FFColor.glacier))
                        }
                        Button("Find a partner") { online { app.push(.quickMatch(quickWorld)); match.quickMatch(world: quickWorld) } }
                            .buttonStyle(FFButtonStyle(fill: FFColor.glacierButton, edge: FFColor.glacierShadow, height: 48))
                            .accessibilityIdentifier("online.quick")
                    }
                }
            }
        }
        .padding(.horizontal, FFLayout.side)
        .padding(.vertical, 16)
        .background(TempleBackground(mood: .night))
        .onAppear {
            if !match.authenticated { match.authenticate() }
            quickWorld = unlockedWorlds.last ?? 1
            if LaunchConfig.screen == "online" { code = "KX7" }
        }
    }

    /// Online play needs Game Center: signed-out players get the sign-in instead of a dead end.
    private func online(_ action: () -> Void) {
        if match.signedIn { action() } else { match.signIn() }
    }

    private var unlockedWorlds: [Int] {
        WorldInfo.all.map(\.number).filter { save.isWorldUnlocked($0, pro: store.isPro) && !WorldInfo.named($0).isPro && $0 != 5 }   // tall levels are solo only for now
    }

    private func card<Content: View>(icon: String, iconTint: Color, iconBg: Color, highlight: Bool = false, title: String, text: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: icon).font(.system(size: 18, weight: .semibold)).foregroundStyle(iconTint)
                    .frame(width: 40, height: 40).background(RoundedRectangle(cornerRadius: 12).fill(iconBg))
                Spacer()
                if highlight {
                    HStack(spacing: 6) { Circle().fill(FFColor.success).frame(width: 8, height: 8); Text("Online").font(FFFont.body(13, weight: .semibold)).foregroundStyle(FFColor.success).fixedSize() }
                }
            }
            Text(title).font(FFFont.display(21)).foregroundStyle(FFColor.snow).oneLine()
            // On iPhone SE the cards keep title + action only (R2-3).
            if !FFLayout.isSmall {
                Text(text).font(FFFont.body(13)).foregroundStyle(FFColor.textSecondary).lineLimit(3).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            content()
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(highlight ? Color(hex: "#0F2340") : FFColor.stone))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(highlight ? FFColor.glacier : .clear, lineWidth: 2))
    }
}

/// Six letter boxes over a hidden text field.
struct CodeBoxes: View {
    @Binding var code: String
    @FocusState private var focused: Bool
    var body: some View {
        ZStack {
            TextField("", text: $code)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .keyboardType(.asciiCapable)
                .focused($focused)
                .opacity(0.02)
                .onChange(of: code) { _, v in
                    let allowed = Set(RoomCode.alphabet)
                    let clean = String(v.uppercased().filter { allowed.contains($0) }.prefix(6))
                    if clean != v { code = clean }
                }
                .accessibilityIdentifier("online.code")
            HStack(spacing: 5) {
                ForEach(0..<6, id: \.self) { i in
                    let chars = Array(code)
                    Text(i < chars.count ? String(chars[i]) : "")
                        .font(FFFont.display(24)).foregroundStyle(FFColor.snow)
                        .frame(width: 28, height: 40)
                        .background(RoundedRectangle(cornerRadius: 12).fill(FFColor.midnight))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(i < chars.count || (focused && i == chars.count) ? FFColor.voidOoze : FFColor.stoneEdge, lineWidth: 2.5))
                }
            }
            .allowsHitTesting(false)
        }
        .contentShape(Rectangle())
        .onTapGesture { focused = true }
    }
}

// MARK: - 14 Join with code

struct JoinCodeView: View {
    @EnvironmentObject var app: AppModel
    @EnvironmentObject var match: MatchService
    var body: some View {
        VStack(spacing: 18) {
            ScreenHeader(title: "Join with code")
            Spacer()
            let code = match.roomCode ?? (LaunchConfig.isUITest ? "KX7Q2M" : "")
            HStack(spacing: 8) {
                ForEach(Array(code.enumerated()), id: \.offset) { _, c in
                    Text(String(c)).font(FFFont.display(30)).foregroundStyle(FFColor.snow)
                        .frame(width: 50, height: 62)
                        .background(RoundedRectangle(cornerRadius: 14).fill(FFColor.stone))
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(FFColor.voidOoze, lineWidth: 2.5))
                }
            }
            Text("Ask your friend for the code on their Room lobby screen.").font(FFFont.body(14)).foregroundStyle(FFColor.textSecondary)
            switch LaunchConfig.args.contains("-joinError") ? MatchService.Status.failed("Room not found") : match.status {
            case .failed(let msg):
                Text(msg).font(FFFont.body(16)).foregroundStyle(FFColor.ember).multilineTextAlignment(.center)
                Text("Check the code with your friend. Codes only work while the host is waiting in the room.")
                    .font(FFFont.body(14)).foregroundStyle(FFColor.textSecondary)
            case .lobby:
                ProgressView().tint(FFColor.success)
                Text("Joined \(match.partnerName)'s room").font(FFFont.body(17, weight: .semibold)).foregroundStyle(FFColor.success)
            default:
                ProgressView().tint(FFColor.glacier)
                Text("Looking for the room… keep this screen open.").font(FFFont.body(16)).foregroundStyle(FFColor.textSecondary)
            }
            Spacer()
            Button("Cancel") { match.cancel(); app.pop() }
                .buttonStyle(FFButtonStyle(fill: FFColor.stoneLight, edge: FFColor.stone))
                .frame(width: 240)
        }
        .padding(.horizontal, FFLayout.side)
        .padding(.vertical, 16)
        .background(TempleBackground(mood: .night))
    }
}

// MARK: - 15 Quick match search

struct QuickMatchView: View {
    @EnvironmentObject var app: AppModel
    @EnvironmentObject var match: MatchService
    let world: Int
    @State private var spin = false
    @State private var now = Date()
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        let elapsed = Int(now.timeIntervalSince(match.searchStarted ?? now))
        VStack(spacing: 14) {
            HStack(spacing: 16) {
                IconButton(systemName: "chevron.left", label: "Back") { match.cancel(); app.pop() }
                    .accessibilityIdentifier("back")
                ScreenTitle(text: "Quick match")
                Spacer()
                Chip(fill: FFColor.stone) {
                    Image(systemName: "globe").foregroundStyle(FFColor.glacier)
                    Text(WorldInfo.named(world).name).font(FFFont.body(14, weight: .semibold)).foregroundStyle(FFColor.snow).oneLine()
                }
            }
            // R3-5: the search block scales to the space left; Cancel is pinned above the bottom edge.
            let ring: CGFloat = FFLayout.isSmall ? 96 : 120
            FitHeight { VStack(spacing: FFLayout.isSmall ? 8 : 12) {
                ZStack {
                    Circle().stroke(FFColor.stoneEdge, lineWidth: 6).frame(width: ring, height: ring)
                    Circle().trim(from: 0, to: 0.3).stroke(FFColor.glacier, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                        .frame(width: ring, height: ring).rotationEffect(.degrees(spin ? 360 : 0))
                    HStack(spacing: -8) { HeroImage(hero: .flare, height: ring * 0.42); HeroImage(hero: .frost, height: ring * 0.39) }
                }
                Text("Finding a partner…").font(FFFont.display(FFLayout.isSmall ? 24 : 28)).foregroundStyle(FFColor.snow)
                Text("Searching for \(formatTime(Double(elapsed))) · players are paired by the worlds they have unlocked")
                    .font(FFFont.body(15)).foregroundStyle(FFColor.textSecondary).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                if case .failed(let msg) = match.status {
                    Text(msg).font(FFFont.body(15)).foregroundStyle(FFColor.ember)
                }
                if !FFLayout.isSmall {
                    Text("Tip: hold anywhere in a level to ping a spot for your partner.")
                        .font(FFFont.body(14)).foregroundStyle(FFColor.gold).multilineTextAlignment(.center)
                }
            }
            .frame(maxWidth: .infinity) }
            .frame(maxHeight: .infinity)
            HStack(spacing: 14) {
                if elapsed >= 45 {
                    Button("Play solo while waiting") {
                        if let l = Catalog.shared.levels(inWorld: world).first { app.play(l) }
                    }
                    .buttonStyle(FFButtonStyle(fill: FFColor.stoneLight, edge: FFColor.stone))
                }
                Button("Cancel") { match.cancel(); app.pop() }
                    .buttonStyle(FFButtonStyle(fill: FFColor.stoneLight, edge: FFColor.stone))
                    .accessibilityIdentifier("quick.cancel")
            }
            .frame(maxWidth: 520)
            .padding(.bottom, 5)   // with the 16 pt screen padding: 16 pt clear below the 3D edge
        }
        .padding(.horizontal, FFLayout.side)
        .padding(.vertical, 16)
        .background(TempleBackground(mood: .night))
        .onAppear { withAnimation(.linear(duration: 1.2).repeatForever(autoreverses: false)) { spin = true } }
        .onReceive(timer) { now = $0 }
    }
}

// MARK: - 16 Room lobby

struct LobbyView: View {
    @EnvironmentObject var app: AppModel
    @EnvironmentObject var match: MatchService
    @EnvironmentObject var save: SaveStore
    @EnvironmentObject var store: StoreService

    var body: some View {
        let demo = LaunchConfig.isUITest && LaunchConfig.screen != "lobbyLeft"
        let connected = match.status == .lobby || demo
        let problem: String? = if case .failed(let msg) = match.status { msg } else { nil }
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 16) {
                IconButton(systemName: "chevron.left", label: "Leave room") { match.leaveRoom(); app.pop() }
                    .accessibilityIdentifier("back")
                ScreenTitle(text: "Room lobby")
                Spacer()
                if let code = match.roomCode ?? (demo ? "KX7Q2M" : nil) {
                    Chip(fill: FFColor.stone) {
                        Text("Room code").font(FFFont.body(14)).foregroundStyle(FFColor.textSecondary)
                        Text(code).font(FFFont.display(20)).foregroundStyle(FFColor.snow).tracking(2)
                    }
                    ShareLink(item: "Join my Flare & Frost room with the code \(code)") {
                        Label("Share", systemImage: "square.and.arrow.up").font(FFFont.body(15, weight: .semibold))
                            .foregroundStyle(FFColor.snow).padding(.horizontal, 14).frame(height: 44)
                            .background(Capsule().fill(FFColor.glacierButton))
                    }
                }
            }
            let partnerName = connected ? (demo ? "Liga" : match.partnerName) : problem == nil ? "Waiting for a friend…" : "No partner"
            FitHeight { HStack(spacing: 14) {
                playerCard(name: match.playerName, hero: match.localHero, ready: match.isHost ? true : match.guestReady, you: true, host: match.isHost, pro: store.isPro)
                levelCard(connected: connected, demo: demo)
                playerCard(name: partnerName, hero: match.localHero.other, ready: match.isHost ? match.guestReady : true,
                           you: false, host: !match.isHost, pro: false, empty: !connected, waiting: problem == nil)
            } }
            Text(problem.map { "\($0) Go back to start a new game." } ?? (match.isHost ? "You are the host: pick the level and heroes, then start when your partner is ready." : "The host picks the level and starts the game."))
                .font(FFFont.body(13)).foregroundStyle(problem == nil ? FFColor.textSecondary : FFColor.ember)
                .accessibilityIdentifier("lobby.note")
        }
        .padding(.horizontal, FFLayout.side)
        .padding(.vertical, 16)
        .background(SplitBackground())
    }

    private func levelCard(connected: Bool, demo: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("LEVEL").font(FFFont.body(12, weight: .bold)).tracking(1.5).foregroundStyle(FFColor.textSecondary)
            let level = Catalog.shared.level(match.lobbyLevelId)
            Text("\(match.lobbyLevelId) \(level?.name ?? "")").font(FFFont.display(22)).foregroundStyle(FFColor.snow).oneLine()
            // World, par and best stars fill the card (design 16, R2-13).
            if let level {
                Text("\(level.worldName) · par \(formatTime(Double(level.parSeconds)))")
                    .font(FFFont.body(14)).foregroundStyle(FFColor.textSecondary).oneLine()
                let best = save.record(level.id).stars
                HStack(spacing: 4) {
                    ForEach(0..<3, id: \.self) { i in
                        Image(systemName: i < best ? "star.fill" : "star").font(.system(size: 15, weight: .bold))
                            .foregroundStyle(i < best ? FFColor.gold : FFColor.stoneEdge)
                    }
                    Text(best == 0 ? "No stars yet" : "Your best").font(FFFont.body(13)).foregroundStyle(FFColor.textSecondary).padding(.leading, 4)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Best \(best) of 3 stars")
            }
            if match.isHost || demo {
                Menu {
                    ForEach(Catalog.shared.levels.filter { save.isLevelUnlocked($0) && !$0.isTall }, id: \.id) { l in
                        Button("\(l.id) \(l.name)") { match.lobbyLevelId = l.id; match.sendLobby() }
                    }
                } label: {
                    Label("Change level", systemImage: "chevron.down").font(FFFont.body(14, weight: .semibold)).foregroundStyle(FFColor.glacier)
                }
                Button("Swap heroes") { match.hostHero = match.hostHero.other; match.sendLobby() }
                    .font(FFFont.body(14, weight: .semibold)).foregroundStyle(FFColor.gold)
            }
            Spacer(minLength: 0)
            if match.isHost || demo {
                Button("Start") { match.start() }
                    .buttonStyle(FFButtonStyle(fill: match.guestReady || demo ? FFColor.emberButton : FFColor.stoneLight, edge: match.guestReady || demo ? FFColor.emberShadow : FFColor.stone, height: 52))
                    .disabled(!(match.guestReady || demo) || !connected)
                    .accessibilityIdentifier("lobby.start")
            } else {
                Button(match.guestReady ? "Not ready" : "Ready") { match.setReady(!match.guestReady) }
                    .buttonStyle(match.guestReady ? FFButtonStyle(fill: FFColor.stoneLight, edge: FFColor.stone, height: 52) : FFButtonStyle(height: 52))
                    .disabled(!connected)
                    .accessibilityIdentifier("lobby.ready")
            }
        }
        .padding(16)
        .frame(width: 270)
        .frame(maxHeight: .infinity, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(FFColor.stone))
    }

    private func playerCard(name: String, hero: Hero, ready: Bool, you: Bool, host: Bool, pro: Bool, empty: Bool = false, waiting: Bool = true) -> some View {
        VStack(spacing: 8) {
            HStack(spacing: 6) {
                Text(you ? "YOU" : "PARTNER").font(FFFont.body(12, weight: .bold)).tracking(1.5).foregroundStyle(FFColor.textSecondary)
                Spacer()
                if host && !empty { badge("HOST", FFColor.glacier) }
                if pro { badge("PRO", FFColor.gold) }
            }
            if empty && !waiting {
                Image(systemName: "person.slash").font(.system(size: 40)).foregroundStyle(FFColor.textSecondary).frame(height: 90)
            } else if empty {
                ProgressView().tint(FFColor.glacier).frame(height: 90)
            } else {
                HeroImage(hero: hero, height: 90)
            }
            Text(name).font(FFFont.name(empty ? 15 : 18)).foregroundStyle(FFColor.snow).lineLimit(2).multilineTextAlignment(.center).minimumScaleFactor(0.8)
            Text("plays \(hero.displayName)").font(FFFont.body(13)).foregroundStyle(hero.textColor)
            if !empty {
                Text(ready ? "✓ Ready" : "Not ready").font(FFFont.body(13, weight: .bold))
                    .foregroundStyle(ready ? FFColor.success : FFColor.textSecondary)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color.black.opacity(0.45)))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(hero.color.opacity(0.6), lineWidth: 2))
    }

    private func badge(_ t: String, _ c: Color) -> some View {
        Text(t).font(FFFont.body(11, weight: .bold)).foregroundStyle(FFColor.midnight)
            .padding(.horizontal, 8).padding(.vertical, 3).background(Capsule().fill(c))
    }
}

// MARK: - 18 Report player

struct ReportPlayerView: View {
    @EnvironmentObject var app: AppModel
    @EnvironmentObject var match: MatchService
    @EnvironmentObject var save: SaveStore
    @State private var reason: String?
    @State private var block = true
    @State private var sent = false
    private let reasons = ["Bad name", "Left the game on purpose", "Blocked the level on purpose", "Something else"]

    var body: some View {
        let partner = LaunchConfig.isUITest ? "Liga" : match.partnerName
        VStack(alignment: .leading, spacing: 14) {
            ScreenHeader(title: "Block \(partner)")
            if sent {
                Spacer()
                Text("\(partner) is blocked.").font(FFFont.display(28)).foregroundStyle(FFColor.snow)
                Text(block ? "You won't be matched with \(partner) again." : "").font(FFFont.body(16)).foregroundStyle(FFColor.textSecondary)
                HStack(spacing: 14) {
                    // Optional report by email (guideline 1.2): the player sends it from their own Mail app.
                    if let url = reportURL(partner) {
                        Link(destination: url) { Label("Email a report", systemImage: "envelope") }
                            .buttonStyle(FFButtonStyle(fill: FFColor.stoneLight, edge: FFColor.stone))
                            .frame(width: 260)
                            .accessibilityIdentifier("report.email")
                    }
                    Button("Done") { app.pop() }.buttonStyle(.ffPrimary).frame(width: 200)
                }
                Spacer()
            } else {
                Text("What happened? Blocking works right away. You can also email us a report on the next screen.").font(FFFont.body(FFLayout.isSmall ? 13 : 15)).foregroundStyle(FFColor.textSecondary).lineLimit(2).minimumScaleFactor(0.8)
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                    ForEach(reasons, id: \.self) { r in
                        Button { reason = r } label: {
                            HStack {
                                Image(systemName: reason == r ? "largecircle.fill.circle" : "circle").foregroundStyle(reason == r ? FFColor.ember : FFColor.textSecondary)
                                Text(r).font(FFFont.body(16, weight: .semibold)).foregroundStyle(FFColor.snow)
                                Spacer()
                            }
                            .padding(.horizontal, 16).frame(minHeight: 54)
                            .background(RoundedRectangle(cornerRadius: 16).fill(FFColor.stone))
                            .overlay(RoundedRectangle(cornerRadius: 16).stroke(reason == r ? FFColor.ember : .clear, lineWidth: 2))
                        }
                        .buttonStyle(.plain)
                    }
                }
                Toggle(isOn: $block) {
                    Text("Don't match me with this player again").font(FFFont.body(16, weight: .semibold)).foregroundStyle(FFColor.snow)
                }
                .tint(FFColor.success)
                .frame(maxWidth: 520)
                Spacer(minLength: 0)
                Button("Block player") {
                    if block { save.update { $0.blockedPlayers.insert(partner) } }
                    sent = true
                }
                .buttonStyle(FFButtonStyle(fill: reason == nil ? FFColor.stoneLight : FFColor.emberButton, edge: reason == nil ? FFColor.stone : FFColor.emberShadow))
                .disabled(reason == nil)
                .frame(width: 280)
            }
        }
        .padding(.horizontal, FFLayout.side)
        .padding(.vertical, 16)
        .background(TempleBackground(mood: .night))
    }

    private func reportURL(_ partner: String) -> URL? {
        var c = URLComponents()
        c.scheme = "mailto"; c.path = Links.supportEmail
        c.queryItems = [URLQueryItem(name: "subject", value: "Flare & Frost player report"),
                        URLQueryItem(name: "body", value: "Player: \(partner)\nReason: \(reason ?? "-")\n\nWhat happened:\n")]
        return c.url
    }
}
