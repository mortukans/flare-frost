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

    private var small: Bool { FFLayout.isSmall }

    var body: some View {
        ZStack {
            TempleBackground(mood: .split)
            // Floor band with both heroes on lit pedestals (premium P1).
            VStack(spacing: 0) {
                Spacer()
                // Heroes stay left of the buttons on every phone (review R2-4).
                HStack(alignment: .bottom, spacing: small ? 4 : 8) {
                    // iPad: x1.25 on top of the x1.3 UI scale (about x1.6, R3-2).
                    let pad: CGFloat = UIDevice.current.userInterfaceIdiom == .pad ? 1.25 : 1
                    // R4-6: a little smaller on phones so Frost clears Play online and the daily card.
                    heroOnPedestal(.flare, height: (small ? 108 : pad > 1 ? 142 : 126) * pad)
                    heroOnPedestal(.frost, height: (small ? 100 : pad > 1 ? 132 : 116) * pad)
                    Spacer()
                }
                .padding(.leading, small ? 84 : 132)   // R3-10: 20 pt right of the Awards button
                LinearGradient(colors: [Color(hex: "#2A2648"), Color(hex: "#15132A")], startPoint: .top, endPoint: .bottom)
                    .frame(height: small ? 34 : 44)
                    .overlay(alignment: .top) {
                        LinearGradient(colors: [FFColor.ember.opacity(0.7), Color(hex: "#6E6894"), FFColor.glacier.opacity(0.7)], startPoint: .leading, endPoint: .trailing).frame(height: 2)
                    }
            }
            .ignoresSafeArea()
            HStack(alignment: .top, spacing: 0) {
                VStack(alignment: .leading, spacing: 14) {
                    playerChip
                    sideButton("bag", "Shop", badge: shopBadge) { app.push(.skins) }.accessibilityIdentifier("home.shop")
                    sideButton("trophy", "Awards") { app.push(.profile) }
                    Spacer()
                }
                .frame(maxHeight: .infinity, alignment: .top)
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: small ? 10 : 14) {
                    HStack(spacing: 10) {
                        Chip {
                            CoinIcon(size: 22)
                            Text(save.data.coins.formatted()).font(FFFont.display(19)).foregroundStyle(FFColor.snow)
                        }
                        .accessibilityLabel("\(save.data.coins) coins")
                        if !store.isPro {
                            Button { app.push(.paywall) } label: { Label("Pro", systemImage: "crown") }
                                .buttonStyle(.gem(.gold, height: 44))
                                .frame(width: 104)
                                .accessibilityIdentifier("home.pro")
                        } else {
                            Label("PRO", systemImage: "crown.fill").font(FFFont.display(16)).foregroundStyle(Color(hex: "#3A1E00"))
                                .padding(.horizontal, 14).frame(height: 34).background(Capsule().fill(PColor.sunGold))
                        }
                        IconButton(systemName: "gearshape.fill", label: "Settings") { app.push(.settings) }
                            .accessibilityIdentifier("home.settings")
                    }
                    LogoView(size: small ? 40 : 50).padding(.vertical, small ? 0 : 2)
                    Button { app.push(.worlds) } label: {
                        HStack(spacing: 14) {
                            Image(systemName: "play.fill").font(.system(size: 22, weight: .bold))
                            VStack(spacing: 0) {
                                Text("Play").font(FFFont.display(small ? 24 : 28))
                                if let next = nextLevel {
                                    Text("World \(next.world) · Level \(next.id)").font(FFFont.body(13, weight: .semibold)).opacity(0.9)
                                }
                            }
                        }
                    }
                    .buttonStyle(.gem(.fire, height: small ? 60 : 70))
                    .accessibilityIdentifier("home.play")
                    Button { app.push(.onlineHub) } label: { Label("Play online", systemImage: "person.2.fill") }
                        .buttonStyle(.gem(.ice, height: small ? 50 : 56))
                        .accessibilityIdentifier("home.online")
                    dailyCard
                }
                .frame(width: small ? 300 : 330)
            }
            .padding(.horizontal, FFLayout.side)
            .padding(.vertical, small ? 10 : 16)
            // R4-4: on iPad keep the menu in a centred box instead of the screen corners.
            .frame(maxWidth: UIDevice.current.userInterfaceIdiom == .pad ? 940 : .infinity,
                   maxHeight: UIDevice.current.userInterfaceIdiom == .pad ? 640 : .infinity)
        }
    }

    /// First open level not finished yet, else the last one.
    private var nextLevel: Level? {
        Catalog.shared.levels.first { save.isWorldUnlocked($0.world, pro: store.isPro) && save.isLevelUnlocked($0) && !save.record($0.id).completed }
            ?? Catalog.shared.levels.last { save.isWorldUnlocked($0.world, pro: store.isPro) }
    }

    /// Something to collect in the shop: a skin the player can afford.
    private var shopBadge: Bool {
        Skin.all.contains { !save.data.ownedSkins.contains($0.id) && ($0.price ?? Int.max) <= save.data.coins }
    }

    private func heroOnPedestal(_ hero: Hero, height: CGFloat) -> some View {
        // R3-10: the hero's feet rest on the pedestal's top surface (its centre line), not above it.
        let w = height * 0.95
        return VStack(spacing: -(w * 0.15 + (hero == .frost ? height * 0.034 : 0))) {
            HeroArt(hero: hero, height: height, bob: true)
            Pedestal(hero: hero, width: w)
        }
    }

    /// Player chip: avatar (gold frame with a world crown), name in Inter, progress bar, stars.
    private var playerChip: some View {
        Button { app.push(.profile) } label: {
            HStack(spacing: 10) {
                Text(String(match.playerName.prefix(1)).uppercased())
                    .font(FFFont.name(20)).foregroundStyle(.white)
                    .frame(width: 42, height: 42)
                    .background(Circle().fill(LinearGradient(colors: [Color(hex: "#FF8A3D"), Color(hex: "#D9381A")], startPoint: .top, endPoint: .bottom)))
                    .overlay(Circle().strokeBorder(save.hasCrownFrame ? PColor.sunGold : PColor.trimGold.opacity(0.7), lineWidth: save.hasCrownFrame ? 3.5 : 2))
                VStack(alignment: .leading, spacing: 5) {
                    // Name and stars on one line: the name may shrink or truncate, the stars never (R2-4).
                    HStack(spacing: 8) {
                        Text(match.playerName).font(FFFont.name(16)).foregroundStyle(FFColor.snow)
                            .lineLimit(1).minimumScaleFactor(0.8).truncationMode(.tail)
                        Spacer(minLength: 4)
                        HStack(spacing: 3) {
                            StarView(size: 18)
                            Text("\(save.totalStars)").font(FFFont.display(18)).foregroundStyle(PColor.trimGoldLight)
                        }
                        .fixedSize().layoutPriority(1)
                    }
                    // Progress bar. XP and level-ups are not decided yet, so it shows the share of all
                    // stars collected (premium hand-off: keep it static until then).
                    GeometryReader { g in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.black.opacity(0.4))
                            Capsule().fill(LinearGradient(colors: [Color(hex: "#FFC13B"), Color(hex: "#FFE38A")], startPoint: .leading, endPoint: .trailing))
                                .frame(width: max(6, g.size.width * progress))
                        }
                    }
                    .frame(height: 6)
                }
                .frame(width: small ? 130 : 160)
            }
            .padding(.leading, 5).padding(.trailing, 14).padding(.vertical, 5)
            .glassPanel(radius: 30)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("home.profile")
        .accessibilityLabel("\(match.playerName), \(save.totalStars) stars")
    }

    private var progress: CGFloat {
        let all = Catalog.shared.levels.count * 3
        return all > 0 ? CGFloat(save.totalStars) / CGFloat(all) : 0
    }

    private func sideButton(_ icon: String, _ title: String, badge: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: icon).font(.system(size: 21, weight: .semibold)).foregroundStyle(icon == "bag" ? PColor.trimGold : FFColor.frost)
                Text(title).font(FFFont.body(13, weight: .semibold)).foregroundStyle(FFColor.snow)
            }
            .frame(width: 66, height: 66)
            .glassPanel(radius: 20)
            .overlay(alignment: .topTrailing) {
                if badge {
                    Circle().fill(Color(hex: "#FF4D6A")).frame(width: 14, height: 14)
                        .overlay(Circle().stroke(Color(hex: "#1C1A38"), lineWidth: 2)).offset(x: 4, y: -4)
                        .accessibilityLabel("New")
                }
            }
        }
        .buttonStyle(.plain)
    }

    private var dailyCard: some View {
        let level = save.dailyLevel(pro: store.isPro)
        let best = save.data.dailyBest[DailyKey.today]
        return Button { app.push(.daily) } label: {
            HStack(spacing: 12) {
                // Time ring: the share of today that is left.
                ZStack {
                    Circle().stroke(Color.black.opacity(0.35), lineWidth: 4)
                    Circle().trim(from: 0, to: CGFloat(hoursLeft) / 24).stroke(PColor.sunGold, style: StrokeStyle(lineWidth: 4, lineCap: .round)).rotationEffect(.degrees(-90))
                    Image(systemName: "clock").font(.system(size: 17, weight: .semibold)).foregroundStyle(FFColor.snow)
                }
                .frame(width: 42, height: 42)
                // Label, level name, time: no break after the dot (R2-10).
                VStack(alignment: .leading, spacing: 1) {
                    Text(small ? "DAILY · \(hoursLeft) H LEFT" : "DAILY CHALLENGE · \(hoursLeft) H LEFT").font(FFFont.body(11, weight: .bold)).tracking(1.2).foregroundStyle(PColor.trimGold).oneLine()
                    Text(level?.name ?? "").font(FFFont.display(18)).foregroundStyle(FFColor.snow).oneLine(0.85)
                    if let best { Text("Your best today \(formatTime(best))").font(FFFont.body(12)).foregroundStyle(FFColor.textSecondary).oneLine() }
                }
                Spacer(minLength: 0)
                HStack(spacing: 4) {
                    CoinIcon(size: 16)
                    Text("+\(Progression.coinsPerLevel)").font(FFFont.display(15)).foregroundStyle(FFColor.snow)
                }
                .padding(.horizontal, 10).frame(height: 30)
                .background(Capsule().fill(Color.black.opacity(0.35)))
                .overlay(Capsule().strokeBorder(PColor.trimGold.opacity(0.4), lineWidth: 1))
            }
            .padding(10)
            .glassPanel(radius: 20)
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
    @State private var selected: Int?
    @State private var chestOpened: Int?

    var body: some View {
        let maxStars = Catalog.shared.levels.count * 3
        let sel = selected ?? currentWorld
        ZStack {
            TempleBackground(mood: .split)
            VStack(alignment: .leading, spacing: 10) {
                ScreenHeader(title: "Worlds") {
                    Chip {
                        StarView(size: 22)
                        Text("\(save.totalStars) / \(maxStars)").font(FFFont.display(20)).foregroundStyle(FFColor.snow)
                    }
                }
                GeometryReader { geo in
                    let pts = points(in: geo.size)
                    let d = medallionSize(geo.size)
                    let lw = labelWidth(geo.size)
                    ZStack {
                        pathView(pts)
                        ForEach(Array(WorldInfo.all.enumerated()), id: \.offset) { i, w in
                            medallion(w, size: d, labelWidth: lw, selected: w.number == sel)
                                .position(x: pts[i].x, y: pts[i].y + Self.labelH / 2)
                        }
                    }
                }
                bottomPanel(WorldInfo.named(sel))
            }
            .padding(.horizontal, FFLayout.side)
            .padding(.vertical, 12)
        }
    }

    private var currentWorld: Int {
        for w in WorldInfo.all.reversed() where save.isWorldUnlocked(w.number, pro: store.isPro) && !w.isPro { return w.number }
        return 1
    }

    /// Label block under a medallion: name + two short lines (R3-3).
    private static let labelH: CGFloat = 66

    private func medallionSize(_ s: CGSize) -> CGFloat { max(56, min(s.width / 6.4, 112, (s.height - Self.labelH) / 1.75)) }

    /// R3-3: medallions staggered low, high, low, high, mid along a winding path, as in the board.
    /// The top keeps room for the heroes standing on the current world, the bottom for the labels.
    private func points(in s: CGSize) -> [CGPoint] {
        let n = WorldInfo.all.count
        let d = medallionSize(s)
        let top = d * 0.86, bottom = s.height - d / 2 - Self.labelH
        let range = max(0, bottom - top)
        let ys: [CGFloat] = [0.85, 0.15, 0.7, 0.0, 0.45]
        return (0..<n).map { i in
            let x = d / 2 + 6 + (s.width - d - 12) * CGFloat(i) / CGFloat(n - 1)
            return CGPoint(x: x, y: top + range * ys[i % ys.count])
        }
    }

    /// Room for one label: the space between two medallion centres minus 8 pt.
    private func labelWidth(_ s: CGSize) -> CGFloat {
        let d = medallionSize(s)
        return (s.width - d - 12) / CGFloat(WorldInfo.all.count - 1) - 8
    }

    /// Solid gold path between opened worlds, dotted beyond.
    private func pathView(_ pts: [CGPoint]) -> some View {
        let opened = WorldInfo.all.filter { save.isWorldUnlocked($0.number, pro: store.isPro) && !$0.isPro }.count
        return ZStack {
            ForEach(0..<(pts.count - 1), id: \.self) { i in
                let a = pts[i], b = pts[i + 1]
                let lit = i + 1 < opened
                Path { p in
                    p.move(to: a)
                    p.addQuadCurve(to: b, control: CGPoint(x: (a.x + b.x) / 2, y: min(a.y, b.y) - 50))
                }
                .stroke(lit ? PColor.trimGold.opacity(0.85) : PColor.trimGold.opacity(0.55),
                        style: StrokeStyle(lineWidth: lit ? 6 : 5, lineCap: .round, dash: lit ? [] : [2, 14]))
                .shadow(color: lit ? PColor.sunGold.opacity(0.6) : .clear, radius: 8)
            }
        }
        .accessibilityHidden(true)
    }

    private func medallion(_ w: WorldInfo, size d: CGFloat, labelWidth lw: CGFloat, selected: Bool) -> some View {
        let levels = Catalog.shared.levels(inWorld: w.number)
        let unlocked = save.isWorldUnlocked(w.number, pro: store.isPro)
        let here = w.number == currentWorld
        let colors: [Color] = {
            switch w.number {
            case 1: return [Color(hex: "#FF8A4A"), Color(hex: "#C8400F"), Color(hex: "#7A1E06")]
            case 2: return [Color(hex: "#8EDCFF"), Color(hex: "#2E95E8"), Color(hex: "#1660B0")]
            case 3: return [Color(hex: "#6A5A44"), Color(hex: "#3A2E20"), Color(hex: "#221A12")]
            case 4: return [Color(hex: "#6A4AA8"), Color(hex: "#3A2470"), Color(hex: "#1E1240")]
            default: return [Color(hex: "#9AA6D8"), Color(hex: "#5A64A0"), Color(hex: "#2E3466")]
            }
        }()
        return Button {
            if selected, unlocked { app.push(.levels(w.number)) }
            else { withAnimation(.easeOut(duration: 0.2)) { self.selected = w.number } }
        } label: {
            VStack(spacing: 4) {
                ZStack {
                    Circle().fill(RadialGradient(colors: colors, center: UnitPoint(x: 0.4, y: 0.3), startRadius: 2, endRadius: d * 0.7))
                    Circle().strokeBorder(unlocked || w.isPro ? PColor.trimGold : FFColor.stoneEdge, lineWidth: unlocked ? 5 : 4)
                    // R3-3: locked worlds keep their own icon, dimmed, with a small lock badge.
                    Image(systemName: icon(w.number))
                        .font(.system(size: d * 0.36, weight: .semibold))
                        .foregroundStyle(.white.opacity(unlocked ? 0.95 : 0.4))
                }
                .frame(width: d, height: d)
                .overlay(alignment: .bottomTrailing) {
                    if !unlocked {
                        Image(systemName: "lock.fill")
                            .font(.system(size: d * 0.13, weight: .bold)).foregroundStyle(FFColor.snow)
                            .frame(width: d * 0.3, height: d * 0.3)
                            .background(Circle().fill(FFColor.stone).overlay(Circle().strokeBorder(FFColor.stoneEdge, lineWidth: 2)))
                            .offset(x: -d * 0.02, y: -d * 0.02)
                    }
                }
                .shadow(color: selected ? (w.number == 1 ? FFColor.ember : FFColor.glacier).opacity(0.7) : .black.opacity(0.4), radius: selected ? 18 : 8)
                .overlay(alignment: .topTrailing) {
                    if w.isPro {
                        Text("PRO").font(FFFont.body(11, weight: .bold)).foregroundStyle(FFColor.warmBackground)
                            .padding(.horizontal, 8).padding(.vertical, 3).background(Capsule().fill(PColor.sunGold))
                            .offset(x: 6, y: -4)
                    }
                }
                .overlay(alignment: .top) {
                    if here {
                        HStack(spacing: -6) {
                            HeroArt(hero: .flare, mood: .happy, height: d * 0.5, glow: false, bob: true)
                            HeroArt(hero: .frost, mood: .happy, height: d * 0.48, glow: false, bob: true)
                        }
                        .offset(y: -d * 0.36)
                    }
                }
                Text(w.name).font(FFFont.display(min(20, d * 0.2))).goldTitle([FFColor.snow, FFColor.snow.opacity(unlocked ? 1 : 0.6)]).oneLine(0.6)
                    .frame(width: lw)
                Text(subtitle(w, levels: levels, unlocked: unlocked, here: here))
                    .font(FFFont.body(min(14, d * 0.13))).foregroundStyle(w.isPro ? PColor.sunGold : (unlocked ? PColor.trimGold : FFColor.textSecondary))
                    .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.7)
                    .frame(width: lw)
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("world.\(w.number)")
        .accessibilityLabel("\(w.name), \(subtitle(w, levels: levels, unlocked: unlocked, here: here))")
    }

    private func subtitle(_ w: WorldInfo, levels: [Level], unlocked: Bool, here: Bool) -> String {
        if levels.isEmpty { return w.isPro ? "Pro\ncoming soon" : "Coming soon" }
        if !unlocked { return w.isPro ? "Pro world" : "Need \(Catalog.shared.starsToUnlock[w.number] ?? 0) stars" }
        let s = "★ \(save.stars(inWorld: w.number)) / \(save.maxStars(inWorld: w.number))"
        return here ? s + "\nYou are here" : s
    }

    /// World name, what it teaches, the stars bar with the chest, and Enter.
    private func bottomPanel(_ w: WorldInfo) -> some View {
        let unlocked = save.isWorldUnlocked(w.number, pro: store.isPro)
        let stars = save.stars(inWorld: w.number), maxS = save.maxStars(inWorld: w.number)
        return HStack(spacing: 18) {
            VStack(alignment: .leading, spacing: 1) {
                Text("WORLD \(w.number)").font(FFFont.body(12, weight: .bold)).tracking(1.5).foregroundStyle(w.number == 1 ? FFColor.emberText : FFColor.frost)
                Text(w.name).font(FFFont.display(24)).foregroundStyle(FFColor.snow).oneLine()
                Text(w.teaches).font(FFFont.body(12)).foregroundStyle(FFColor.textSecondary).lineLimit(2).fixedSize(horizontal: false, vertical: true)
            }
            .frame(width: FFLayout.isSmall ? 160 : 200, alignment: .leading)
            if maxS > 0 {
                VStack(alignment: .leading, spacing: 6) {
                    Text(chestText(w.number, stars: stars, maxS: maxS)).font(FFFont.body(13, weight: .semibold)).foregroundStyle(PColor.trimGold).oneLine(0.7)
                    WorldStarsBar(world: w.number, stars: stars, maxStars: maxS, compact: true, opened: $chestOpened)
                }
            } else {
                Spacer(minLength: 0)
            }
            Button { if unlocked { app.push(.levels(w.number)) } else if w.isPro && maxS > 0 { app.push(.paywall) } } label: {
                Label(unlocked ? "Enter" : (w.isPro && maxS > 0 ? "Go Pro" : "Locked"), systemImage: unlocked ? "play.fill" : "lock.fill")
            }
            .buttonStyle(.gem(unlocked ? (w.number == 1 ? .fire : .ice) : (w.isPro && maxS > 0 ? .gold : .glass), height: 52))
            .frame(width: FFLayout.isSmall ? 130 : 170)
            .disabled(!unlocked && !(w.isPro && maxS > 0))
            .accessibilityIdentifier("worlds.enter")
        }
        .padding(.horizontal, 18).padding(.vertical, 12)
        .glassPanel(radius: 24)
    }

    private func chestText(_ world: Int, stars: Int, maxS: Int) -> String {
        if save.data.claimedChests.contains(world) { return "\(stars) / \(maxS) stars · chest opened" }
        if maxS < Progression.chestStars { return "\(stars) / \(maxS) stars" }
        return "\(stars) / \(maxS) stars · chest at \(Progression.chestStars)"
    }

    private func icon(_ n: Int) -> String {
        switch n {
        case 1: return "flame"
        case 2: return "snowflake"
        case 3: return "gearshape.2"
        case 4: return "eye"
        default: return "bolt"
        }
    }
}

/// A world's stars bar with its rewards: checkpoint at half, chest at 10 stars, crown at all stars
/// (premium P2/P3). Tapping a ready chest opens it.
struct WorldStarsBar: View {
    @EnvironmentObject var save: SaveStore
    let world: Int
    let stars: Int
    let maxStars: Int
    var compact = false
    @Binding var opened: Int?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulse = false

    var body: some View {
        GeometryReader { geo in
            let markerSize: CGFloat = compact ? 30 : 40
            let w = max(1, geo.size.width - markerSize - 8)   // bar length; the crown sits after it
            let f = maxStars > 0 ? CGFloat(stars) / CGFloat(maxStars) : 0
            ZStack(alignment: .leading) {
                Capsule().fill(Color.black.opacity(0.35)).frame(width: w, height: compact ? 12 : 16)
                Capsule().fill(LinearGradient(colors: world == 2 ? [Color(hex: "#5BC8FF"), Color(hex: "#B8ECFF")] : [Color(hex: "#FFC13B"), Color(hex: "#FFE38A")], startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(compact ? 12 : 16, w * f), height: compact ? 12 : 16)
                    .shadow(color: (world == 2 ? FFColor.glacier : PColor.sunGold).opacity(0.5), radius: 6)
                // Checkpoint at half.
                marker(icon: "checkmark", fill: stars * 2 >= maxStars ? Color(hex: "#5A5480") : Color(hex: "#2C2A55"), size: markerSize)
                    .position(x: w * 0.5, y: geo.size.height / 2)
                    .accessibilityLabel("Halfway checkpoint")
                if maxStars >= Progression.chestStars {
                    let ready = save.chestReady(world: world)
                    let claimed = save.data.claimedChests.contains(world)
                    Button {
                        if let coins = save.claimChest(world: world) {
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.5)) { opened = world }
                            UINotificationFeedbackGenerator().notificationOccurred(.success)
                            _ = coins
                        }
                    } label: {
                        marker(icon: claimed ? "shippingbox.and.arrow.backward.fill" : "shippingbox.fill", fill: claimed ? Color(hex: "#5A5480") : PColor.sunGold, size: markerSize, dark: !claimed)
                            .scaleEffect(ready && pulse && !reduceMotion ? 1.12 : 1)
                            .shadow(color: ready ? PColor.sunGold.opacity(0.8) : .clear, radius: ready ? 10 : 0)
                    }
                    .buttonStyle(.plain)
                    .disabled(!ready)
                    .position(x: w * CGFloat(Progression.chestStars) / CGFloat(maxStars), y: geo.size.height / 2)
                    .accessibilityLabel(claimed ? "Chest opened" : (ready ? "Open chest: \(Progression.chestCoins) coins" : "Chest at \(Progression.chestStars) stars"))
                    .accessibilityIdentifier("chest.\(world)")
                    .overlay {
                        if opened == world {
                            HStack(spacing: 4) { CoinIcon(size: 16); Text("+\(Progression.chestCoins)").font(FFFont.display(16)).foregroundStyle(PColor.sunGold) }
                                .padding(.horizontal, 8).padding(.vertical, 3).glassPanel(radius: 12)
                                .position(x: w * CGFloat(Progression.chestStars) / CGFloat(maxStars), y: -14)
                                .transition(.scale.combined(with: .opacity))
                        }
                    }
                }
                marker(icon: "crown.fill", fill: save.hasCrown(world: world) ? PColor.sunGold : Color(hex: "#7A4FD0"), size: markerSize, dark: save.hasCrown(world: world))
                    .position(x: geo.size.width - markerSize / 2, y: geo.size.height / 2)
                    .accessibilityLabel(save.hasCrown(world: world) ? "Crown earned: gold profile frame" : "Crown at all stars: a gold profile frame")
            }
        }
        .frame(height: compact ? 34 : 44)
        .onAppear { if !reduceMotion { withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true)) { pulse = true } } }
    }

    private func marker(icon: String, fill: Color, size: CGFloat, dark: Bool = false) -> some View {
        Image(systemName: icon).font(.system(size: size * 0.42, weight: .bold))
            .foregroundStyle(dark ? Color(hex: "#3A1E00") : .white)
            .frame(width: size, height: size)
            .background(RoundedRectangle(cornerRadius: size * 0.28, style: .continuous).fill(fill))
            .overlay(RoundedRectangle(cornerRadius: size * 0.28, style: .continuous).strokeBorder(.white.opacity(0.35), lineWidth: 1.5))
    }
}

