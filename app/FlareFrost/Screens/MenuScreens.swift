// MenuScreens.swift
// 01 Splash · 03 Home · 04 World map · 05 Level select · 11 Results · 12 World unlocked

import SwiftUI

// MARK: - 01 Splash

struct SplashView: View {
    @EnvironmentObject var app: AppModel
    @State private var progress: CGFloat = 0
    var body: some View {
        ZStack {
            SplitBackground()
            VStack(spacing: 18) {
                HStack(alignment: .bottom, spacing: 30) {
                    HeroImage(hero: .flare, height: 120)
                    HeroImage(hero: .frost, height: 120)
                }
                Wordmark(size: 52)
                Capsule().fill(FFColor.stoneLight).frame(width: 260, height: 8)
                    .overlay(alignment: .leading) {
                        Capsule().fill(LinearGradient(colors: [FFColor.ember, FFColor.glacier], startPoint: .leading, endPoint: .trailing))
                            .frame(width: 260 * progress, height: 8)
                    }
                Text("Loading levels…").font(FFFont.body(13)).foregroundStyle(FFColor.textSecondary)
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: LaunchConfig.isUITest ? 3 : 1.2)) { progress = 1 }
            guard !(LaunchConfig.screen == "splash") else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.3) { withAnimation { app.finishSplash() } }
        }
    }
}

// MARK: - 03 Home

struct HomeView: View {
    @EnvironmentObject var app: AppModel
    @EnvironmentObject var save: SaveStore
    @EnvironmentObject var store: StoreService
    @EnvironmentObject var match: MatchService

    var body: some View {
        ZStack {
            SplitBackground()
            // Floor band with both heroes standing on it (design 03).
            VStack(spacing: 0) {
                Spacer()
                // On short phones the heroes are smaller and further left so they never sit under the
                // buttons on the right (R2-4).
                HStack(alignment: .bottom, spacing: FFLayout.isSmall ? 22 : 46) {
                    HeroImage(hero: .flare, height: FFLayout.isSmall ? 108 : 150)
                    HeroImage(hero: .frost, height: FFLayout.isSmall ? 100 : 140)
                    Spacer()
                }
                .padding(.leading, FFLayout.isSmall ? 96 : 150)
                Rectangle().fill(Color(hex: "#120C18")).frame(height: 30)
                    .overlay(alignment: .top) { Rectangle().fill(FFColor.stoneEdge.opacity(0.6)).frame(height: 2) }
            }
            .ignoresSafeArea()
            HStack(alignment: .top, spacing: 0) {
                VStack(alignment: .leading, spacing: 14) {
                    Button { app.push(.profile) } label: {
                        HStack(spacing: 10) {
                            Text(String(match.playerName.prefix(1)).uppercased())
                                .font(FFFont.display(20)).foregroundStyle(FFColor.warmBackground)
                                .frame(width: 36, height: 36).background(Circle().fill(FFColor.ember))
                            // Name and stars on one line: the name may shrink or truncate, the stars never (R2-4).
                            Text(match.playerName).font(FFFont.name(17)).foregroundStyle(FFColor.snow)
                                .lineLimit(1).minimumScaleFactor(0.8).truncationMode(.tail)
                            Text("★ \(save.totalStars)").font(FFFont.display(17)).foregroundStyle(FFColor.gold)
                                .fixedSize().layoutPriority(1)
                        }
                        .padding(.leading, 6).padding(.trailing, 16).frame(height: 48)
                        .background(Capsule().fill(Color.black.opacity(0.35)))
                    }
                    .accessibilityIdentifier("home.profile")
                    sideButton("bag", "Shop") { app.push(.skins) }.accessibilityIdentifier("home.shop")
                    sideButton("trophy", "Awards") { app.push(.profile) }
                    Spacer()
                }
                .frame(maxHeight: .infinity, alignment: .top)
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 14) {
                    HStack(spacing: 10) {
                        Chip {
                            Image(systemName: "circle.circle.fill").foregroundStyle(FFColor.gold)
                            Text(save.data.coins.formatted()).font(FFFont.display(18)).foregroundStyle(FFColor.snow)
                        }
                        .accessibilityLabel("\(save.data.coins) coins")
                        if !store.isPro {
                            Button("Go Pro") { app.push(.paywall) }
                                .font(FFFont.display(18)).foregroundStyle(FFColor.warmBackground)
                                .padding(.horizontal, 18).frame(height: 44).background(Capsule().fill(FFColor.gold))
                                .accessibilityIdentifier("home.pro")
                        } else {
                            Text("PRO").font(FFFont.display(16)).foregroundStyle(FFColor.warmBackground)
                                .padding(.horizontal, 14).frame(height: 32).background(Capsule().fill(FFColor.gold))
                        }
                        IconButton(systemName: "gearshape.fill", label: "Settings") { app.push(.settings) }
                            .accessibilityIdentifier("home.settings")
                    }
                    Wordmark(size: 44).padding(.vertical, 2)
                    Button { app.push(.worlds) } label: { Label("Play", systemImage: "play.fill") }
                        .buttonStyle(FFButtonStyle(height: 62))
                        .accessibilityIdentifier("home.play")
                    Button { app.push(.onlineHub) } label: { Label("Play online", systemImage: "person.2.fill") }
                        .buttonStyle(FFButtonStyle(fill: FFColor.glacierButton, edge: FFColor.glacierShadow, height: 54))
                        .accessibilityIdentifier("home.online")
                    dailyCard
                }
                .frame(width: FFLayout.isSmall ? 300 : 330)
            }
            .padding(.horizontal, FFLayout.side)
            .padding(.vertical, 16)
        }
    }

    private func sideButton(_ icon: String, _ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: icon).font(.system(size: 20, weight: .semibold)).foregroundStyle(icon == "bag" ? FFColor.gold : FFColor.frost)
                Text(title).font(FFFont.body(13, weight: .semibold)).foregroundStyle(FFColor.snow)
            }
            .frame(width: 64, height: 64)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.black.opacity(0.35)))
        }
    }

    private var dailyCard: some View {
        let level = save.dailyLevel(pro: store.isPro)
        let best = save.data.dailyBest[DailyKey.today]
        return Button { app.push(.daily) } label: {
            HStack(spacing: 12) {
                Image(systemName: "calendar").font(.system(size: 20, weight: .semibold)).foregroundStyle(FFColor.gold)
                    .frame(width: 44, height: 44).background(RoundedRectangle(cornerRadius: 12).fill(Color(hex: "#3A2A10")))
                // Label, level name, time: three lines, no break after the dot (R2-10).
                VStack(alignment: .leading, spacing: 1) {
                    Text("DAILY CHALLENGE").font(FFFont.body(11, weight: .bold)).tracking(1.2).foregroundStyle(FFColor.gold).oneLine()
                    Text(level?.name ?? "").font(FFFont.body(15, weight: .semibold)).foregroundStyle(FFColor.snow).oneLine(0.85)
                    Text(best.map { "Your best today \(formatTime($0)) · \(hoursLeft) h left" } ?? "New level today · \(hoursLeft) h left")
                        .font(FFFont.body(13)).foregroundStyle(FFColor.textSecondary).lineLimit(1)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").foregroundStyle(FFColor.textSecondary)
            }
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.black.opacity(0.4)))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(FFColor.stoneEdge, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("home.daily")
    }

    private var hoursLeft: Int {
        let cal = Calendar.current
        let end = cal.startOfDay(for: Date()).addingTimeInterval(86_400)
        return max(1, Int(end.timeIntervalSinceNow / 3600))
    }
}

