// AccountScreens.swift
// 23 Daily challenge · 24 Profile · 25 Settings · 26 Button layout editor

import SwiftUI
import GameKit
import SpriteKit

// MARK: - 23 Daily challenge

struct DailyView: View {
    @EnvironmentObject var app: AppModel
    @EnvironmentObject var save: SaveStore
    @EnvironmentObject var match: MatchService
    @EnvironmentObject var store: StoreService
    @State private var duo = false

    var body: some View {
        let level = save.dailyLevel(pro: store.isPro)
        let best = save.data.dailyBest[DailyKey.today]
        let hoursLeft = max(1, Int(Calendar.current.startOfDay(for: Date()).addingTimeInterval(86_400).timeIntervalSinceNow / 3600))
        VStack(alignment: .leading, spacing: 14) {
            ScreenHeader(title: "Daily challenge") {
                // R3-1: short date on small phones ("Sun 20 Dec").
                Text(FFLayout.isSmall ? Date().formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
                                      : Date().formatted(.dateTime.weekday(.wide).day().month(.wide)))
                    .font(FFFont.body(15)).foregroundStyle(FFColor.textSecondary).lineLimit(1).fixedSize()
            }
            HStack(spacing: FFLayout.isSmall ? 12 : 16) {
                VStack(alignment: .leading, spacing: FFLayout.isSmall ? 8 : 10) {
                    Text("TODAY'S LEVEL").font(FFFont.body(12, weight: .bold)).tracking(1.5).foregroundStyle(FFColor.gold)
                    Text(level?.name ?? "").font(FFFont.display(32)).foregroundStyle(FFColor.snow).lineLimit(2).minimumScaleFactor(0.8)
                    Text("\(level?.worldName ?? "") · par \(formatTime(Double(level?.parSeconds ?? 0)))").font(FFFont.body(15)).foregroundStyle(FFColor.textSecondary)
                    let bestChip = Chip(fill: FFColor.stoneLight) {
                        Image(systemName: "timer").foregroundStyle(FFColor.gold)
                        Text(best.map { "Your best \(formatTime($0))" } ?? "Not played yet").font(FFFont.body(14, weight: .semibold)).foregroundStyle(FFColor.snow).fixedSize()
                    }
                    let endsChip = Chip(fill: FFColor.stoneLight) {
                        Image(systemName: "hourglass").foregroundStyle(FFColor.frost)
                        Text("Ends in \(hoursLeft) h").font(FFFont.body(14, weight: .semibold)).foregroundStyle(FFColor.snow).fixedSize()
                    }
                    // R3-1: the chips stack when the card is too narrow (iPhone SE).
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 10) { bestChip; endsChip }
                        VStack(alignment: .leading, spacing: 6) { bestChip; endsChip }
                    }
                    Spacer(minLength: 8)
                    HStack(spacing: 12) {
                        Button("Play solo") { if let level { app.play(level, mode: .daily) } }
                            .buttonStyle(.ffPrimary)
                            .accessibilityIdentifier("daily.solo")
                        Button("Play duo") { if let level { match.lobbyLevelId = level.id }; app.push(.onlineHub) }
                            .buttonStyle(.ffOnline)
                    }
                }
                .padding(FFLayout.isSmall ? 14 : 18)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(RoundedRectangle(cornerRadius: 22).fill(FFColor.stone))
                VStack(alignment: .leading, spacing: 10) {
                    let toggle = HStack(spacing: 0) {
                        tab("Solo", !duo) { duo = false }
                        tab("Duo", duo) { duo = true }
                    }
                    .padding(3).background(Capsule().fill(FFColor.midnight))
                    ViewThatFits(in: .horizontal) {
                        HStack {
                            Text("Leaderboard").font(FFFont.display(20)).foregroundStyle(FFColor.snow).fixedSize()
                            Spacer(minLength: 8)
                            toggle
                        }
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Leaderboard").font(FFFont.display(20)).foregroundStyle(FFColor.snow)
                            toggle
                        }
                    }
                    if let best {
                        row(rank: 1, name: match.playerName, time: best, me: true)
                    }
                    Text("The shared daily leaderboard opens with Game Center leaderboards in a coming build. Your own best time is saved now.")
                        .font(FFFont.body(13)).foregroundStyle(FFColor.textSecondary).fixedSize(horizontal: false, vertical: true)
                    Spacer()
                }
                .padding(FFLayout.isSmall ? 14 : 18)
                .frame(width: FFLayout.isSmall ? 220 : 360)
                .frame(maxHeight: .infinity, alignment: .topLeading)
                .background(RoundedRectangle(cornerRadius: 22).fill(FFColor.stone))
            }
        }
        .padding(.horizontal, FFLayout.side)
        .padding(.vertical, 16)
        .background(TempleBackground(mood: .night))
    }

    private func tab(_ t: String, _ on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(t).font(FFFont.body(13, weight: .bold)).foregroundStyle(on ? FFColor.midnight : FFColor.textSecondary)
                .padding(.horizontal, 12).frame(height: 28).background(Capsule().fill(on ? FFColor.glacier : .clear))
        }
    }

    private func row(rank: Int, name: String, time: Double, me: Bool) -> some View {
        HStack {
            Text("\(rank)").font(FFFont.display(17)).foregroundStyle(FFColor.gold).frame(width: 26)
            Text(name).font(FFFont.name(15, weight: me ? .bold : .regular)).foregroundStyle(FFColor.snow).oneLine()
            Spacer()
            Text(formatTime(time)).font(FFFont.display(17)).foregroundStyle(FFColor.snow)
        }
        .padding(.horizontal, 12).frame(height: 40)
        .background(RoundedRectangle(cornerRadius: 12).fill(me ? Color(hex: "#2A1E0A") : FFColor.stoneLight))
    }
}