// MARK: - 05 Level select

struct LevelSelectView: View {
    @EnvironmentObject var app: AppModel
    @EnvironmentObject var save: SaveStore
    let world: Int
    @State private var online = false
    @State private var chestOpened: Int?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulse = false

    var body: some View {
        let info = WorldInfo.named(world)
        let levels = Catalog.shared.levels(inWorld: world)
        let nextId = levels.first { !save.record($0.id).completed && save.isLevelUnlocked($0) }?.id
        ZStack {
            TempleBackground(mood: world == 1 ? .split : .cold)
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 16) {
                    IconButton(systemName: "chevron.left", label: "Back") { app.pop() }
                        .accessibilityIdentifier("back")
                    VStack(alignment: .leading, spacing: 0) {
                        Text("WORLD \(world)").font(FFFont.body(13, weight: .bold)).tracking(1.8).foregroundStyle(world == 1 ? FFColor.emberText : FFColor.frost)
                        ScreenTitle(text: info.name)
                    }
                    Spacer()
                    // C2: who you play in solo; tap to switch (the buddy plays the other hero).
                    if !online {
                        let me = save.settings.soloHero
                        Button { save.update { $0.settings.soloHero = me.other; $0.settings.heroChosen = true } } label: {
                            // Full "You: Flare · Buddy: Frost" when there is room, else "You: Flare"; never "…".
                            ViewThatFits(in: .horizontal) {
                                heroChip(me, showBuddy: !FFLayout.isSmall)
                                heroChip(me, showBuddy: false)
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("levels.hero")
                    }
                    if !levels.contains(where: \.isTall) {   // tall levels are solo only for now
                        HStack(spacing: 0) {
                            toggle("Solo", selected: !online) { online = false }
                            toggle("Online", selected: online) { online = true }
                        }
                        .padding(4)
                        .glassPanel(radius: 24)
                        .fixedSize()
                    }
                }
                FitHeight {
                    VStack(spacing: 14) {
                        // R3-4: the row runs the full screen width (content inset = side margin) and is not
                        // clipped, so tiles peek at the edges and the "Play next" glow fades out softly.
                        // 15 levels do not fit: open scrolled to the next level to play.
                        ScrollViewReader { proxy in
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 16) {
                                    ForEach(levels, id: \.id) { l in tile(l, next: l.id == nextId).id(l.id) }
                                    if levels.count < Progression.levelsPerWorld { comingSoonTile }
                                }
                                .padding(.vertical, 24).padding(.horizontal, FFLayout.side)
                            }
                            .onAppear { if let nextId { proxy.scrollTo(nextId, anchor: .center) } }
                        }
                        .scrollClipDisabled()
                        .padding(.horizontal, -FFLayout.side)
                        .padding(.vertical, -12)
                        Spacer(minLength: 0)
                        starsPanel(levels: levels)
                    }
                }
            }
            .padding(.horizontal, FFLayout.side)
            .padding(.vertical, 12)
        }
        .onAppear { if !reduceMotion { withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true)) { pulse = true } } }
    }

    private var tileSize: CGFloat { FFLayout.isSmall ? 118 : 150 }

    private func heroChip(_ me: Hero, showBuddy: Bool) -> some View {
        HStack(spacing: 6) {
            Text("You: ").foregroundColor(FFColor.textSecondary) + Text(me.displayName).foregroundColor(me.textColor).bold()
            if showBuddy {
                Text("· Buddy: ").foregroundColor(FFColor.textSecondary) + Text(me.other.displayName).foregroundColor(me.other.textColor).bold()
            }
            Image(systemName: "arrow.left.arrow.right").foregroundStyle(FFColor.snow)
        }
        .font(FFFont.body(14)).lineLimit(1).fixedSize()
        .padding(.horizontal, 14).frame(height: 40)
        .glassPanel(radius: 20)
    }

    private func toggle(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(FFFont.display(18)).foregroundStyle(selected ? .white : FFColor.textSecondary)
                .padding(.horizontal, 20).frame(height: 40)
                .background(Capsule().fill(selected ? LinearGradient(colors: [Color(hex: "#8EDCFF"), Color(hex: "#2E95E8")], startPoint: .top, endPoint: .bottom) : LinearGradient(colors: [.clear], startPoint: .top, endPoint: .bottom)))
        }
        .accessibilityIdentifier("levels.\(title.lowercased())")
    }

    private var tileColors: [Color] {
        world == 1 ? [Color(hex: "#C8541E"), Color(hex: "#8A2A0C"), Color(hex: "#5A1A08")]
                   : [Color(hex: "#5AA8E8"), Color(hex: "#1E5AA8"), Color(hex: "#123A78")]
    }

    @ViewBuilder
    private func tile(_ level: Level, next: Bool) -> some View {
        let rec = save.record(level.id)
        let shape = RoundedRectangle(cornerRadius: 26, style: .continuous)
        if save.isLevelUnlocked(level) {
            Button {
                if online {
                    app.match.lobbyLevelId = level.id
                    app.push(.onlineHub)
                } else {
                    app.play(level)
                }
            } label: {
                VStack(spacing: 8) {
                    Text(level.id).font(FFFont.display(tileSize * 0.26)).foregroundStyle(FFColor.snow)
                        .shadow(color: .black.opacity(0.35), radius: 0, y: 3).oneLine()
                    HStack(spacing: 2) {
                        ForEach(0..<3, id: \.self) { i in StarView(filled: i < rec.stars, size: i == 1 ? tileSize * 0.2 : tileSize * 0.17) }
                    }
                    if next {
                        Text("Play next").font(FFFont.display(tileSize * 0.13)).foregroundStyle(PColor.trimGoldLight).oneLine()
                    } else if let t = rec.bestTime {
                        Label(formatTime(t), systemImage: "clock").font(FFFont.body(tileSize * 0.11, weight: .semibold)).foregroundStyle(FFColor.snow).oneLine()
                    } else {
                        Text(level.name).font(FFFont.body(tileSize * 0.1)).foregroundStyle(FFColor.textSecondary).oneLine(0.7)
                    }
                }
                .padding(8)
                .frame(width: tileSize, height: tileSize * 0.98)
                .background(shape.fill(LinearGradient(colors: tileColors, startPoint: .top, endPoint: .bottom)))
                .overlay(shape.fill(LinearGradient(colors: [.white.opacity(0.18), .clear], startPoint: .top, endPoint: .center)))
                .overlay(shape.strokeBorder(next ? PColor.trimGoldLight : .white.opacity(0.22), lineWidth: next ? 5 : 1.5))
                .shadow(color: next ? PColor.sunGold.opacity(pulse ? 0.75 : 0.4) : .black.opacity(0.4), radius: next ? 16 : 8, y: next ? 0 : 6)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("level.\(level.id)")
            .accessibilityLabel("\(level.id) \(level.name), \(rec.stars) stars\(next ? ", play next" : "")")
        } else {
            VStack(spacing: 6) {
                Text(level.id).font(FFFont.display(tileSize * 0.22)).foregroundStyle(FFColor.textSecondary.opacity(0.6))
                Image(systemName: "lock.fill").font(.system(size: tileSize * 0.16)).foregroundStyle(FFColor.textSecondary.opacity(0.6))
            }
            .frame(width: tileSize, height: tileSize * 0.98)
            .background(shape.fill(Color.black.opacity(0.35)))
            .overlay(shape.strokeBorder(.white.opacity(0.08), lineWidth: 1))
            .accessibilityLabel("\(level.id) locked")
        }
    }

    private var comingSoonTile: some View {
        VStack(spacing: 8) {
            Image(systemName: "sparkle").font(.system(size: tileSize * 0.16)).foregroundStyle(FFColor.frost)
            Text("More levels coming soon").font(FFFont.body(tileSize * 0.11, weight: .semibold)).foregroundStyle(FFColor.textSecondary)
                .multilineTextAlignment(.center).padding(.horizontal, 10)
        }
        .frame(width: tileSize, height: tileSize * 0.98)
        .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(FFColor.frost.opacity(0.45), style: StrokeStyle(lineWidth: 2.5, dash: [9, 7])))
        .accessibilityLabel("More levels coming soon")
    }

    private func starsPanel(levels: [Level]) -> some View {
        let stars = save.stars(inWorld: world), maxS = levels.count * 3
        return HStack(spacing: 16) {
            StarView(size: 40)
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("World stars").font(FFFont.body(17, weight: .semibold)).foregroundStyle(FFColor.snow)
                    Spacer()
                    Text("\(stars) / \(maxS)").font(FFFont.display(18)).foregroundStyle(PColor.trimGold)
                }
                WorldStarsBar(world: world, stars: stars, maxStars: maxS, opened: $chestOpened)
            }
            (Text(maxS >= Progression.chestStars ? "Chest at \(Progression.chestStars) stars: " : "")
             + Text(maxS >= Progression.chestStars ? "\(Progression.chestCoins) coins" : "").foregroundColor(PColor.trimGold).bold()
             + Text(maxS >= Progression.chestStars ? ". " : "") + Text("Crown at \(maxS): a frame for your profile."))
                .font(FFFont.body(13)).foregroundStyle(FFColor.textSecondary)
                .lineLimit(3).fixedSize(horizontal: false, vertical: true)
                .frame(width: FFLayout.isSmall ? 150 : 210, alignment: .leading)
        }
        .padding(.horizontal, 18).padding(.vertical, 12)
        .glassPanel(radius: 24)
    }
}

