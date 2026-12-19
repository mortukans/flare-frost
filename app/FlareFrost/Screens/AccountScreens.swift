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
                Text(Date().formatted(.dateTime.weekday(.wide).day().month(.wide))).font(FFFont.body(15)).foregroundStyle(FFColor.textSecondary)
            }
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("TODAY'S LEVEL").font(FFFont.body(12, weight: .bold)).tracking(1.5).foregroundStyle(FFColor.gold)
                    Text(level?.name ?? "").font(FFFont.display(32)).foregroundStyle(FFColor.snow).lineLimit(2).minimumScaleFactor(0.8)
                    Text("\(level?.worldName ?? "") · par \(formatTime(Double(level?.parSeconds ?? 0)))").font(FFFont.body(15)).foregroundStyle(FFColor.textSecondary)
                    HStack(spacing: 10) {
                        Chip(fill: FFColor.stoneLight) {
                            Image(systemName: "timer").foregroundStyle(FFColor.gold)
                            Text(best.map { "Your best \(formatTime($0))" } ?? "Not played yet").font(FFFont.body(14, weight: .semibold)).foregroundStyle(FFColor.snow).fixedSize()
                        }
                        Chip(fill: FFColor.stoneLight) {
                            Image(systemName: "hourglass").foregroundStyle(FFColor.frost)
                            Text("Ends in \(hoursLeft) h").font(FFFont.body(14, weight: .semibold)).foregroundStyle(FFColor.snow).fixedSize()
                        }
                    }
                    Spacer()
                    HStack(spacing: 12) {
                        Button("Play solo") { if let level { app.play(level, mode: .daily) } }
                            .buttonStyle(.ffPrimary)
                            .accessibilityIdentifier("daily.solo")
                        Button("Play duo") { if let level { match.lobbyLevelId = level.id }; app.push(.onlineHub) }
                            .buttonStyle(.ffOnline)
                    }
                }
                .padding(18)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(RoundedRectangle(cornerRadius: 22).fill(FFColor.stone))
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Leaderboard").font(FFFont.display(20)).foregroundStyle(FFColor.snow)
                        Spacer()
                        HStack(spacing: 0) {
                            tab("Solo", !duo) { duo = false }
                            tab("Duo", duo) { duo = true }
                        }
                        .padding(3).background(Capsule().fill(FFColor.midnight))
                    }
                    if let best {
                        row(rank: 1, name: match.playerName, time: best, me: true)
                    }
                    Text("The shared daily leaderboard opens with Game Center leaderboards in a coming build. Your own best time is saved now.")
                        .font(FFFont.body(13)).foregroundStyle(FFColor.textSecondary).fixedSize(horizontal: false, vertical: true)
                    Spacer()
                }
                .padding(18)
                .frame(width: 360)
                .frame(maxHeight: .infinity, alignment: .topLeading)
                .background(RoundedRectangle(cornerRadius: 22).fill(FFColor.stone))
            }
        }
        .padding(.horizontal, 56)
        .padding(.vertical, 16)
        .background(FFColor.midnight.ignoresSafeArea())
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
        .padding(.horizontal, 56)
        .padding(.vertical, 16)
        .background(FFColor.midnight.ignoresSafeArea())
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

    private func badge(_ icon: String, _ title: String, _ got: Bool) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon).font(.system(size: 15)).foregroundStyle(got ? FFColor.gold : FFColor.stoneEdge)
                .frame(width: 32, height: 32).background(Circle().fill(got ? Color(hex: "#2A1E0A") : FFColor.locked))
            Text(title).font(FFFont.body(12, weight: .semibold)).foregroundStyle(got ? FFColor.snow : FFColor.textSecondary)
                .lineLimit(2).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .opacity(got ? 1 : 0.55)
    }
}

// MARK: - 25 Settings