// MARK: - 24 Profile

struct ProfileView: View {
    @EnvironmentObject var app: AppModel
    @EnvironmentObject var save: SaveStore
    @EnvironmentObject var match: MatchService
    @EnvironmentObject var store: StoreService

    var body: some View {
        let d = save.data
        let finished = d.records.values.filter(\.completed).count
        let built = Catalog.shared.levels.count
        let name = match.playerName
        VStack(alignment: .leading, spacing: 12) {
            ScreenHeader(title: "Profile") {
                if !match.authenticated && !LaunchConfig.isUITest {
                    Button("Sign in to Game Center") { match.authenticate() }
                        .font(FFFont.body(15, weight: .semibold)).foregroundStyle(FFColor.glacier)
                }
            }
            HStack(spacing: 14) {
                VStack(spacing: 8) {
                    Text(String(name.prefix(1)).uppercased()).font(FFFont.name(36)).foregroundStyle(FFColor.warmBackground)
                        .frame(width: 76, height: 76).background(Circle().fill(FFColor.ember))
                    Text(name).font(FFFont.name(20)).foregroundStyle(FFColor.snow).lineLimit(2).multilineTextAlignment(.center).minimumScaleFactor(0.8)
                    Text(store.isPro ? "Pro player" : (match.authenticated || LaunchConfig.isUITest ? "Game Center" : "Not signed in"))
                        .font(FFFont.body(13)).foregroundStyle(store.isPro ? FFColor.gold : FFColor.textSecondary)
                    Spacer(minLength: 0)
                    HStack(spacing: 10) {
                        SkinnedHero(skin: save.equippedSkin(for: .flare), height: 44)
                        SkinnedHero(skin: save.equippedSkin(for: .frost), height: 42)
                    }
                    Text("\(save.equippedSkin(for: .flare).name) + \(save.equippedSkin(for: .frost).name)").font(FFFont.body(12)).foregroundStyle(FFColor.textSecondary).oneLine()
                }
                .padding(16)
                .frame(width: 220)
                .frame(maxHeight: .infinity)
                .background(RoundedRectangle(cornerRadius: 22).fill(FFColor.stone))
                VStack(spacing: 10) {
                    HStack(spacing: 10) {
                        stat("\(save.totalStars) / \(built * 3)", "stars", FFColor.gold)
                        stat("\(finished) / \(built)", "levels", FFColor.snow)
                        stat(d.coins.formatted(), "coins", FFColor.gold)
                        stat("\(d.onlineGames)", "online levels", FFColor.frost)
                        stat("\(d.partners.count)", "partners", FFColor.frost)
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Achievements").font(FFFont.display(18)).foregroundStyle(FFColor.snow)
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                            badge("flame.fill", "First steps", finished >= 1)
                            badge("snowflake", "Glacier explorer", save.isWorldUnlocked(2, pro: false))
                            badge("person.2.fill", "Team player", d.onlineGames >= 1)
                            badge("star.fill", "Star collector", save.totalStars >= 20)
                            badge("diamond.fill", "Gem hunter", d.records.values.filter(\.allGems).count >= 5)
                            badge("timer", "Speedrunner", d.records.values.filter(\.underPar).count >= 5)
                            badge("person.3.fill", "Good company", d.partners.count >= 3)
                            badge("trophy.fill", "World 1 master", Catalog.shared.levels(inWorld: 1).allSatisfy { save.record($0.id).stars == 3 })
                        }
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .background(RoundedRectangle(cornerRadius: 18).fill(FFColor.stone))
                }
            }
        }
        .padding(.horizontal, FFLayout.side)
        .padding(.vertical, 16)
        .background(TempleBackground(mood: .night))
    }