// MARK: - 11 Results

struct ResultsView: View {
    @EnvironmentObject var app: AppModel
    @EnvironmentObject var save: SaveStore
    @EnvironmentObject var store: StoreService
    let result: LevelResult
    @State private var shown = false
    @State private var doubled = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let earned = result.starFlags.filter { $0 }.count
        let small = FFLayout.isCompactResults  // iPhones: everything must fit in 375 to 440 pt of height.
        ZStack {
            TempleBackground(mood: .split, particles: false)
            Sunburst().fill(PColor.trimGold.opacity(0.10)).rotationEffect(.degrees(shown && !reduceMotion ? 8 : 0))
                .animation(reduceMotion ? nil : .linear(duration: 20).repeatForever(autoreverses: false), value: shown)
                .ignoresSafeArea()
            if earned > 0 { Confetti(running: !reduceMotion).ignoresSafeArea() }
            // Happy heroes on pedestals at the sides (premium P5).
            HStack(alignment: .bottom) {
                VStack(spacing: -8) { HeroArt(hero: .flare, mood: .happy, height: 110, bob: true); Pedestal(hero: .flare, width: 110) }
                Spacer()
                VStack(spacing: -8) { HeroArt(hero: .frost, mood: .happy, height: 104, bob: true); Pedestal(hero: .frost, width: 110) }
            }
            .padding(.horizontal, 20)
            .frame(maxHeight: .infinity, alignment: .bottom)
            .padding(.bottom, 8)
            FitHeight { VStack(spacing: small ? 6 : 12) {
                Text("\(result.levelId) \(result.levelName.uppercased())\(result.partnerName.map { " · WITH \($0.uppercased())" } ?? "")")
                    .font(FFFont.body(15, weight: .semibold)).tracking(2).foregroundStyle(FFColor.textSecondary)
                    .oneLine()
                    .accessibilityIdentifier("results.top")
                // Ribbon title.
                Text(result.time == 0 ? "Level skipped" : "Level complete!")
                    .font(FFFont.display(small ? 28 : 40)).foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.3), radius: 0, y: 3)
                    .padding(.horizontal, small ? 24 : 34).padding(.vertical, small ? 3 : 6)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(LinearGradient(colors: [Color(hex: "#FFA162"), Color(hex: "#F2601F"), Color(hex: "#C9400F")], startPoint: .top, endPoint: .bottom))
                            .shadow(color: Color(hex: "#7E2406"), radius: 0, y: 5)
                            .shadow(color: FFColor.ember.opacity(0.5), radius: 14, y: 8)
                    )
                    .oneLine(0.7)
                HStack(alignment: .bottom, spacing: 14) {
                    ForEach(0..<3, id: \.self) { i in
                        StarView(filled: i < earned, size: small ? (i == 1 ? 52 : 42) : (i == 1 ? 74 : 60))
                            .scaleEffect(shown ? 1 : 0.3)
                            .opacity(shown ? 1 : 0)
                            .animation(reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.55).delay(Double(i) * 0.15), value: shown)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(earned) stars")
                HStack(spacing: 12) {
                    card(icon: AnyView(Image(systemName: "clock").font(.system(size: 18, weight: .semibold)).foregroundStyle(FFColor.snow)),
                         value: Text(formatTime(result.time)).foregroundColor(FFColor.snow),
                         label: "\(result.starFlags[2] ? "under par" : "par") \(formatTime(Double(result.par)))")
                    card(icon: AnyView(HStack(spacing: 2) { GemIcon(hero: .flare, size: 18) }),
                         value: Text("\(result.gemsFlare) ").foregroundColor(FFColor.snow) + Text("+ \(result.gemsFrost)").foregroundColor(FFColor.snow),
                         label: result.gemsFlare + result.gemsFrost == result.gemsTotal ? "all gems" : "of \(result.gemsTotal) gems",
                         trailing: AnyView(GemIcon(hero: .frost, size: 18)))
                    card(icon: AnyView(CoinIcon(size: 24)), value: Text("+\(result.coins * (doubled ? 2 : 1))").foregroundColor(PColor.trimGoldLight), label: "coins", gold: true)
                }
                .frame(maxWidth: 560)
                if canDouble {
                    // Designer R5: full-width secondary button under the cards, coin ×2 and an "Ad" tag, never orange.
                    Button {
                        Ads.shared.showRewarded { ok in
                            guard ok, !doubled else { return }
                            save.update { $0.coins += result.coins }
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.6)) { doubled = true }
                        }
                    } label: {
                        HStack(spacing: 8) {
                            CoinIcon(size: 22)
                            Text("×2  Double coins").font(FFFont.display(18))
                            if !store.isPro { AdTag() }
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.gem(.glass, height: small ? 36 : 44))
                    .frame(maxWidth: 560)
                    .accessibilityIdentifier("results.double")
                }
                HStack(spacing: 14) {
                    if result.partnerName != nil {
                        Button { app.backToLobby() } label: { Label("Play again together", systemImage: "arrow.counterclockwise") }
                            .buttonStyle(.gem(.ice))
                            .accessibilityIdentifier("results.again")
                    } else {
                        Button { leave { replay() } } label: { Label("Replay", systemImage: "arrow.counterclockwise") }
                            .buttonStyle(.gem(.glass))
                            .accessibilityIdentifier("results.replay")
                    }
                    if let nextId = result.nextLevelId, result.partnerName == nil {
                        Button { leave { if let l = Catalog.shared.level(nextId) { app.play(l) } } } label: { Label("Next level", systemImage: "forward.end.fill") }
                            .buttonStyle(.gem(.fire))
                            .accessibilityIdentifier("results.next")
                    } else {
                        Button { leave { app.endGame() } } label: { Label("Levels", systemImage: "square.grid.2x2.fill") }
                            .buttonStyle(.gem(.fire))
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
                    .font(FFFont.body(15, weight: .semibold)).foregroundStyle(FFColor.textSecondary)
                } else if result.nextLevelId != nil {
                    Button("Back to levels") { leave { app.endGame() } }
                        .font(FFFont.body(15, weight: .semibold)).foregroundStyle(FFColor.textSecondary)
                }
            }
            .padding(.horizontal, 130)
            }
            .padding(.vertical, 10)
        }
        .onAppear { shown = true }
    }

    private var canDouble: Bool { result.partnerName == nil && result.time > 0 && result.coins > 0 && !doubled }

    /// Leaving results: an interstitial may play first (every 3rd solo level, at most every 4 min; never online or Pro).
    private func leave(_ next: @escaping () -> Void) {
        Ads.shared.showInterstitialIfDue(online: result.partnerName != nil || store.isPro, then: next)
    }

    private func replay() {
        if let l = Catalog.shared.level(result.levelId) { app.play(l) }
    }

    private func card(icon: AnyView, value: Text, label: String, gold: Bool = false, trailing: AnyView? = nil) -> some View {
        VStack(spacing: 2) {
            HStack(spacing: 8) {
                icon
                value.font(FFFont.display(FFLayout.isCompactResults ? 22 : 28))
                if let trailing { trailing }
            }
            Text(label).font(FFFont.body(14)).foregroundStyle(FFColor.textSecondary)
        }
        .frame(maxWidth: .infinity, minHeight: FFLayout.isCompactResults ? 56 : 74)
        .glassPanel(radius: 20)
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(gold ? PColor.trimGold.opacity(0.8) : .clear, lineWidth: 2))
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(gold ? PColor.sunGold.opacity(0.10) : .clear))
    }
}

