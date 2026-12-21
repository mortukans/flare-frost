// StoreScreens.swift
// 19 Pro paywall · 20 Welcome to Pro · 21 Shop: skins · 22 Shop: level packs and coins

import SwiftUI

// MARK: - 19 Pro paywall

struct PaywallView: View {
    @EnvironmentObject var app: AppModel
    @EnvironmentObject var store: StoreService
    @State private var yearly = true

    private let benefits: [(String, String, String)] = [
        ("checkmark", "No ads", "For you and your online partner"),
        ("sparkle", "Unlimited hints", "Never get stuck"),
        ("crown", "2 Legendary skins + Pro badge", "Golden Ember and Aurora"),
        ("bolt", "Storm Peaks world", "Coming soon, free with Pro"),
    ]

    var body: some View {
        ZStack(alignment: .topTrailing) {
            TempleBackground(mood: .gold)
            Sunburst().fill(PColor.sunGold.opacity(0.07)).ignoresSafeArea().offset(x: -200, y: -60)
            FitHeight { HStack(alignment: .top, spacing: 28) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 14) {
                        HStack(spacing: -10) {
                            HeroArt(hero: .flare, skinId: "flare.gold", height: 70)
                            HeroArt(hero: .frost, skinId: "frost.aurora", height: 66)
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            Label("PRO", systemImage: "crown").font(FFFont.display(20)).foregroundStyle(Color(hex: "#3A1E00"))
                                .padding(.horizontal, 14).padding(.vertical, 4)
                                .background(Capsule().fill(LinearGradient(colors: [Color(hex: "#FFF0B0"), Color(hex: "#FFC23E")], startPoint: .top, endPoint: .bottom)))
                            Text("Golden Ember and Aurora included").font(FFFont.body(14)).foregroundStyle(FFColor.textSecondary)
                                .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    Text("Play without ads, unlock everything").font(FFFont.display(30)).goldTitle()
                        .lineLimit(2).minimumScaleFactor(0.8).fixedSize(horizontal: false, vertical: true)
                    // Only what Pro delivers today (review S19): Storm Peaks is marked as coming.
                    ForEach(benefits.indices, id: \.self) { i in
                        let (icon, title, sub) = benefits[i]
                        HStack(spacing: 12) {
                            Image(systemName: icon).font(.system(size: 16, weight: .bold)).foregroundStyle(PColor.trimGold)
                                .frame(width: 38, height: 38)
                                .background(RoundedRectangle(cornerRadius: 11).fill(PColor.sunGold.opacity(0.10)))
                                .overlay(RoundedRectangle(cornerRadius: 11).strokeBorder(PColor.trimGold.opacity(0.6), lineWidth: 1.5))
                            VStack(alignment: .leading, spacing: 0) {
                                Text(title).font(FFFont.body(16, weight: .semibold)).foregroundStyle(FFColor.snow)
                                    .lineLimit(2).minimumScaleFactor(0.85).fixedSize(horizontal: false, vertical: true)
                                // iPhone SE: titles only, so the page fits without scaling (R3-1 edge check).
                                if !FFLayout.isSmall {
                                    Text(sub).font(FFFont.body(13)).foregroundStyle(FFColor.textSecondary).oneLine(0.85)
                                }
                            }
                        }
                    }
                }
                VStack(spacing: 12) {
                    plan(yearly: true)
                    plan(yearly: false)
                    Button {
                        Task { if await store.buy(yearly ? Products.proYearly : Products.proMonthly) { app.replaceTop(.welcomePro) } }
                    } label: { Label(yearly ? "Start free trial" : "Subscribe", systemImage: "crown") }
                    .buttonStyle(.gem(.gold, height: 58))
                    .disabled(store.busy)
                    .accessibilityIdentifier("paywall.buy")
                    Text(yearly ? "7 days free, then \(store.price(Products.proYearly) ?? "€19.99") a year. Cancel any time in Settings." : "Renews every month. Cancel any time in Settings.")
                        .font(FFFont.body(13)).foregroundStyle(FFColor.textSecondary).multilineTextAlignment(.center)
                    if let m = store.message {
                        Text(m).font(FFFont.body(13)).foregroundStyle(PColor.trimGold).multilineTextAlignment(.center)
                    }
                    HStack(spacing: 22) {
                        Button("Restore") { Task { await store.restore() } }
                        Link("Terms", destination: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!)
                        Link("Privacy", destination: URL(string: "https://mortukans.github.io/flarefrost/privacy.html")!)
                    }
                    .font(FFFont.body(15, weight: .semibold)).foregroundStyle(FFColor.textSecondary)
                }
                .frame(width: FFLayout.isSmall ? 270 : 330)
                .padding(.top, 26)
            } }
            .padding(.leading, FFLayout.side)
            .padding(.trailing, FFLayout.isSmall ? 56 : 76)
            .padding(.vertical, 12)
            Button { app.pop() } label: {
                Image(systemName: "xmark").font(.system(size: 18, weight: .bold)).foregroundStyle(FFColor.snow)
                    .frame(width: 44, height: 44).glassPanel(radius: 22)
            }
            .accessibilityLabel("Close")
            .accessibilityIdentifier("paywall.close")
            .padding(.trailing, 14).padding(.top, 10)
        }
    }

    private func plan(yearly isYearly: Bool) -> some View {
        let selected = yearly == isYearly
        let price = store.price(isYearly ? Products.proYearly : Products.proMonthly) ?? (isYearly ? "€19.99" : "€2.99")
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        return Button { yearly = isYearly } label: {
            HStack(spacing: 14) {
                ZStack {
                    Circle().strokeBorder(selected ? PColor.sunGold : FFColor.stoneEdge, lineWidth: 3)
                    if selected { Circle().fill(PColor.sunGold).padding(6) }
                }
                .frame(width: 28, height: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(isYearly ? "Yearly" : "Monthly") · \(price)").font(FFFont.display(21)).foregroundStyle(FFColor.snow).oneLine()
                    if isYearly { Text("7 days free, then €1.67 a month").font(FFFont.body(14)).foregroundStyle(PColor.trimGoldLight).oneLine() }
                }
                Spacer()
            }
            .padding(.horizontal, 16).frame(minHeight: isYearly ? 74 : 58)
            .background(shape.fill(selected ? LinearGradient(colors: [Color(hex: "#2A1E0A"), Color(hex: "#1A1206")], startPoint: .top, endPoint: .bottom)
                                             : LinearGradient(colors: [Color(hex: "#24224A"), Color(hex: "#15132A")], startPoint: .top, endPoint: .bottom)))
            .overlay(shape.strokeBorder(selected ? PColor.sunGold : .white.opacity(0.14), lineWidth: selected ? 3 : 1.5))
            .shadow(color: selected ? PColor.sunGold.opacity(0.35) : .clear, radius: 12)
            .overlay(alignment: .topTrailing) {
                if isYearly {
                    Text("SAVE 44%").font(FFFont.body(12, weight: .bold)).foregroundStyle(FFColor.midnight)
                        .padding(.horizontal, 10).padding(.vertical, 3).background(Capsule().fill(FFColor.success)).offset(x: -16, y: -10)
                }
            }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 20 Welcome to Pro

struct WelcomeProView: View {
    @EnvironmentObject var app: AppModel
    var body: some View {
        ZStack {
            SplitBackground()
            VStack(spacing: 14) {
                Text("PRO").font(FFFont.display(22)).foregroundStyle(FFColor.warmBackground)
                    .padding(.horizontal, 14).padding(.vertical, 5).background(RoundedRectangle(cornerRadius: 10).fill(FFColor.gold))
                Text("Welcome to Pro!").font(FFFont.display(46)).foregroundStyle(FFColor.snow)
                HStack(spacing: 14) {
                    unlocked("nosign", "No ads", "for you and your partner")
                    unlocked("lightbulb.fill", "Hints", "as many as you like")
                    unlocked("crown.fill", "Pro skins", "Golden Ember and Aurora")
                    unlocked("cloud.bolt.fill", "Storm Peaks", "coming soon")
                }
                .frame(maxWidth: 720)
                HStack(spacing: 14) {
                    Button("Choose skins") { app.replaceTop(.skins) }.buttonStyle(FFButtonStyle(fill: FFColor.stoneLight, edge: FFColor.stone))
                    Button("Play") { app.replaceTop(.worlds) }.buttonStyle(.ffPro)
                }
                .frame(width: 520)
                Text("Storm Peaks is still being built. It arrives in an update and is yours with Pro.")
                    .font(FFFont.body(13)).foregroundStyle(FFColor.textSecondary)
            }
        }
    }

    private func unlocked(_ icon: String, _ title: String, _ sub: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: icon).font(.system(size: 24)).foregroundStyle(FFColor.gold)
            Text(title).font(FFFont.display(17)).foregroundStyle(FFColor.snow).oneLine()
            Text(sub).font(FFFont.body(12)).foregroundStyle(FFColor.textSecondary).multilineTextAlignment(.center).lineLimit(2)
        }
        .frame(maxWidth: .infinity, minHeight: 110)
        .background(RoundedRectangle(cornerRadius: 18).fill(Color.black.opacity(0.45)))
    }
}

