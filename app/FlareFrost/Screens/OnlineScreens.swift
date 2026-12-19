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
                if match.authenticated || LaunchConfig.isUITest {
                    (Text("Signed in with Game Center as ").foregroundColor(FFColor.textSecondary) + Text(LaunchConfig.isUITest ? "Martins" : match.playerName).foregroundColor(FFColor.snow).bold())
                        .font(FFFont.body(15))
                } else {
                    Button("Sign in to Game Center") { match.authenticate() }
                        .font(FFFont.body(15, weight: .semibold)).foregroundStyle(FFColor.glacier)
                }
            }
            if case .failed(let msg) = match.status {
                Text(msg).font(FFFont.body(14)).foregroundStyle(FFColor.ember)
            }
            HStack(spacing: 16) {
                card(icon: "person.badge.plus", iconTint: FFColor.ember, iconBg: Color(hex: "#3A1A0C"),
                     title: "Invite a friend", text: "Send an invite through Game Center or iMessage, or make a room and share its code. You pick the level and your hero.") {
                    VStack(spacing: 10) {
                        Button("Invite through Game Center") { match.inviteFriend() }
                            .font(FFFont.body(14, weight: .semibold)).foregroundStyle(FFColor.emberText)
                        Button("Create room") { _ = match.createRoom(); app.push(.lobby) }
                            .buttonStyle(FFButtonStyle(height: 50))
                            .accessibilityIdentifier("online.create")
                    }
                }
                card(icon: "ellipsis.rectangle", iconTint: Color(hex: "#C9A8FF"), iconBg: Color(hex: "#2A1E45"),
                     title: "Join with code", text: "Enter the 6-letter room code") {
                    VStack(spacing: 12) {
                        CodeBoxes(code: $code)
                        Button("Join") { app.push(.joinCode); match.join(code: code) }
                            .buttonStyle(FFButtonStyle(fill: code.count == 6 ? FFColor.emberButton : FFColor.stoneLight, edge: code.count == 6 ? FFColor.emberShadow : FFColor.stone, height: 50))
                            .disabled(code.count != 6)
                            .accessibilityIdentifier("online.join")
                    }
                }
                card(icon: "bolt", iconTint: FFColor.glacier, iconBg: Color(hex: "#0E2E52"), highlight: true,
                     title: "Quick match", text: "Team up with a random player. Pings and emotes only, no chat.") {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 8) {
                            ForEach(unlockedWorlds, id: \.self) { w in
                                Button(WorldInfo.named(w).name) { quickWorld = w }
                                    .font(FFFont.body(14, weight: .semibold))
                                    .foregroundStyle(quickWorld == w ? FFColor.midnight : FFColor.snow)
                                    .padding(.horizontal, 12).frame(height: 36)
                                    .background(Capsule().fill(quickWorld == w ? FFColor.glacier : .clear))
                                    .overlay(Capsule().stroke(FFColor.stoneEdge, lineWidth: quickWorld == w ? 0 : 1.5))
                            }
                        }
                        Button("Find a partner") { app.push(.quickMatch(quickWorld)); match.quickMatch(world: quickWorld) }
                            .buttonStyle(FFButtonStyle(fill: FFColor.glacierButton, edge: FFColor.glacierShadow, height: 50))
                            .accessibilityIdentifier("online.quick")
                    }
                }
            }
        }
        .padding(.horizontal, 56)
        .padding(.vertical, 16)
        .background(FFColor.midnight.ignoresSafeArea())
        .onAppear {
            if !match.authenticated { match.authenticate() }
            quickWorld = unlockedWorlds.last ?? 1
            if LaunchConfig.screen == "online" { code = "KX7" }
        }
    }

    private var unlockedWorlds: [Int] {
        WorldInfo.all.map(\.number).filter { save.isWorldUnlocked($0, pro: store.isPro) && !WorldInfo.named($0).isPro }
    }

    private func card<Content: View>(icon: String, iconTint: Color, iconBg: Color, highlight: Bool = false, title: String, text: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: icon).font(.system(size: 22, weight: .semibold)).foregroundStyle(iconTint)
                    .frame(width: 48, height: 48).background(RoundedRectangle(cornerRadius: 14).fill(iconBg))
                Spacer()
                if highlight {
                    HStack(spacing: 6) { Circle().fill(FFColor.success).frame(width: 8, height: 8); Text("Online now").font(FFFont.body(13, weight: .semibold)).foregroundStyle(FFColor.success) }
                }
            }
            Text(title).font(FFFont.display(22)).foregroundStyle(FFColor.snow)
            Text(text).font(FFFont.body(14)).foregroundStyle(FFColor.textSecondary).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            content()
        }
        .padding(18)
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
            HStack(spacing: 8) {
                ForEach(0..<6, id: \.self) { i in
                    let chars = Array(code)
                    Text(i < chars.count ? String(chars[i]) : "")
                        .font(FFFont.display(24)).foregroundStyle(FFColor.snow)
                        .frame(width: 38, height: 48)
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
            switch match.status {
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
        .padding(.horizontal, 56)
        .padding(.vertical, 16)
        .background(FFColor.midnight.ignoresSafeArea())
        .onChange(of: match.status) { _, s in if s == .lobby { app.replaceTop(.lobby) } }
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
        VStack(spacing: 18) {
            Spacer()
            ZStack {
                Circle().stroke(FFColor.stoneEdge, lineWidth: 6).frame(width: 130, height: 130)
                Circle().trim(from: 0, to: 0.3).stroke(FFColor.glacier, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    .frame(width: 130, height: 130).rotationEffect(.degrees(spin ? 360 : 0))
                HStack(spacing: -8) { HeroImage(hero: .flare, height: 54); HeroImage(hero: .frost, height: 50) }
            }
            Text("Finding a partner in \(WorldInfo.named(world).name)").font(FFFont.display(28)).foregroundStyle(FFColor.snow)
            Text("Searching for \(formatTime(Double(elapsed))) · players are paired by the worlds they have unlocked")
                .font(FFFont.body(15)).foregroundStyle(FFColor.textSecondary)
            if case .failed(let msg) = match.status {
                Text(msg).font(FFFont.body(15)).foregroundStyle(FFColor.ember)
            }
            Text("Tip: hold anywhere in a level to ping a spot for your partner.")
                .font(FFFont.body(14)).foregroundStyle(FFColor.gold)
            Spacer()
            HStack(spacing: 14) {
                if elapsed >= 45 || LaunchConfig.isUITest {
                    Button("Play solo while waiting") {
                        if let l = Catalog.shared.levels(inWorld: world).first { app.play(l) }
                    }
                    .buttonStyle(.ffPrimary)
                }
                Button("Cancel") { match.cancel(); app.pop() }
                    .buttonStyle(FFButtonStyle(fill: FFColor.stoneLight, edge: FFColor.stone))
                    .accessibilityIdentifier("quick.cancel")
            }
            .frame(width: 520)
        }
        .padding(.horizontal, 56)
        .padding(.vertical, 16)
        .background(FFColor.midnight.ignoresSafeArea())
        .onAppear { withAnimation(.linear(duration: 1.2).repeatForever(autoreverses: false)) { spin = true } }
        .onReceive(timer) { now = $0 }
        .onChange(of: match.status) { _, s in if s == .lobby { app.replaceTop(.lobby) } }
    }
}

// MARK: - 16 Room lobby

struct LobbyView: View {
    @EnvironmentObject var app: AppModel
    @EnvironmentObject var match: MatchService
    @EnvironmentObject var save: SaveStore
    @EnvironmentObject var store: StoreService

    var body: some View {
        let demo = LaunchConfig.isUITest
        let connected = match.status == .lobby || demo
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 16) {
                IconButton(systemName: "chevron.left", label: "Leave room") { match.leaveRoom(); app.pop() }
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
            HStack(spacing: 16) {
                playerCard(name: demo ? "Martins" : match.playerName, hero: match.localHero, ready: match.isHost ? match.hostReady : match.guestReady, you: true, pro: store.isPro)
                playerCard(name: connected ? (demo ? "Liga" : match.partnerName) : "Waiting for a friend…", hero: match.localHero.other,
                           ready: match.isHost ? match.guestReady : match.hostReady, you: false, pro: false, empty: !connected)
                VStack(alignment: .leading, spacing: 10) {
                    Text("LEVEL").font(FFFont.body(12, weight: .bold)).tracking(1.5).foregroundStyle(FFColor.textSecondary)
                    let level = Catalog.shared.level(match.lobbyLevelId)
                    Text("\(match.lobbyLevelId) \(level?.name ?? "")").font(FFFont.display(22)).foregroundStyle(FFColor.snow)
                    if match.isHost || demo {
                        Picker("Level", selection: $match.lobbyLevelId) {
                            ForEach(Catalog.shared.levels.filter { save.isLevelUnlocked($0) }, id: \.id) { l in
                                Text("\(l.id) \(l.name)").tag(l.id)
                            }
                        }
                        .pickerStyle(.menu)
                        .tint(FFColor.glacier)
                        .onChange(of: match.lobbyLevelId) { _, _ in match.sendLobby() }
                        Button("Swap heroes") { match.hostHero = match.hostHero.other; match.sendLobby() }
                            .font(FFFont.body(14, weight: .semibold)).foregroundStyle(FFColor.gold)
                    } else {
                        Text("The host picks the level and heroes.").font(FFFont.body(13)).foregroundStyle(FFColor.textSecondary)
                    }
                    Spacer()
                    let myReady = match.isHost ? match.hostReady : match.guestReady
                    Button(myReady ? "Not ready" : "Ready") { match.setReady(!myReady) }
                        .buttonStyle(myReady ? FFButtonStyle(fill: FFColor.stoneLight, edge: FFColor.stone) : FFButtonStyle(fill: FFColor.success, edge: Color(hex: "#2E8A5A"), textColor: FFColor.midnight))
                        .disabled(!connected)
                        .accessibilityIdentifier("lobby.ready")
                }
                .padding(18)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(FFColor.stone))
            }
            Text(match.isHost ? "The game starts when you are both ready." : "Waiting for the host to start when you are both ready.")
                .font(FFFont.body(13)).foregroundStyle(FFColor.textSecondary)
        }
        .padding(.horizontal, 56)
        .padding(.vertical, 16)
        .background(SplitBackground())
    }

    private func playerCard(name: String, hero: Hero, ready: Bool, you: Bool, pro: Bool, empty: Bool = false) -> some View {
        VStack(spacing: 10) {
            HStack {
                Text(you ? "YOU" : "PARTNER").font(FFFont.body(12, weight: .bold)).tracking(1.5).foregroundStyle(FFColor.textSecondary)
                Spacer()
                if pro { Text("PRO").font(FFFont.body(11, weight: .bold)).foregroundStyle(FFColor.warmBackground).padding(.horizontal, 8).padding(.vertical, 3).background(Capsule().fill(FFColor.gold)) }
            }
            if empty {
                ProgressView().tint(FFColor.glacier).frame(height: 96)
            } else {
                HeroImage(hero: hero, height: 96)
            }
            Text(name).font(FFFont.display(20)).foregroundStyle(FFColor.snow).lineLimit(1)
            Text("plays \(hero.displayName) · \(SaveStore.shared.equippedSkin(for: hero).name)").font(FFFont.body(13)).foregroundStyle(hero.textColor)
            if !empty {
                Text(ready ? "Ready" : "Not ready").font(FFFont.body(13, weight: .bold))
                    .foregroundStyle(ready ? FFColor.midnight : FFColor.textSecondary)
                    .padding(.horizontal, 12).padding(.vertical, 5)
                    .background(Capsule().fill(ready ? FFColor.success : FFColor.stoneLight))
            }
        }
        .padding(16)
        .frame(width: 220)
        .frame(maxHeight: .infinity)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color.black.opacity(0.45)))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(hero.color.opacity(0.6), lineWidth: 2))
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
            ScreenHeader(title: "Report \(partner)")
            if sent {
                Spacer()
                Text("Thanks. We'll look into it.").font(FFFont.display(28)).foregroundStyle(FFColor.snow)
                Text(block ? "You won't be matched with \(partner) again." : "").font(FFFont.body(16)).foregroundStyle(FFColor.textSecondary)
                Button("Done") { app.pop() }.buttonStyle(.ffPrimary).frame(width: 240)
                Spacer()
            } else {
                Text("What happened?").font(FFFont.body(16)).foregroundStyle(FFColor.textSecondary)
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
                Button("Send report") {
                    if block { save.update { $0.blockedPlayers.insert(partner) } }
                    sent = true
                }
                .buttonStyle(FFButtonStyle(fill: reason == nil ? FFColor.stoneLight : FFColor.emberButton, edge: reason == nil ? FFColor.stone : FFColor.emberShadow))
                .disabled(reason == nil)
                .frame(width: 280)
            }
        }
        .padding(.horizontal, 56)
        .padding(.vertical, 16)
        .background(FFColor.midnight.ignoresSafeArea())
    }
}
