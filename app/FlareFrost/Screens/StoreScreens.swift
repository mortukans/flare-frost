// StoreScreens.swift
// 19 Pro paywall · 20 Welcome to Pro · 21 Shop: skins · 22 Shop: level packs and coins

import SwiftUI

// MARK: - 19 Pro paywall

struct PaywallView: View {
    @EnvironmentObject var app: AppModel
    @EnvironmentObject var store: StoreService
    @State private var yearly = true

    var body: some View {
        ZStack(alignment: .topTrailing) {
            ZStack {
                FFColor.midnight
                RadialGradient(colors: [FFColor.ember.opacity(0.16), .clear], center: UnitPoint(x: 0.25, y: 0.4), startRadius: 10, endRadius: 420)
            }
            .ignoresSafeArea()
            HStack(alignment: .top, spacing: 24) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 12) {
                        Text("PRO").font(FFFont.display(20)).foregroundStyle(FFColor.warmBackground)
                            .padding(.horizontal, 12).padding(.vertical, 4).background(RoundedRectangle(cornerRadius: 10).fill(FFColor.gold))
                        Text("Flare & Frost").font(FFFont.body(17)).foregroundStyle(FFColor.textSecondary)
                    }
                    Text("Play without ads,\nunlock everything").font(FFFont.display(28)).foregroundStyle(FFColor.snow)
                        .lineLimit(2).minimumScaleFactor(0.8).fixedSize(horizontal: false, vertical: true)
                    // Only what Pro delivers today (review S19): Storm Peaks is marked as coming.
                    ForEach(["No ads for you and your partner", "Unlimited hints", "2 Pro-only skins", "Pro badge in every lobby", "Storm Peaks world (coming soon)"], id: \.self) { b in
                        HStack(spacing: 12) {
                            Image(systemName: "checkmark").font(.system(size: 15, weight: .heavy)).foregroundStyle(FFColor.success)
                            Text(b).font(FFFont.body(15)).foregroundStyle(FFColor.snow)
                                .lineLimit(2).minimumScaleFactor(0.85).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                VStack(spacing: 12) {
                    plan(yearly: true)
                    plan(yearly: false)
                    Button(yearly ? "Start free trial" : "Subscribe") {
                        Task { if await store.buy(yearly ? Products.proYearly : Products.proMonthly) { app.replaceTop(.welcomePro) } }
                    }
                    .buttonStyle(.ffPro)
                    .disabled(store.busy)
                    .accessibilityIdentifier("paywall.buy")
                    Text(yearly ? "7 days free, then \(store.price(Products.proYearly) ?? "€19.99") a year. Cancel any time in Settings." : "Renews every month. Cancel any time in Settings.")
                        .font(FFFont.body(13)).foregroundStyle(FFColor.textSecondary).multilineTextAlignment(.center)
                    if let m = store.message {
                        Text(m).font(FFFont.body(13)).foregroundStyle(FFColor.gold).multilineTextAlignment(.center)
                    }
                    HStack(spacing: 22) {
                        Button("Restore") { Task { await store.restore() } }
                        Link("Terms", destination: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!)
                        Link("Privacy", destination: URL(string: "https://mortukans.github.io/flarefrost/privacy.html")!)
                    }
                    .font(FFFont.body(15, weight: .semibold)).foregroundStyle(FFColor.textSecondary).underline()
                }
                .frame(width: FFLayout.isSmall ? 260 : 300)
                .padding(.top, 34)
            }
            .padding(.leading, FFLayout.side)
            .padding(.trailing, FFLayout.isSmall ? 56 : 70)
            .padding(.top, 16)
            IconButton(systemName: "xmark", label: "Close") { app.pop() }
                .padding(.trailing, 20).padding(.top, 12)
                .accessibilityIdentifier("paywall.close")
        }
    }