// MARK: - 21 Shop: skins

struct ShopSkinsView: View {
    @EnvironmentObject var app: AppModel
    @EnvironmentObject var save: SaveStore
    @EnvironmentObject var store: StoreService
    @State private var hero: Hero = .flare
    @State private var preview: Skin?

    var body: some View {
        let skins = Skin.all.filter { $0.hero == hero }
        let shown = preview ?? save.equippedSkin(for: hero)
        ZStack {
            TempleBackground(mood: .night)
            VStack(alignment: .leading, spacing: 12) {
                ScreenHeader(title: "Shop") {
                    shopTabs(selected: 0)
                    coins
                }
                FitHeight { HStack(alignment: .top, spacing: 18) {
                    previewPanel(shown)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: 3), spacing: 14) {
                        ForEach(skins) { s in skinCell(s) }
                    }
                    .frame(maxWidth: .infinity, alignment: .top)
                } }
                if let m = store.message { Text(m).font(FFFont.body(13)).foregroundStyle(PColor.trimGold) }
            }
            .padding(.horizontal, FFLayout.side)
            .padding(.vertical, 12)
        }
    }

    private var coins: some View {
        Chip {
            CoinIcon(size: 22)
            Text(save.data.coins.formatted()).font(FFFont.display(19)).foregroundStyle(FFColor.snow)
        }
    }

    /// Spotlit preview on a pedestal (premium P6).
    private func previewPanel(_ shown: Skin) -> some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) { heroTab(.flare); heroTab(.frost) }
            ZStack(alignment: .bottom) {
                Ellipse().fill(RadialGradient(colors: [shown.hero.color.opacity(0.35), .clear], center: .center, startRadius: 4, endRadius: 110))
                    .frame(width: 230, height: 170).offset(y: -30)
                Pedestal(hero: shown.hero, width: 170)
                SkinnedHero(skin: shown, height: FFLayout.isSmall ? 120 : 150).padding(.bottom, 10)
            }
            .frame(height: FFLayout.isSmall ? 150 : 185)
            HStack(spacing: 8) {
                RarityChip(rarity: shown.rarity)
                Text(shown.name).font(FFFont.display(24)).foregroundStyle(FFColor.snow).oneLine()
            }
            Text(info(shown)).font(FFFont.body(14)).foregroundStyle(PColor.trimGold).oneLine(0.8)
        }
        .padding(16)
        .frame(width: FFLayout.isSmall ? 230 : 280)
        .glassPanel(radius: 26)
    }

    private func info(_ s: Skin) -> String {
        if s.proOnly { return "Included with Pro" }
        if s.pack != nil {
            let partner = Skin.all.first { $0.pack == s.pack && $0.id != s.id }
            return partner.map { "Pack with \($0.name) for \($0.hero.displayName)" } ?? "Skin pack"
        }
        if let p = s.price, p > 0 { return "\(p) coins" }
        return "The classic look"
    }

    private func heroTab(_ h: Hero) -> some View {
        Button { hero = h; preview = nil } label: {
            Text(h.displayName).font(FFFont.display(17)).foregroundStyle(hero == h ? h.textColor : FFColor.textSecondary)
                .padding(.horizontal, 18).frame(height: 38)
                .background(RoundedRectangle(cornerRadius: 12).fill(hero == h ? h.color.opacity(0.18) : Color.black.opacity(0.25)))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(hero == h ? h.color : .white.opacity(0.12), lineWidth: 1.5))
        }
        .buttonStyle(.plain)
    }

    /// Collectible card: rarity border and label, hero, name, status (premium P6).
    private func skinCell(_ s: Skin) -> some View {
        let owned = save.data.ownedSkins.contains(s.id) || (s.proOnly && store.isPro)
        let equipped = save.data.equipped[s.hero.rawValue] == s.id
        let tint = s.rarity.color
        let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
        return Button {
            preview = s
            if owned {
                save.update { $0.equipped[s.hero.rawValue] = s.id }
            } else if s.proOnly {
                app.push(.paywall)
            } else if let price = s.price, save.data.coins >= price {
                save.update { $0.coins -= price; $0.ownedSkins.insert(s.id); $0.equipped[s.hero.rawValue] = s.id }
            } else if let pack = s.pack {
                Task { _ = await store.buy(pack) }
            }
        } label: {
            VStack(spacing: 4) {
                Text(s.rarity.rawValue.uppercased()).font(FFFont.body(11, weight: .bold)).tracking(1.2).foregroundStyle(tint)
                    .frame(maxWidth: .infinity, alignment: .leading)
                SkinnedHero(skin: s, height: FFLayout.isSmall ? 44 : 56)
                Text(s.name).font(FFFont.body(15, weight: .semibold)).foregroundStyle(FFColor.snow).oneLine()
                Group {
                    if equipped {
                        Text("Equipped").font(FFFont.display(15)).foregroundStyle(Color(hex: "#3A1E00"))
                            .lineLimit(1).minimumScaleFactor(0.6)
                            .padding(.horizontal, 8).frame(height: 26).background(Capsule().fill(PColor.sunGold))
                    } else if owned {
                        Text("Owned").font(FFFont.body(14, weight: .semibold)).foregroundStyle(FFColor.textSecondary).frame(height: 26)
                    } else if s.proOnly {
                        Label("Pro", systemImage: "crown").font(FFFont.display(15)).foregroundStyle(PColor.trimGoldLight)
                            .padding(.horizontal, 12).frame(height: 26).background(Capsule().fill(Color.black.opacity(0.35)))
                    } else if let p = s.price {
                        HStack(spacing: 4) { CoinIcon(size: 15); Text("\(p)").font(FFFont.display(15)).foregroundStyle(FFColor.snow) }
                            .padding(.horizontal, 12).frame(height: 26).background(Capsule().fill(Color.black.opacity(0.35)))
                    } else {
                        Text(store.price(StoreService.skinPack) ?? "€1.99").font(FFFont.display(15)).foregroundStyle(FFColor.snow)
                            .padding(.horizontal, 12).frame(height: 26).background(Capsule().fill(Color.black.opacity(0.35)))
                    }
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity, minHeight: FFLayout.isSmall ? 112 : 132)
            .background(shape.fill(LinearGradient(colors: [tint.opacity(0.16), Color(hex: "#15132A").opacity(0.9)], startPoint: .top, endPoint: .bottom)))
            .overlay(shape.strokeBorder(tint.opacity(0.9), lineWidth: 2.5))
            .overlay(shape.inset(by: -5).strokeBorder(preview?.id == s.id ? PColor.trimGoldLight : .clear, lineWidth: 3))
            .shadow(color: tint.opacity(s.rarity == .common ? 0 : 0.35), radius: 10)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(s.name), \(s.rarity.rawValue)\(equipped ? ", equipped" : owned ? ", owned" : "")")
    }
}

/// Small rarity label with a border in the tier colour.
struct RarityChip: View {
    let rarity: Skin.Rarity
    var body: some View {
        Text(rarity.rawValue.uppercased()).font(FFFont.body(12, weight: .bold)).tracking(1.2).foregroundStyle(rarity.color)
            .padding(.horizontal, 8).padding(.vertical, 3)
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(rarity.color, lineWidth: 1.5))
    }
}