    private func stat(_ value: String, _ label: String, _ color: Color) -> some View {
        VStack(spacing: 2) {
            Text(value).font(FFFont.display(22)).foregroundStyle(color).oneLine()
            Text(label).font(FFFont.body(12)).foregroundStyle(FFColor.textSecondary).oneLine()
        }
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity, minHeight: 64)
        .background(RoundedRectangle(cornerRadius: 16).fill(FFColor.stone))
    }

    /// 4 x 2 grid of tiles: icon on top, the full name on up to 2 lines under it (design 24, R2-7).
    private func badge(_ icon: String, _ title: String, _ got: Bool) -> some View {
        VStack(spacing: 6) {
            Image(systemName: icon).font(.system(size: 16)).foregroundStyle(got ? FFColor.gold : FFColor.stoneEdge)
                .frame(width: 36, height: 36).background(Circle().fill(got ? Color(hex: "#2A1E0A") : FFColor.locked))
            Text(title).font(FFFont.body(12, weight: .semibold)).foregroundStyle(got ? FFColor.snow : FFColor.textSecondary)
                .multilineTextAlignment(.center)
                .lineLimit(2).minimumScaleFactor(0.85)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 4).padding(.vertical, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color.black.opacity(0.2)))
        .opacity(got ? 1 : 0.55)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - 25 Settings