// MARK: - Header used by list screens

struct ScreenHeader<Trailing: View>: View {
    @EnvironmentObject var app: AppModel
    let title: String
    @ViewBuilder var trailing: Trailing
    var body: some View {
        HStack(spacing: 16) {
            IconButton(systemName: "chevron.left", label: "Back") { app.pop() }
                .accessibilityIdentifier("back")
            ScreenTitle(text: title)
            Spacer()
            trailing
        }
    }
}

extension ScreenHeader where Trailing == EmptyView {
    init(title: String) { self.title = title; self.trailing = EmptyView() }
}

// MARK: - 04 World map

struct WorldMapView: View {
    @EnvironmentObject var app: AppModel
    @EnvironmentObject var save: SaveStore
    @EnvironmentObject var store: StoreService
    @State private var visibleWorld: Int? = 1

    var body: some View {
        let maxStars = Catalog.shared.levels.count * 3
        VStack(alignment: .leading, spacing: 18) {
            ScreenHeader(title: "Worlds") {
                Chip(fill: FFColor.stone) {
                    Image(systemName: "star").foregroundStyle(FFColor.gold)
                    Text("\(save.totalStars) / \(maxStars)").font(FFFont.display(18)).foregroundStyle(FFColor.snow)
                }
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 16) {
                    ForEach(WorldInfo.all) { w in card(w) }
                }
                .padding(.leading, 56)
                .padding(.trailing, 40)
                .scrollTargetLayout()
            }
            .scrollPosition(id: $visibleWorld)
            .scrollTargetBehavior(.viewAligned)
            .padding(.horizontal, -56)
            HStack(spacing: 6) {
                ForEach(WorldInfo.all) { w in
                    Capsule().fill((visibleWorld ?? 1) == w.number ? FFColor.snow : FFColor.stoneEdge)
                        .frame(width: (visibleWorld ?? 1) == w.number ? 22 : 7, height: 7)
                }
            }
            .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, FFLayout.side)
        .padding(.vertical, 16)
        .background(FFColor.midnight.ignoresSafeArea())
    }

    private var currentWorld: Int {
        for w in WorldInfo.all.reversed() where save.isWorldUnlocked(w.number, pro: store.isPro) && !w.isPro { return w.number }
        return 1
    }

    private func card(_ w: WorldInfo) -> some View {
        let levels = Catalog.shared.levels(inWorld: w.number)
        let unlocked = save.isWorldUnlocked(w.number, pro: store.isPro)
        let here = w.number == currentWorld
        return Button {
            if unlocked { app.push(.levels(w.number)) } else if w.isPro && !levels.isEmpty { app.push(.paywall) }
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    if here {
                        Text("YOU ARE HERE").font(FFFont.body(12, weight: .bold)).foregroundStyle(FFColor.warmBackground)
                            .padding(.horizontal, 10).padding(.vertical, 4).background(Capsule().fill(FFColor.gold))
                    } else if w.isPro {
                        Text("PRO").font(FFFont.body(12, weight: .bold)).foregroundStyle(FFColor.warmBackground)
                            .padding(.horizontal, 10).padding(.vertical, 4).background(Capsule().fill(FFColor.gold))
                    }
                    Spacer()
                }
                Spacer()
                ZStack {
                    Image(systemName: icon(w.number)).font(.system(size: 52, weight: .regular)).foregroundStyle(w.accent.opacity(unlocked ? 1 : 0.35))
                    if !unlocked {
                        Image(systemName: "lock").font(.system(size: 26, weight: .semibold)).foregroundStyle(FFColor.snow).offset(y: 44)
                    }
                }
                .frame(maxWidth: .infinity)
                if !unlocked {
                    Text(lockText(w, levels: levels)).font(FFFont.display(17)).foregroundStyle(FFColor.snow).frame(maxWidth: .infinity).padding(.top, 34)
                }
                Spacer()
                Text(w.name).font(FFFont.display(24)).foregroundStyle(FFColor.snow.opacity(unlocked ? 1 : 0.45)).oneLine()
                Text("World \(w.number) · \(w.short)").font(FFFont.body(14)).foregroundStyle(FFColor.textSecondary).oneLine()
                if unlocked {
                    HStack(spacing: 4) {
                        Image(systemName: "star").foregroundStyle(FFColor.gold)
                        Text("\(save.stars(inWorld: w.number)) / \(levels.count * 3)").font(FFFont.display(17)).foregroundStyle(FFColor.gold)
                    }
                }
            }
            .padding(18)
            .frame(width: 230, height: 262)
            .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(LinearGradient(colors: [w.warm, w.warm.opacity(0.35)], startPoint: .top, endPoint: .bottom)))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(here ? FFColor.gold : w.accent.opacity(0.25), lineWidth: here ? 4 : 1))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("world.\(w.number)")
    }

    private func lockText(_ w: WorldInfo, levels: [Level]) -> String {
        if levels.isEmpty { return "Coming soon" }
        if w.isPro { return "Pro world" }
        return "Need \(Catalog.shared.starsToUnlock[w.number] ?? 0) stars"
    }

    private func icon(_ n: Int) -> String {
        switch n {
        case 1: return "flame"
        case 2: return "snowflake"
        case 3: return "sun.max"
        case 4: return "lightbulb"
        default: return "cloud.bolt"
        }
    }
}