extension Skin.Rarity {
    var color: Color {
        switch self {
        case .common: return PColor.rarityCommon
        case .rare: return PColor.rarityRare
        case .epic: return PColor.rarityEpic
        case .legendary: return PColor.rarityLegendary
        }
    }
}

struct ShopTabs: View {
    @EnvironmentObject var app: AppModel
    let selected: Int
    var body: some View {
        HStack(spacing: 0) {
            tab("Skins", 0) { app.replaceTop(.skins) }
            tab("Packs & coins", 1) { app.replaceTop(.packs) }
        }
        .padding(4).glassPanel(radius: 24)
    }
    private func tab(_ t: String, _ i: Int, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(t).font(FFFont.display(17)).foregroundStyle(selected == i ? Color(hex: "#3A1E00") : FFColor.textSecondary)
                .padding(.horizontal, 16).frame(height: 38)
                .background(Capsule().fill(selected == i ? LinearGradient(colors: [Color(hex: "#FFF0B0"), Color(hex: "#FFC23E")], startPoint: .top, endPoint: .bottom) : LinearGradient(colors: [.clear], startPoint: .top, endPoint: .bottom)))
        }
        .accessibilityIdentifier("shop.tab\(i)")
    }
}

func shopTabs(selected: Int) -> some View { ShopTabs(selected: selected) }