/// Light rays from the centre behind the stars.
struct Sunburst: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let c = CGPoint(x: r.midX, y: r.height * 0.36)
        let len = max(r.width, r.height)
        for i in 0..<18 {
            let a = CGFloat(i) / 18 * 2 * .pi   // CGFloat: the older Xcode on Intel Macs cannot choose a cos() for Double here
            let a1 = a - 0.07, a2 = a + 0.07
            p.move(to: c)
            p.addLine(to: CGPoint(x: c.x + cos(a1) * len, y: c.y + sin(a1) * len))
            p.addLine(to: CGPoint(x: c.x + cos(a2) * len, y: c.y + sin(a2) * len))
            p.closeSubpath()
        }
        return p
    }
}

/// Confetti in fire, ice and gold colours, falling once. Shows its end state with Reduce Motion.
struct Confetti: View {
    var running: Bool
    @State private var start = Date()
    var body: some View {
        TimelineView(.animation(paused: !running)) { tl in
            Canvas { ctx, size in
                let t = running ? tl.date.timeIntervalSince(start) : 6
                let colors: [Color] = [Color(hex: "#FFC13B"), Color(hex: "#3FA9F5"), Color(hex: "#FF8A3D"), Color(hex: "#8FD8FF"), Color(hex: "#FFE38A")]
                for i in 0..<36 {
                    let seed = Double(i) * 7.31
                    let side: Double = i % 2 == 0 ? 0.18 : 0.82
                    let w = Double(size.width), h = Double(size.height)
                    let x = w * (side + sin(seed) * 0.14) + sin(t * 1.3 + seed) * 14
                    let speed = 40 + (cos(seed) * 0.5 + 0.5) * 50
                    let fall = (t * speed).truncatingRemainder(dividingBy: h * 1.2)
                    let y = min(h * 0.85, -20 + fall + (sin(seed * 3) * 0.5 + 0.5) * h * 0.4)
                    var c = ctx
                    c.translateBy(x: CGFloat(x), y: CGFloat(y))
                    c.rotate(by: .radians(t * 2 + seed))
                    c.fill(Path(roundedRect: CGRect(x: -5, y: -3, width: 10, height: 6), cornerRadius: 2), with: .color(colors[i % colors.count]))
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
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