// MARK: - 05 Level select

struct LevelSelectView: View {
    @EnvironmentObject var app: AppModel
    @EnvironmentObject var save: SaveStore
    let world: Int
    @State private var online = false

    var body: some View {
        let info = WorldInfo.named(world)
        let levels = Catalog.shared.levels(inWorld: world)
        let nextId = levels.first { !save.record($0.id).completed && save.isLevelUnlocked($0) }?.id
        VStack(alignment: .leading, spacing: 16) {
            ScreenHeader(title: info.name) {
                HStack(spacing: 0) {
                    toggle("Solo", selected: !online) { online = false }
                    toggle("Online", selected: online) { online = true }
                }
                .padding(4)
                .background(Capsule().fill(FFColor.stone))
                Chip(fill: .clear) {
                    Image(systemName: "star").foregroundStyle(FFColor.gold)
                    Text("\(save.stars(inWorld: world)) / \(levels.count * 3)").font(FFFont.display(18)).foregroundStyle(FFColor.snow)
                }
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: 5), spacing: 14) {
                ForEach(levels, id: \.id) { l in tile(l, next: l.id == nextId) }
                if levels.count < Progression.levelsPerWorld { lockedTile(comingSoon: true) }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, FFLayout.side)
        .padding(.vertical, 16)
        .background(LinearGradient(colors: [Color(hex: "#0C1A30"), FFColor.midnight], startPoint: .top, endPoint: .bottom).ignoresSafeArea())
    }