// MARK: - 22 Shop: level packs and coins

struct ShopPacksView: View {
    @EnvironmentObject var app: AppModel
    @EnvironmentObject var save: SaveStore
    @EnvironmentObject var store: StoreService

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ScreenHeader(title: "Shop") {
                shopTabs(selected: 1)
                Chip(fill: FFColor.stone) {
                    Image(systemName: "circle.circle.fill").foregroundStyle(FFColor.gold)
                    Text(save.data.coins.formatted()).font(FFFont.display(18)).foregroundStyle(FFColor.snow)
                }
            }
            FitHeight { HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("LEVEL PACK").font(FFFont.body(12, weight: .bold)).tracking(1.5).foregroundStyle(FFColor.gold)
                    Image(systemName: "cloud.bolt.fill").font(.system(size: 34)).foregroundStyle(FFColor.gold)
                    Text("Storm Peaks").font(FFFont.display(28)).foregroundStyle(FFColor.snow)
                    Text("15 levels of wind and falling platforms. Coming in an update, free with Pro.").font(FFFont.body(14)).foregroundStyle(FFColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 4)
                    if store.isPro || store.ownedPacks.contains(StoreService.levelPack) {
                        Text("Yours").font(FFFont.display(18)).foregroundStyle(FFColor.success)
                    } else {
                        HStack(spacing: 10) {
                            Button("Buy \(store.price(StoreService.levelPack) ?? "€2.99")") { Task { _ = await store.buy(StoreService.levelPack) } }
                                .buttonStyle(FFButtonStyle(height: 48))
                            // R3-12: two lines on iPhone SE instead of "Free wit…".
                            Button { app.push(.paywall) } label: {
                                // R4-2: one line where it fits, two lines otherwise (never "Free wit…").
                                ViewThatFits(in: .horizontal) {
                                    Text("Free with Pro").lineLimit(1).fixedSize()
                                    Text("Free with\nPro").font(FFFont.display(16)).lineLimit(2).multilineTextAlignment(.center).fixedSize()
                                }
                            }
                                .buttonStyle(FFButtonStyle(fill: FFColor.gold, edge: FFColor.goldShadow, textColor: FFColor.warmBackground, height: 48))
                        }
                    }
                }
                .padding(18)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(RoundedRectangle(cornerRadius: 22).fill(LinearGradient(colors: [Color(hex: "#151B2E"), FFColor.stone], startPoint: .top, endPoint: .bottom)))
                VStack(spacing: 12) {
                    ForEach(StoreService.coinBundles, id: \.id) { b in
                        Button { Task { _ = await store.buy(b.id) } } label: {
                            HStack {
                                Image(systemName: "circle.circle.fill").font(.system(size: 26)).foregroundStyle(FFColor.gold)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("\(b.coins.formatted()) coins").font(FFFont.display(20)).foregroundStyle(FFColor.snow).oneLine()
                                    if let tag = tag(b.id) {
                                        Text(tag).font(FFFont.body(11, weight: .bold)).foregroundStyle(FFColor.midnight)
                                            .padding(.horizontal, 8).padding(.vertical, 2).background(Capsule().fill(FFColor.success))
                                    }
                                }
                                Spacer()
                                Text(store.price(b.id) ?? fallbackPrice(b.id)).font(FFFont.display(18)).foregroundStyle(FFColor.warmBackground)
                                    .padding(.horizontal, 14).frame(height: 40).background(Capsule().fill(FFColor.gold))
                            }
                            .padding(.horizontal, 16).frame(maxWidth: .infinity, minHeight: 66)
                            .background(RoundedRectangle(cornerRadius: 18).fill(FFColor.stone))
                        }
                        .buttonStyle(.plain)
                    }
                    Text("Coins are also earned by playing: \(Progression.coinsPerLevel) per level plus \(Progression.coinsPerStar) per extra star.")
                        .font(FFFont.body(13)).foregroundStyle(FFColor.textSecondary)
                    if let m = store.message { Text(m).font(FFFont.body(13)).foregroundStyle(FFColor.gold) }
                }
                .frame(width: 380)
            } }
        }
        .padding(.horizontal, FFLayout.side)
        .padding(.vertical, 16)
        .background(TempleBackground(mood: .night))
    }

    private func fallbackPrice(_ id: String) -> String {
        switch id { case "coins.small": return "€0.99"; case "coins.medium": return "€1.99"; default: return "€4.99" }
    }

    private func tag(_ id: String) -> String? {
        switch id { case "coins.medium": return "Popular"; case "coins.large": return "Best value"; default: return nil }
    }
}