    private func plan(yearly isYearly: Bool) -> some View {
        let selected = yearly == isYearly
        let price = store.price(isYearly ? Products.proYearly : Products.proMonthly) ?? (isYearly ? "€19.99" : "€2.99")
        return Button { yearly = isYearly } label: {
            HStack(spacing: 14) {
                Image(systemName: selected ? "largecircle.fill.circle" : "circle").font(.system(size: 24)).foregroundStyle(selected ? FFColor.gold : FFColor.stoneEdge)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(isYearly ? "Yearly" : "Monthly") · \(price)").font(FFFont.display(20)).foregroundStyle(FFColor.snow).oneLine()
                    if isYearly { Text("7 days free, then €1.67 a month").font(FFFont.body(14)).foregroundStyle(FFColor.gold).oneLine() }
                }
                Spacer()
            }
            .padding(.horizontal, 16).frame(minHeight: isYearly ? 74 : 58)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(selected ? Color(hex: "#2A1E0A") : FFColor.stone))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(selected ? FFColor.gold : FFColor.stoneLight, lineWidth: selected ? 3 : 1.5))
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
        VStack(alignment: .leading, spacing: 14) {
            ScreenHeader(title: "Shop") {
                shopTabs(selected: 0)
                coins
            }
            HStack(spacing: 18) {
                VStack(spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 22).fill(hero == .flare ? FFColor.warmBackground : FFColor.coldBackground)
                        SkinnedHero(skin: shown, height: 120)
                    }
                    .frame(width: 210, height: 180)
                    Text(shown.name).font(FFFont.display(22)).foregroundStyle(FFColor.snow).oneLine()
                    HStack(spacing: 0) {
                        heroTab(.flare)
                        heroTab(.frost)
                    }
                    .padding(4).background(Capsule().fill(FFColor.stone))
                }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 12) {
                    ForEach(skins) { s in skinCell(s) }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
            if let m = store.message { Text(m).font(FFFont.body(13)).foregroundStyle(FFColor.gold) }
        }
        .padding(.horizontal, FFLayout.side)
        .padding(.vertical, 16)
        .background(FFColor.midnight.ignoresSafeArea())
    }

    private var coins: some View {
        Chip(fill: FFColor.stone) {
            Image(systemName: "circle.circle.fill").foregroundStyle(FFColor.gold)
            Text(save.data.coins.formatted()).font(FFFont.display(18)).foregroundStyle(FFColor.snow)
        }
    }

    private func heroTab(_ h: Hero) -> some View {
        Button { hero = h; preview = nil } label: {
            Text(h.displayName).font(FFFont.display(16)).foregroundStyle(hero == h ? FFColor.midnight : FFColor.textSecondary)
                .padding(.horizontal, 18).frame(height: 34).background(Capsule().fill(hero == h ? h.color : .clear))
        }
    }

    private func skinCell(_ s: Skin) -> some View {
        let owned = save.data.ownedSkins.contains(s.id) || (s.proOnly && store.isPro)
        let equipped = save.data.equipped[s.hero.rawValue] == s.id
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
            VStack(spacing: 6) {
                SkinnedHero(skin: s, height: 50)
                Text(s.name).font(FFFont.body(14, weight: .semibold)).foregroundStyle(FFColor.snow).oneLine()
                Group {
                    if equipped { Text("Equipped").foregroundStyle(FFColor.success) }
                    else if owned { Text("Owned").foregroundStyle(FFColor.textSecondary) }
                    else if s.proOnly { Text("Pro").foregroundStyle(FFColor.gold) }
                    else if let p = s.price { Text("\(p) coins").foregroundStyle(FFColor.gold) }
                    else { Text("Pack \(store.price(StoreService.skinPack) ?? "€1.99")").foregroundStyle(FFColor.gold) }
                }
                .font(FFFont.body(13, weight: .semibold))
            }
            .frame(maxWidth: .infinity, minHeight: 118)
            .background(RoundedRectangle(cornerRadius: 18).fill(FFColor.stone))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(equipped ? FFColor.success : (preview?.id == s.id ? FFColor.gold : .clear), lineWidth: 2.5))
        }
        .buttonStyle(.plain)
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
        .padding(4).background(Capsule().fill(FFColor.stone))
    }
    private func tab(_ t: String, _ i: Int, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(t).font(FFFont.display(16)).foregroundStyle(selected == i ? FFColor.midnight : FFColor.textSecondary)
                .padding(.horizontal, 16).frame(height: 36).background(Capsule().fill(selected == i ? FFColor.gold : .clear))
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
                            Button("Free with Pro") { app.push(.paywall) }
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
        .background(FFColor.midnight.ignoresSafeArea())
    }

    private func fallbackPrice(_ id: String) -> String {
        switch id { case "coins.small": return "€0.99"; case "coins.medium": return "€1.99"; default: return "€4.99" }
    }

    private func tag(_ id: String) -> String? {
        switch id { case "coins.medium": return "Popular"; case "coins.large": return "Best value"; default: return nil }
    }
}