    private func toggle(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(FFFont.display(17)).foregroundStyle(selected ? FFColor.midnight : FFColor.textSecondary)
                .padding(.horizontal, 18).frame(height: 38)
                .background(Capsule().fill(selected ? FFColor.glacier : .clear))
        }
        .accessibilityIdentifier("levels.\(title.lowercased())")
    }

    @ViewBuilder
    private func tile(_ level: Level, next: Bool) -> some View {
        let rec = save.record(level.id)
        if save.isLevelUnlocked(level) {
            Button {
                if online {
                    app.match.lobbyLevelId = level.id
                    app.push(.onlineHub)
                } else {
                    app.play(level)
                }
            } label: {
                VStack(spacing: 4) {
                    Text(level.id).font(FFFont.display(26)).foregroundStyle(FFColor.snow).oneLine()
                    HStack(spacing: 2) {
                        ForEach(0..<3, id: \.self) { s in
                            Image(systemName: s < rec.stars ? "star.fill" : "star").font(.system(size: 13, weight: .bold))
                                .foregroundStyle(s < rec.stars ? FFColor.gold : FFColor.stoneEdge)
                        }
                    }
                    Text(next ? "Play next" : rec.bestTime.map { formatTime($0) } ?? level.name)
                        .font(FFFont.body(13, weight: next ? .semibold : .regular))
                        .foregroundStyle(next ? FFColor.gold : FFColor.textSecondary).lineLimit(1)
                }
                .frame(maxWidth: .infinity, minHeight: 84)
                .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(FFColor.levelCard))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(next ? FFColor.gold : FFColor.levelCardEdge, lineWidth: next ? 3 : 1))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("level.\(level.id)")
        } else {
            lockedTile(comingSoon: false)
        }
    }

    private func lockedTile(comingSoon: Bool) -> some View {
        VStack(spacing: 4) {
            Image(systemName: comingSoon ? "sparkles" : "lock").font(.system(size: 20, weight: .semibold)).foregroundStyle(comingSoon ? FFColor.textSecondary : FFColor.stoneEdge)
            if comingSoon {
                Text("More levels coming soon").font(FFFont.body(12, weight: .semibold)).foregroundStyle(FFColor.textSecondary)
                    .multilineTextAlignment(.center).padding(.horizontal, 6)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 84)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(FFColor.locked))
        .accessibilityLabel(comingSoon ? "Coming soon" : "Locked")
    }
}

// MARK: - 11 Results

struct ResultsView: View {
    @EnvironmentObject var app: AppModel
    let result: LevelResult
    @State private var shown = false