struct SettingsView: View {
    @EnvironmentObject var app: AppModel
    @EnvironmentObject var save: SaveStore
    @EnvironmentObject var store: StoreService
    @ObservedObject private var ads = Ads.shared
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ScreenHeader(title: "Settings") {
                Text("Version \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "") (\(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""))")
                    .font(FFFont.body(13)).foregroundStyle(FFColor.textSecondary)
            }
            ScrollView(.vertical, showsIndicators: false) {
            HStack(alignment: .top, spacing: 12) {
                VStack(spacing: 6) {
                    section("Sound and feel")
                    toggle("Sound effects", \.sound)
                    toggle("Music", \.music)
                    toggle("Haptics", \.haptics)
                    // C8: solo mode, your hero, buddy chatter (solo companion hand-off).
                    section("Solo play")
                    segmented("Solo mode", ["Buddy", "Swap"], selected: save.settings.soloCompanion ? 0 : 1) { i in save.update { $0.settings.soloCompanion = i == 0 } }
                        .accessibilityIdentifier("settings.soloMode")
                    if save.settings.soloCompanion {
                        segmented("You play", ["Flare", "Frost"], selected: save.settings.soloHero == .flare ? 0 : 1) { i in save.update { $0.settings.soloHero = i == 0 ? .flare : .frost; $0.settings.heroChosen = true } }
                        segmented("Buddy chatter", ["Lots", "Normal", "Quiet"], selected: ["lots", "normal", "quiet"].firstIndex(of: save.settings.chatter) ?? 1) { i in save.update { $0.settings.chatter = ["lots", "normal", "quiet"][i] } }
                    }
                    section("Controls")
                    row("Button layout", icon: "hand.tap") { app.push(.layoutEditor) }
                        .accessibilityIdentifier("settings.layout")
                    toggle("Left-handed", \.leftHanded)
                }
                VStack(spacing: 6) {
                    section("Comfort")
                    toggle("Reduced motion", \.reducedMotion)
                    toggle("Less screen shake", \.lessShake)
                    toggle("Assist mode", \.assistMode, note: "Slower ice melt, no time star")
                    section("Purchases")
                    row("Restore purchases", icon: "arrow.clockwise") { Task { await store.restore() } }
                    if let m = store.message { Text(m).font(FFFont.body(12)).foregroundStyle(FFColor.gold).oneLine() }
                }
                VStack(spacing: 6) {
                    section("Help")
                    row("Report a bug", icon: "ladybug") { mail("Flare & Frost bug report") }
                    row("Request a feature", icon: "lightbulb") { mail("Flare & Frost feature request") }
                    toggle("Shake to report", \.shakeToReport)
                    if ads.privacyOptionsRequired && !store.isPro {
                        row("Ad privacy choices", icon: "hand.raised") { ads.presentPrivacyOptions() }
                    }
                    if LaunchConfig.isTestBuild {
                        section("Test build only")
                        Text("Ads: \(store.isPro ? "off (Pro)" : ads.status)")
                            .font(.system(size: 11, design: .monospaced)).foregroundStyle(FFColor.textSecondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        row("Max out everything", icon: "bolt.fill") { save.maxOutForTesting() }
                        Toggle(isOn: Binding(get: { save.data.unlockAllDebug }, set: { v in save.update { $0.unlockAllDebug = v } })) {
                            Text("Unlock all levels").font(FFFont.body(15, weight: .semibold)).foregroundStyle(FFColor.snow).oneLine()
                        }
                        .tint(FFColor.gold)
                        .padding(.horizontal, 14).padding(.vertical, 4).frame(minHeight: 42)
                        .background(RoundedRectangle(cornerRadius: 14).fill(FFColor.stone))
                        Toggle(isOn: Binding(get: { save.data.isProDebug }, set: { v in save.update { $0.isProDebug = v } })) {
                            Text("Act as Pro").font(FFFont.body(15, weight: .semibold)).foregroundStyle(FFColor.snow).oneLine()
                        }
                        .tint(FFColor.gold)
                        .padding(.horizontal, 14).padding(.vertical, 4).frame(minHeight: 42)
                        .background(RoundedRectangle(cornerRadius: 14).fill(FFColor.stone))
                        row("Replay tutorial", icon: "graduationcap") {
                            if let l = Catalog.shared.level("1-1") { app.play(l, mode: .tutorial) }
                        }
                    }
                }
            }
            .padding(.bottom, 12)
            }
            // Fade at the bottom edge so the scroll reads on short phones (R2-3).
            .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.9), .init(color: .black.opacity(0.2), location: 1)], startPoint: .top, endPoint: .bottom))
        }
        .padding(.horizontal, FFLayout.side)
        .padding(.vertical, 12)
        .background(TempleBackground(mood: .night))
    }

    private func section(_ t: String) -> some View {
        Text(t.uppercased()).font(FFFont.body(12, weight: .bold)).tracking(1.5).foregroundStyle(FFColor.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 4)
    }

    private func toggle(_ title: String, _ key: WritableKeyPath<SettingsData, Bool>, note: String? = nil) -> some View {
        Toggle(isOn: Binding(get: { save.settings[keyPath: key] }, set: { v in save.update { $0.settings[keyPath: key] = v } })) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(FFFont.body(15, weight: .semibold)).foregroundStyle(FFColor.snow)
                    .lineLimit(2).minimumScaleFactor(0.85).fixedSize(horizontal: false, vertical: true)
                if let note {
                    Text(note).font(FFFont.body(11)).foregroundStyle(FFColor.textSecondary)
                        .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .tint(FFColor.success)
        .padding(.horizontal, 14).padding(.vertical, 4).frame(minHeight: 42)
        .background(RoundedRectangle(cornerRadius: 14).fill(FFColor.stone))
    }

    private func segmented(_ title: String, _ options: [String], selected: Int, set: @escaping (Int) -> Void) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(FFFont.body(15, weight: .semibold)).foregroundStyle(FFColor.snow).oneLine()
            HStack(spacing: 4) {
                ForEach(Array(options.enumerated()), id: \.offset) { i, o in
                    Button { set(i) } label: {
                        Text(o).font(FFFont.body(13, weight: .bold)).oneLine(0.7)
                            .foregroundStyle(i == selected ? FFColor.midnight : FFColor.textSecondary)
                            .frame(maxWidth: .infinity).frame(height: 30)
                            .background(Capsule().fill(i == selected ? FFColor.glacier : Color.clear))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(3).background(Capsule().fill(FFColor.midnight))
        }
        .padding(.horizontal, 14).padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 14).fill(FFColor.stone))
    }

    private func row(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon).frame(width: 20).foregroundStyle(FFColor.frost)
                Text(title).font(FFFont.body(15, weight: .semibold)).foregroundStyle(FFColor.snow)
                    .lineLimit(2).minimumScaleFactor(0.85).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").foregroundStyle(FFColor.textSecondary)
            }
            .padding(.horizontal, 14).padding(.vertical, 4).frame(minHeight: 42)
            .background(RoundedRectangle(cornerRadius: 14).fill(FFColor.stone))
        }
        .buttonStyle(.plain)
    }

    private func mail(_ subject: String) {
        let s = subject.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        if let url = URL(string: "mailto:mortukans@gmail.com?subject=\(s)") { openURL(url) }
    }
}

