// AccountScreens.swift
// 23 Daily challenge · 24 Profile · 25 Settings · 26 Button layout editor

import SwiftUI
import GameKit

// MARK: - 23 Daily challenge

struct DailyView: View {
    @EnvironmentObject var app: AppModel
    @EnvironmentObject var save: SaveStore
    @EnvironmentObject var match: MatchService
    @State private var duo = false

    var body: some View {
        let level = Catalog.shared.dailyLevel()
        let best = save.data.dailyBest[DailyKey.today]
        VStack(alignment: .leading, spacing: 14) {
            ScreenHeader(title: "Daily challenge") {
                Text(Date().formatted(.dateTime.weekday(.wide).day().month(.wide))).font(FFFont.body(15)).foregroundStyle(FFColor.textSecondary)
            }
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("TODAY'S LEVEL").font(FFFont.body(12, weight: .bold)).tracking(1.5).foregroundStyle(FFColor.gold)
                    Text(level?.name ?? "").font(FFFont.display(34)).foregroundStyle(FFColor.snow)
                    Text("\(level?.worldName ?? "") · par \(formatTime(Double(level?.parSeconds ?? 0)))").font(FFFont.body(15)).foregroundStyle(FFColor.textSecondary)
                    HStack(spacing: 10) {
                        Chip(fill: FFColor.stoneLight) {
                            Image(systemName: "timer").foregroundStyle(FFColor.gold)
                            Text(best.map { "Your best \(formatTime($0))" } ?? "Not played yet").font(FFFont.body(14, weight: .semibold)).foregroundStyle(FFColor.snow)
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
                        row(rank: 1, name: LaunchConfig.isUITest ? "Martins" : match.playerName, time: best, me: true)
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
            Text(name).font(FFFont.body(15, weight: me ? .bold : .regular)).foregroundStyle(FFColor.snow)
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
        let name = LaunchConfig.isUITest ? "Martins" : match.playerName
        VStack(alignment: .leading, spacing: 14) {
            ScreenHeader(title: "Profile") {
                if !match.authenticated && !LaunchConfig.isUITest {
                    Button("Sign in to Game Center") { match.authenticate() }
                        .font(FFFont.body(15, weight: .semibold)).foregroundStyle(FFColor.glacier)
                }
            }
            HStack(spacing: 16) {
                VStack(spacing: 10) {
                    Text(String(name.prefix(1)).uppercased()).font(FFFont.display(40)).foregroundStyle(FFColor.warmBackground)
                        .frame(width: 84, height: 84).background(Circle().fill(FFColor.ember))
                    Text(name).font(FFFont.display(24)).foregroundStyle(FFColor.snow)
                    Text(store.isPro ? "Pro player" : "Game Center").font(FFFont.body(14)).foregroundStyle(store.isPro ? FFColor.gold : FFColor.textSecondary)
                    Spacer()
                    HStack(spacing: 8) {
                        HeroImage(hero: .flare, height: 44).colorMultiply(tint(save.equippedSkin(for: .flare)))
                        HeroImage(hero: .frost, height: 42).colorMultiply(tint(save.equippedSkin(for: .frost)))
                    }
                    Text("\(save.equippedSkin(for: .flare).name) + \(save.equippedSkin(for: .frost).name)").font(FFFont.body(13)).foregroundStyle(FFColor.textSecondary)
                }
                .padding(18)
                .frame(width: 240)
                .frame(maxHeight: .infinity)
                .background(RoundedRectangle(cornerRadius: 22).fill(FFColor.stone))
                VStack(spacing: 12) {
                    HStack(spacing: 12) {
                        stat("\(save.totalStars)", "stars", FFColor.gold)
                        stat("\(finished)", "levels finished", FFColor.snow)
                        stat("\(d.coins.formatted())", "coins", FFColor.gold)
                    }
                    HStack(spacing: 12) {
                        stat("\(d.onlineGames)", "online games", FFColor.frost)
                        stat("\(d.completions)", "levels completed", FFColor.snow)
                        stat("\(d.deaths)", "tries that didn't work", FFColor.emberText)
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Achievements").font(FFFont.display(18)).foregroundStyle(FFColor.snow)
                        HStack(spacing: 10) {
                            badge("flame.fill", "First steps", finished >= 1)
                            badge("snowflake", "Glacier explorer", save.isWorldUnlocked(2, pro: false))
                            badge("person.2.fill", "Team player", d.onlineGames >= 1)
                            badge("star.fill", "Star collector", save.totalStars >= 20)
                            badge("diamond.fill", "Gem hunter", d.records.values.filter(\.allGems).count >= 5)
                        }
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 18).fill(FFColor.stone))
                }
            }
        }
        .padding(.horizontal, 56)
        .padding(.vertical, 16)
        .background(FFColor.midnight.ignoresSafeArea())
    }

    private func tint(_ s: Skin) -> Color { s.tint == .clear ? .white : s.tint }

    private func stat(_ value: String, _ label: String, _ color: Color) -> some View {
        VStack(spacing: 2) {
            Text(value).font(FFFont.display(26)).foregroundStyle(color)
            Text(label).font(FFFont.body(12)).foregroundStyle(FFColor.textSecondary).lineLimit(1)
        }
        .frame(maxWidth: .infinity, minHeight: 70)
        .background(RoundedRectangle(cornerRadius: 18).fill(FFColor.stone))
    }

    private func badge(_ icon: String, _ title: String, _ got: Bool) -> some View {
        VStack(spacing: 4) {
            Image(systemName: icon).font(.system(size: 20)).foregroundStyle(got ? FFColor.gold : FFColor.stoneEdge)
                .frame(width: 44, height: 44).background(Circle().fill(got ? Color(hex: "#2A1E0A") : FFColor.locked))
            Text(title).font(FFFont.body(11)).foregroundStyle(got ? FFColor.snow : FFColor.textSecondary).lineLimit(1)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - 25 Settings

struct SettingsView: View {
    @EnvironmentObject var app: AppModel
    @EnvironmentObject var save: SaveStore
    @EnvironmentObject var store: StoreService
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ScreenHeader(title: "Settings")
            ScrollView {
                HStack(alignment: .top, spacing: 16) {
                    VStack(spacing: 10) {
                        section("Sound and feel")
                        toggle("Sound effects", \.sound, note: "Sounds arrive with the final art.")
                        toggle("Music", \.music)
                        toggle("Haptics", \.haptics)
                        section("Controls")
                        row("Button layout", icon: "hand.tap") { app.push(.layoutEditor) }
                            .accessibilityIdentifier("settings.layout")
                        toggle("Left-handed controls", \.leftHanded)
                    }
                    VStack(spacing: 10) {
                        section("Comfort")
                        toggle("Reduced motion", \.reducedMotion)
                        toggle("Less screen shake", \.lessShake)
                        toggle("Assist mode", \.assistMode, note: "Ice melts more slowly. Doesn't count toward the time star.")
                        section("Help and purchases")
                        row("Report a bug", icon: "ladybug") { mail("Flare & Frost bug report") }
                        row("Request a feature", icon: "lightbulb") { mail("Flare & Frost feature request") }
                        toggle("Shake to report", \.shakeToReport)
                        row("Restore purchases", icon: "arrow.clockwise") { Task { await store.restore() } }
                        if let m = store.message { Text(m).font(FFFont.body(13)).foregroundStyle(FFColor.gold) }
                        section("Test build")
                        Toggle(isOn: Binding(get: { save.data.isProDebug }, set: { v in save.update { $0.isProDebug = v } })) {
                            Text("Act as a Pro player").font(FFFont.body(16, weight: .semibold)).foregroundStyle(FFColor.snow)
                        }
                        .tint(FFColor.gold)
                        .padding(.horizontal, 16).frame(minHeight: 50)
                        .background(RoundedRectangle(cornerRadius: 16).fill(FFColor.stone))
                        row("Play the tutorial again", icon: "graduationcap") {
                            if let l = Catalog.shared.level("1-1") { app.play(l, mode: .tutorial) }
                        }
                        Text("Version \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "") (\(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""))")
                            .font(FFFont.body(12)).foregroundStyle(FFColor.textSecondary)
                    }
                }
                .padding(.bottom, 20)
            }
        }
        .padding(.horizontal, 56)
        .padding(.vertical, 16)
        .background(FFColor.midnight.ignoresSafeArea())
    }

    private func section(_ t: String) -> some View {
        Text(t.uppercased()).font(FFFont.body(12, weight: .bold)).tracking(1.5).foregroundStyle(FFColor.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 6)
    }

    private func toggle(_ title: String, _ key: WritableKeyPath<SettingsData, Bool>, note: String? = nil) -> some View {
        Toggle(isOn: Binding(get: { save.settings[keyPath: key] }, set: { v in save.update { $0.settings[keyPath: key] = v } })) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(FFFont.body(16, weight: .semibold)).foregroundStyle(FFColor.snow)
                if let note { Text(note).font(FFFont.body(12)).foregroundStyle(FFColor.textSecondary) }
            }
        }
        .tint(FFColor.success)
        .padding(.horizontal, 16).frame(minHeight: 50)
        .background(RoundedRectangle(cornerRadius: 16).fill(FFColor.stone))
    }

    private func row(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon).frame(width: 22).foregroundStyle(FFColor.frost)
                Text(title).font(FFFont.body(16, weight: .semibold)).foregroundStyle(FFColor.snow)
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(FFColor.textSecondary)
            }
            .padding(.horizontal, 16).frame(minHeight: 50)
            .background(RoundedRectangle(cornerRadius: 16).fill(FFColor.stone))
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

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            ZStack {
                Color(hex: "#181210").ignoresSafeArea()
                Rectangle().fill(FFColor.glacier.opacity(0.12))
                    .overlay(Rectangle().stroke(FFColor.glacier, style: StrokeStyle(lineWidth: 2, dash: [8, 6])))
                    .overlay(Text("Move area").font(FFFont.body(15, weight: .semibold)).foregroundStyle(FFColor.frost))
                    .frame(width: w * layout.moveAreaWidth, height: h)
                    .position(x: w * layout.moveAreaWidth / 2, y: h / 2)
                draggable(title: "Power", size: 76, point: $layout.power, w: w, h: h)
                draggable(title: "Jump", size: 96, point: $layout.jump, w: w, h: h)
                VStack(spacing: 12) {
                    Text("Drag the buttons where your thumbs rest").font(FFFont.display(22)).foregroundStyle(FFColor.snow)
                    HStack(spacing: 12) {
                        Text("Size").font(FFFont.body(15, weight: .semibold)).foregroundStyle(FFColor.textSecondary)
                        Slider(value: $layout.scale, in: 0.8...1.3).tint(FFColor.gold).frame(width: 200)
                        Text("Move area").font(FFFont.body(15, weight: .semibold)).foregroundStyle(FFColor.textSecondary)
                        Slider(value: $layout.moveAreaWidth, in: 0.35...0.6).tint(FFColor.glacier).frame(width: 140)
                    }
                    HStack(spacing: 12) {
                        Button("Reset") { layout = .standard }.buttonStyle(FFButtonStyle(fill: FFColor.stoneLight, edge: FFColor.stone, height: 48)).frame(width: 140)
                        Button("Done") { save.update { $0.settings.layout = layout }; app.pop() }.buttonStyle(FFButtonStyle(height: 48)).frame(width: 140)
                            .accessibilityIdentifier("layout.done")
                    }
                }
                .padding(16)
                .background(RoundedRectangle(cornerRadius: 22).fill(Color.black.opacity(0.7)))
                .position(x: w / 2, y: 110)
            }
        }
        .ignoresSafeArea()
        .onAppear { layout = save.settings.layout }
    }

    private func draggable(title: String, size: CGFloat, point: Binding<CGPoint>, w: CGFloat, h: CGFloat) -> some View {
        let s = size * layout.scale
        return Text(title).font(FFFont.display(17)).foregroundStyle(FFColor.snow)
            .frame(width: s, height: s)
            .background(Circle().fill(Color.black.opacity(0.5)))
            .overlay(Circle().stroke(FFColor.gold, style: StrokeStyle(lineWidth: 3, dash: [6, 4])))
            .position(x: point.wrappedValue.x * w, y: point.wrappedValue.y * h)
            .gesture(DragGesture().onChanged { v in
                point.wrappedValue = CGPoint(x: min(0.97, max(0.03, v.location.x / w)), y: min(0.95, max(0.1, v.location.y / h)))
            })
            .accessibilityLabel("\(title) button position")
    }
}