    var body: some View {
        ZStack {
            SplitBackground()
            HStack {
                HeroImage(hero: .flare, height: 96).padding(.leading, 24)
                Spacer()
                HeroImage(hero: .frost, height: 92).padding(.trailing, 24)
            }
            .frame(maxHeight: .infinity, alignment: .bottom)
            .padding(.bottom, 16)
            FitHeight { VStack(spacing: 12) {
                Text("\(result.levelId) \(result.levelName.uppercased())\(result.partnerName.map { " · WITH \($0.uppercased())" } ?? "")")
                    .font(FFFont.body(15, weight: .semibold)).tracking(1.5).foregroundStyle(FFColor.textSecondary)
                    .oneLine()
                    .accessibilityIdentifier("results.top")
                Text(result.time == 0 ? "Level skipped" : "Level complete!").font(FFFont.display(46)).foregroundStyle(FFColor.snow)
                let earned = result.starFlags.filter { $0 }.count
                HStack(alignment: .bottom, spacing: 18) {
                    ForEach(0..<3, id: \.self) { i in
                        Image(systemName: i < earned ? "star.fill" : "star")
                            .font(.system(size: i == 1 ? 50 : 40, weight: .bold))
                            .foregroundStyle(i < earned ? FFColor.gold : FFColor.stoneEdge)
                            .scaleEffect(shown ? 1 : 0.3)
                            .opacity(shown ? 1 : 0)
                            .animation(.spring(response: 0.4, dampingFraction: 0.55).delay(Double(i) * 0.15), value: shown)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(earned) stars")
                Text("Finish \(mark(result.starFlags[0])) · All gems \(mark(result.starFlags[1])) · Under par \(mark(result.starFlags[2]))")
                    .font(FFFont.body(14, weight: .semibold)).foregroundStyle(FFColor.textSecondary)
                HStack(spacing: 12) {
                    stat(Text(formatTime(result.time)).foregroundColor(FFColor.snow), "par \(formatTime(Double(result.par)))")
                    stat(Text("\(result.gemsFlare)").foregroundColor(FFColor.emberText) + Text(" + ").foregroundColor(FFColor.snow) + Text("\(result.gemsFrost)").foregroundColor(FFColor.frost),
                         result.gemsFlare + result.gemsFrost == result.gemsTotal ? "all gems" : "of \(result.gemsTotal) gems")
                    stat(Text("+\(result.coins)").foregroundColor(FFColor.gold), "coins")
                }
                .frame(maxWidth: 560)
                HStack(spacing: 14) {
                    if result.partnerName != nil {
                        Button("Play again together") { app.backToLobby() }
                            .buttonStyle(.ffOnline)
                            .accessibilityIdentifier("results.again")
                    } else {
                        Button("Replay") { replay() }
                            .buttonStyle(FFButtonStyle(fill: FFColor.stoneLight, edge: FFColor.stone))
                            .accessibilityIdentifier("results.replay")
                    }
                    if let nextId = result.nextLevelId, result.partnerName == nil {
                        Button("Next level") {
                            if let l = Catalog.shared.level(nextId) { app.play(l) }
                        }
                        .buttonStyle(.ffPrimary)
                        .accessibilityIdentifier("results.next")
                    } else {
                        Button("Levels") { app.endGame() }
                            .buttonStyle(.ffPrimary)
                            .accessibilityIdentifier("results.levels")
                    }
                }
                .frame(maxWidth: 560)
                if let partner = result.partnerName {
                    HStack(spacing: 28) {
                        Button("Add \(partner) as friend") { app.match.openGameCenterSettings() }
                        Button("Block") { app.push(.report) }
                        Button("Leave") { app.endGame() }
                    }
                    .font(FFFont.body(15, weight: .semibold)).foregroundStyle(FFColor.textSecondary).underline()
                } else if result.nextLevelId != nil {
                    Button("Back to levels") { app.endGame() }
                        .font(FFFont.body(15, weight: .semibold)).foregroundStyle(FFColor.textSecondary).underline()
                }
            }
            .padding(.horizontal, 120)
            }
            .padding(.vertical, 12)
        }
        .onAppear { shown = true }
    }

    private func mark(_ ok: Bool) -> String { ok ? "✓" : "✗" }

    private func replay() {
        if let l = Catalog.shared.level(result.levelId) { app.play(l) }
    }

    private func stat(_ value: Text, _ label: String) -> some View {
        VStack(spacing: 2) {
            value.font(FFFont.display(28))
            Text(label).font(FFFont.body(14)).foregroundStyle(FFColor.textSecondary)
        }
        .frame(maxWidth: .infinity, minHeight: 74)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.black.opacity(0.45)))
    }
}

// MARK: - 12 World unlocked

struct WorldUnlockedView: View {
    @EnvironmentObject var app: AppModel
    let world: Int
    var body: some View {
        let info = WorldInfo.named(world)
        ZStack {
            LinearGradient(colors: [info.warm, FFColor.midnight], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
            VStack(spacing: 14) {
                Text("NEW WORLD UNLOCKED").font(FFFont.body(14, weight: .bold)).tracking(2).foregroundStyle(FFColor.gold)
                Image(systemName: world == 2 ? "snowflake" : world == 3 ? "sun.max" : "lightbulb")
                    .font(.system(size: 70)).foregroundStyle(info.accent)
                Text(info.name).font(FFFont.display(46)).foregroundStyle(FFColor.snow)
                Text("World \(world) teaches: \(info.teaches.lowercased()).").font(FFFont.body(17)).foregroundStyle(FFColor.textSecondary)
                HStack(spacing: 14) {
                    Button("Later") { app.pop() }
                        .buttonStyle(FFButtonStyle(fill: FFColor.stoneLight, edge: FFColor.stone))
                    Button("Let's go") { app.replaceTop(.levels(world)) }
                        .buttonStyle(.ffOnline)
                        .accessibilityIdentifier("unlocked.go")
                }
                .frame(width: 420)
                .padding(.top, 8)
            }
        }
    }
}