// MARK: - 26 Button layout editor

struct LayoutEditorView: View {
    @EnvironmentObject var app: AppModel
    @EnvironmentObject var save: SaveStore
    @State private var layout = ControlLayout.standard
    @State private var showHint = true
    /// Level 1-1 drawn exactly as in play (same scale and offsets, under the HUD), dimmed, with no
    /// hero tags, so a button lands against the level where it will in a game (review S26, R2-8).
    @State private var scene: GameScene? = Catalog.shared.level("1-1").map {
        let s = GameScene(world: GameWorld(level: $0))
        s.showsTags = false
        return s
    }

    var body: some View {
        GeometryReader { geo in
            let safe = GameScreen.safe(geo)
            let screen = GameScreen.screenSize(geo)
            let frame = LevelFrame.make(screen: screen, fit: LevelFrame.insets(safe: safe), cols: 26, rows: 12)
            let g = ControlGeometry.make(screen: screen, level: frame, layout: layout, leftHanded: false)
            let w = screen.width, h = screen.height
            ZStack {
                Color(hex: "#100B09")
                if let scene {
                    SpriteView(scene: scene).opacity(0.45).allowsHitTesting(false)
                        .onAppear { scene.fitInsets = LevelFrame.insets(safe: safe) }
                }
                Rectangle().fill(FFColor.glacier.opacity(0.10))
                    .overlay(Rectangle().stroke(FFColor.glacier, style: StrokeStyle(lineWidth: 2, dash: [8, 6])))
                    .overlay(alignment: .bottomLeading) {
                        Text("Move area").font(FFFont.body(14, weight: .semibold)).foregroundStyle(FFColor.frost)
                            .padding(.leading, safe.left + 12).padding(.bottom, 12)
                    }
                    .frame(width: w * layout.moveAreaWidth, height: h - frame.rect.minY)
                    .position(x: w * layout.moveAreaWidth / 2, y: frame.rect.minY + (h - frame.rect.minY) / 2)
                dimmedHUD(safe: safe, width: w)
                draggable(title: "Power", center: g.power, size: g.powerSize, geometry: g, w: w, h: h, minY: frame.rect.minY, isJump: false)
                draggable(title: "Jump", center: g.jump, size: g.jumpSize, geometry: g, w: w, h: h, minY: frame.rect.minY, isJump: true)
                toolbar
                    .position(x: w / 2, y: frame.rect.minY + 34)
                if FFLayout.isSmall && showHint {
                    Text("Drag the buttons").font(FFFont.display(22)).foregroundStyle(FFColor.snow)
                        .padding(.horizontal, 18).padding(.vertical, 10)
                        .background(Capsule().fill(Color.black.opacity(0.75)))
                        .position(x: w / 2, y: frame.rect.midY)
                        .transition(.opacity)
                        .allowsHitTesting(false)
                }
            }
            .frame(width: w, height: h)
            .ignoresSafeArea()
        }
        .onAppear {
            layout = save.settings.layout
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { withAnimation { showHint = false } }
        }
    }