struct SettingsView: View {
    @EnvironmentObject var app: AppModel
    @EnvironmentObject var save: SaveStore
    @EnvironmentObject var store: StoreService
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ScreenHeader(title: "Settings") {
                Text("Version \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "") (\(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""))")
                    .font(FFFont.body(13)).foregroundStyle(FFColor.textSecondary)
            }
            HStack(alignment: .top, spacing: 12) {
                VStack(spacing: 6) {
                    section("Sound and feel")
                    toggle("Sound effects", \.sound)
                    toggle("Music", \.music)
                    toggle("Haptics", \.haptics)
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
                    if LaunchConfig.isTestBuild {
                        section("Test build only")
                        Toggle(isOn: Binding(get: { save.data.isProDebug }, set: { v in save.update { $0.isProDebug = v } })) {
                            Text("Act as Pro").font(FFFont.body(15, weight: .semibold)).foregroundStyle(FFColor.snow).oneLine()
                        }
                        .tint(FFColor.gold)
                        .padding(.horizontal, 14).frame(minHeight: 42)
                        .background(RoundedRectangle(cornerRadius: 14).fill(FFColor.stone))
                        row("Replay tutorial", icon: "graduationcap") {
                            if let l = Catalog.shared.level("1-1") { app.play(l, mode: .tutorial) }
                        }
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 56)
        .padding(.vertical, 12)
        .background(FFColor.midnight.ignoresSafeArea())
    }

    private func section(_ t: String) -> some View {
        Text(t.uppercased()).font(FFFont.body(12, weight: .bold)).tracking(1.5).foregroundStyle(FFColor.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 4)
    }

    private func toggle(_ title: String, _ key: WritableKeyPath<SettingsData, Bool>, note: String? = nil) -> some View {
        Toggle(isOn: Binding(get: { save.settings[keyPath: key] }, set: { v in save.update { $0.settings[keyPath: key] = v } })) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(FFFont.body(15, weight: .semibold)).foregroundStyle(FFColor.snow).oneLine()
                if let note { Text(note).font(FFFont.body(11)).foregroundStyle(FFColor.textSecondary).oneLine() }
            }
        }
        .tint(FFColor.success)
        .padding(.horizontal, 14).frame(minHeight: 42)
        .background(RoundedRectangle(cornerRadius: 14).fill(FFColor.stone))
    }

    private func row(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon).frame(width: 20).foregroundStyle(FFColor.frost)
                Text(title).font(FFFont.body(15, weight: .semibold)).foregroundStyle(FFColor.snow).oneLine()
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").foregroundStyle(FFColor.textSecondary)
            }
            .padding(.horizontal, 14).frame(minHeight: 42)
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
    /// The first level, drawn dimmed behind the controls so players see what the buttons cover (review S26).
    @State private var scene: GameScene? = Catalog.shared.level("1-1").map { GameScene(world: GameWorld(level: $0)) }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let bar: CGFloat = 64
            ZStack {
                Color(hex: "#100B09").ignoresSafeArea()
                if let scene {
                    SpriteView(scene: scene).ignoresSafeArea().opacity(0.45).allowsHitTesting(false)
                        .onAppear { scene.fitInsets = UIEdgeInsets(top: 62, left: max(geo.safeAreaInsets.leading, 8), bottom: 4, right: max(geo.safeAreaInsets.trailing, 8)) }
                }
                Rectangle().fill(FFColor.glacier.opacity(0.10))
                    .overlay(Rectangle().stroke(FFColor.glacier, style: StrokeStyle(lineWidth: 2, dash: [8, 6])))
                    .overlay(alignment: .bottomLeading) {
                        Text("Move area").font(FFFont.body(14, weight: .semibold)).foregroundStyle(FFColor.frost).padding(12)
                    }
                    .frame(width: w * layout.moveAreaWidth, height: h - bar - 8)
                    .position(x: w * layout.moveAreaWidth / 2, y: bar + 8 + (h - bar - 8) / 2)
                draggable(title: "Power", size: 76, point: $layout.power, w: w, h: h, minY: bar)
                draggable(title: "Jump", size: 96, point: $layout.jump, w: w, h: h, minY: bar)
                // Slim top bar.
                HStack(spacing: 12) {
                    Text("Drag the buttons").font(FFFont.display(18)).foregroundStyle(FFColor.snow).oneLine()
                    Text("Size").font(FFFont.body(13, weight: .semibold)).foregroundStyle(FFColor.textSecondary)
                    Slider(value: $layout.scale, in: 0.8...1.3).tint(FFColor.gold).frame(width: 130)
                    Text("Move area").font(FFFont.body(13, weight: .semibold)).foregroundStyle(FFColor.textSecondary).fixedSize()
                    Slider(value: $layout.moveAreaWidth, in: 0.35...0.6).tint(FFColor.glacier).frame(width: 110)
                    Button("Reset") { layout = .standard }.buttonStyle(FFButtonStyle(fill: FFColor.stoneLight, edge: FFColor.stone, height: 40)).frame(width: 90)
                    Button("Done") { save.update { $0.settings.layout = layout }; app.pop() }.buttonStyle(FFButtonStyle(height: 40)).frame(width: 90)
                        .accessibilityIdentifier("layout.done")
                }
                .padding(.horizontal, 16)
                .frame(width: w, height: bar)
                .background(Color.black.opacity(0.85))
                .position(x: w / 2, y: bar / 2)
            }
        }
        .ignoresSafeArea()
        .onAppear { layout = save.settings.layout }
    }

    private func draggable(title: String, size: CGFloat, point: Binding<CGPoint>, w: CGFloat, h: CGFloat, minY: CGFloat) -> some View {
        let s = size * layout.scale
        return Text(title).font(FFFont.display(17)).foregroundStyle(FFColor.snow)
            .frame(width: s, height: s)
            .background(Circle().fill(Color.black.opacity(0.55)))
            .overlay(Circle().stroke(FFColor.gold, style: StrokeStyle(lineWidth: 3, dash: [6, 4])))
            .overlay(alignment: .bottomTrailing) {
                Circle().fill(FFColor.gold).frame(width: 14, height: 14).overlay(Circle().stroke(FFColor.midnight, lineWidth: 2))
                    .accessibilityHidden(true)
            }
            .position(x: point.wrappedValue.x * w, y: point.wrappedValue.y * h)
            .gesture(DragGesture().onChanged { v in
                let minFrac = (minY + s / 2) / h
                point.wrappedValue = CGPoint(x: min(0.97, max(0.03, v.location.x / w)), y: min(0.95, max(minFrac, v.location.y / h)))
            })
            .accessibilityLabel("\(title) button position")
    }
}