    /// The gameplay HUD, dimmed, so the whole screen is in the picture.
    private func dimmedHUD(safe: UIEdgeInsets, width: CGFloat) -> some View {
        VStack {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "pause.fill").font(.system(size: 18, weight: .bold)).foregroundStyle(FFColor.snow)
                    .frame(width: 44, height: 44).background(RoundedRectangle(cornerRadius: 14).fill(Color.black.opacity(0.55)))
                Chip(fill: Color.black.opacity(0.55)) {
                    Text("1-1 First Steps").font(FFFont.display(17)).foregroundStyle(FFColor.snow).oneLine()
                    Text("0:00").font(FFFont.display(17)).foregroundStyle(FFColor.gold)
                }
                Spacer()
                RoundedRectangle(cornerRadius: 14).fill(FFColor.coldBackground)
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(FFColor.frost, lineWidth: 3))
                    .overlay(HeroImage(hero: .frost, height: 38))
                    .frame(width: 56, height: 56)
            }
            .padding(.leading, safe.left + 20).padding(.trailing, safe.right + 20)
            .padding(.top, safe.top + 8)
            Spacer()
        }
        .opacity(0.35)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// R3-9: on iPhone SE the title moves out of the toolbar (shown over the level for 3 s) and the
    /// sliders are shorter, so the toolbar fits the screen.
    private var toolbar: some View {
        let small = FFLayout.isSmall
        return HStack(spacing: small ? 8 : 12) {
            if !small {
                Text("Drag the buttons").font(FFFont.display(18)).foregroundStyle(FFColor.snow).oneLine()
            }
            Text("Size").font(FFFont.body(13, weight: .semibold)).foregroundStyle(FFColor.textSecondary).fixedSize()
            Slider(value: $layout.scale, in: 0.8...1.3).tint(FFColor.gold).frame(width: small ? 80 : 110)
            Text(small ? "Move" : "Move area").font(FFFont.body(13, weight: .semibold)).foregroundStyle(FFColor.textSecondary).fixedSize()
            Slider(value: $layout.moveAreaWidth, in: 0.35...0.6).tint(FFColor.glacier).frame(width: small ? 70 : 90)
            Button("Reset") { layout = .standard }.buttonStyle(FFButtonStyle(fill: FFColor.stoneLight, edge: FFColor.stone, height: 40)).frame(width: small ? 74 : 84)
            Button("Done") { save.update { $0.settings.layout = layout }; app.pop() }.buttonStyle(FFButtonStyle(height: 40)).frame(width: small ? 74 : 84)
                .accessibilityIdentifier("layout.done")
        }
        .padding(.horizontal, small ? 10 : 14).padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.black.opacity(0.85)))
        .fixedSize()
    }

    private func draggable(title: String, center: CGPoint, size s: CGFloat, geometry g: ControlGeometry, w: CGFloat, h: CGFloat, minY: CGFloat, isJump: Bool) -> some View {
        Text(title).font(FFFont.display(17)).foregroundStyle(FFColor.snow)
            .frame(width: s, height: s)
            .background(Circle().fill(Color.black.opacity(0.55)))
            .overlay(Circle().stroke(FFColor.gold, style: StrokeStyle(lineWidth: 3, dash: [6, 4])))
            .overlay(alignment: .bottomTrailing) {
                Circle().fill(FFColor.gold).frame(width: 14, height: 14).overlay(Circle().stroke(FFColor.midnight, lineWidth: 2))
                    .accessibilityHidden(true)
            }
            .position(center)
            .gesture(DragGesture().onChanged { v in
                if !layout.isCustom {
                    // First drag: keep both buttons where they are drawn now, then move this one.
                    layout.jump = CGPoint(x: g.jump.x / w, y: g.jump.y / h)
                    layout.power = CGPoint(x: g.power.x / w, y: g.power.y / h)
                    layout.scale = min(1.3, max(0.8, g.jumpSize / ControlGeometry.baseJump))
                }
                let minFrac = (minY + s / 2) / h
                let p = CGPoint(x: min(0.97, max(0.03, v.location.x / w)), y: min(0.95, max(minFrac, v.location.y / h)))
                if isJump { layout.jump = p } else { layout.power = p }
            })
            .accessibilityLabel("\(title) button position")
    }
}
