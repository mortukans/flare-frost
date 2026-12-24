// Theme.swift
// Flare & Frost — colours and fonts from brand/tokens.json.
// Fredoka and Inter are Google Fonts (SIL OFL), bundled in Resources/Fonts and listed in UIAppFonts.
// Static instances made from the full Google Fonts variable files (Fredoka wdth 100, Inter opsz 14).
// Fredoka has no Latvian letters (ā, č, ē, ģ, ī, ķ, ļ, ņ, ū), so player names use Inter (FFFont.name).

import SwiftUI

extension Color {
    /// Creates a colour from a hex string such as "#FF6A2B".
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)
        self.init(
            .sRGB,
            red: Double((value >> 16) & 0xFF) / 255,
            green: Double((value >> 8) & 0xFF) / 255,
            blue: Double(value & 0xFF) / 255,
            opacity: 1
        )
    }
}

enum FFColor {
    static let ember = Color(hex: "#FF6A2B")
    static let emberButton = Color(hex: "#D94E14")
    static let emberShadow = Color(hex: "#8F2E08")
    static let emberText = Color(hex: "#FF8A3D")
    static let gold = Color(hex: "#FFC13B")
    static let goldShadow = Color(hex: "#B36B00")
    static let glacier = Color(hex: "#3FA9F5")
    static let glacierButton = Color(hex: "#1677C9")
    static let glacierShadow = Color(hex: "#0C4A80")
    static let frost = Color(hex: "#8FD8FF")
    static let iceWhite = Color(hex: "#E6F7FF")
    static let midnight = Color(hex: "#090A1C")
    static let stone = Color(hex: "#1E1C3E")
    static let stoneLight = Color(hex: "#2C2A55")
    static let stoneEdge = Color(hex: "#4A4670")
    static let voidOoze = Color(hex: "#9B5CFF")
    static let snow = Color(hex: "#F6F1E6")
    static let textSecondary = Color(hex: "#C3C6DD")
    static let success = Color(hex: "#5BE39A")
    static let warmBackground = Color(hex: "#2B1206")
    static let coldBackground = Color(hex: "#071C30")
}

enum FFFont {
    /// Titles, buttons and numbers.
    static func display(_ size: CGFloat, weight: Font.Weight = .bold) -> Font {
        let name: String
        switch weight {
        case .medium: name = "Fredoka-Medium"
        case .semibold: name = "Fredoka-SemiBold"
        default: name = "Fredoka-Bold"
        }
        return .custom(name, size: size, relativeTo: .title)
    }

    /// Player names (Game Center): Inter, because Fredoka lacks Latin Extended-A (ā, ņ, ķ…).
    static func name(_ size: CGFloat, weight: Font.Weight = .bold) -> Font { body(size, weight: weight) }

    /// Body text, settings and store text.
    static func body(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        let name: String
        switch weight {
        case .medium: name = "Inter-Medium"
        case .semibold: name = "Inter-SemiBold"
        case .bold, .heavy, .black: name = "Inter-Bold"
        default: name = "Inter-Regular"
        }
        return .custom(name, size: size, relativeTo: .body)
    }
}

/// The game button. Since the premium redesign it is drawn as a glossy gem (PremiumTheme.GemButtonStyle):
/// the fill colour picks the gem (fire, ice, gold), anything else is glass.
struct FFButtonStyle: ButtonStyle {
    var fill: Color = FFColor.emberButton
    var edge: Color = FFColor.emberShadow
    var textColor: Color = .white
    var height: CGFloat = 56

    private var kind: GemButtonStyle.Kind {
        if fill == FFColor.emberButton || fill == FFColor.ember { return .fire }
        if fill == FFColor.glacierButton || fill == FFColor.glacier { return .ice }
        if fill == FFColor.gold { return .gold }
        return .glass
    }

    func makeBody(configuration: Configuration) -> some View {
        GemButtonStyle(kind: kind, height: height).makeBody(configuration: configuration)
    }
}

extension ButtonStyle where Self == FFButtonStyle {
    static var ffPrimary: FFButtonStyle { FFButtonStyle() }
    static var ffOnline: FFButtonStyle {
        FFButtonStyle(fill: FFColor.glacierButton, edge: FFColor.glacierShadow)
    }
    static var ffPro: FFButtonStyle {
        FFButtonStyle(fill: FFColor.gold, edge: FFColor.goldShadow, textColor: FFColor.warmBackground)
    }
}


// MARK: - Shared pieces used by many screens

extension FFColor {
    static let cardDark = Color(hex: "#151827")
    static let cardWarm = Color(hex: "#1A0F0A")
    static let locked = Color(hex: "#161A2B")
    static let levelCard = Color(hex: "#12284A")
    static let levelCardEdge = Color(hex: "#1D3A66")
    /// Gates are neutral steel (purple is ooze = danger), with a gold light when open.
    static let gateFill = Color(hex: "#2A2F4A")
    static let gateBars = Color(hex: "#8C91AE")
}

extension View {
    /// One line that shrinks a little instead of truncating (designer review G6).
    func oneLine(_ scale: CGFloat = 0.75) -> some View { lineLimit(1).minimumScaleFactor(scale) }
}

/// Fire/ice background used by Home, Results and the online screens: the lit temple.
struct SplitBackground: View {
    var body: some View { TempleBackground(mood: .split) }
}

/// Dark rounded chip (coins, player, timer).
struct Chip<Content: View>: View {
    var fill: Color = Color.black.opacity(0.35)
    @ViewBuilder var content: Content
    var body: some View {
        HStack(spacing: 8) { content }
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .glassPanel(radius: 22)
    }
}

/// Square icon button with a dark fill (back, settings, pause).
struct IconButton: View {
    let systemName: String
    var label: String
    var size: CGFloat = 44
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: size * 0.42, weight: .bold))
                .foregroundStyle(FFColor.snow)
                .frame(width: size, height: size)
                .glassPanel(radius: 14)
        }
        .accessibilityLabel(label)
    }
}

struct ScreenTitle: View {
    let text: String
    var body: some View {
        Text(text).font(FFFont.display(28)).goldTitle().oneLine(0.8)
            .accessibilityIdentifier("screen.title")
    }
}

/// "Flare & Frost" wordmark in the two hero colours.
struct Wordmark: View {
    var size: CGFloat = 40
    var body: some View {
        LogoView(size: size)
    }
}

/// Hero portrait from the asset catalog.
struct HeroImage: View {
    let hero: Hero
    var height: CGFloat = 120
    var body: some View {
        HeroArt(hero: hero, height: height)
    }
}

extension Hero {
    var displayName: String { self == .flare ? "Flare" : "Frost" }
    var color: Color { self == .flare ? FFColor.ember : FFColor.glacier }
    var textColor: Color { self == .flare ? FFColor.emberText : FFColor.frost }
    var powerName: String { self == .flare ? "Heat pulse" : "Freeze" }
    var powerSymbol: String { self == .flare ? "flame.fill" : "snowflake" }
}

func formatTime(_ seconds: Double) -> String {
    let s = max(0, Int(seconds.rounded(.down)))
    return String(format: "%d:%02d", s / 60, s % 60)
}

/// A hero wearing a skin: tint, glow and a small overlay badge.
struct SkinnedHero: View {
    let skin: Skin
    var height: CGFloat = 60
    var body: some View {
        if skin.hasArt {
            HeroArt(hero: skin.hero, skinId: skin.id, height: height)
        } else {
            // Tinted classic art until the artist draws this skin.
            HeroArt(hero: skin.hero, height: height)
                .grayscale(skin.recolor ? 1 : 0)
                .brightness(skin.recolor ? 0.28 : 0)
                .colorMultiply(skin.tint == .clear ? .white : skin.tint)
                .shadow(color: skin.glow ? skin.tint.opacity(0.9) : .clear, radius: skin.glow ? height * 0.12 : 0)
                .overlay(alignment: .top) {
                    if let o = skin.overlay {
                        Image(systemName: o).font(.system(size: height * 0.2, weight: .bold))
                            .foregroundStyle(FFColor.gold)
                            .shadow(color: .black.opacity(0.5), radius: 2)
                            .offset(y: height * 0.02)
                    }
                }
        }
    }
}

// MARK: - Never taller than the screen (designer review R2-2)

/// Shows the content as laid out when it fits the height it is given. When it does not (iPhone SE,
/// large text), it is scaled down as a whole instead of pushing the header out of the safe area.
struct FitHeight<Content: View>: View {
    var alignment: Alignment = .center
    @ViewBuilder var content: Content

    var body: some View {
        ViewThatFits(in: .vertical) {
            content
            ScaledDown(alignment: alignment) { content }
        }
    }

    private struct ScaledDown<C: View>: View {
        let alignment: Alignment
        @ViewBuilder var content: C
        @State private var natural: CGSize = .zero

        var body: some View {
            GeometryReader { geo in
                let s = natural.height > 0 ? min(1, geo.size.height / natural.height) : 1
                content
                    .frame(width: geo.size.width / s)
                    .fixedSize(horizontal: false, vertical: true)
                    // Measured directly rather than through a preference, which did not shrink Results on iPhone Pro.
                    .background(GeometryReader { g in
                        Color.clear.onAppear { natural = g.size }.onChange(of: g.size) { _, size in natural = size }
                    })
                    .scaleEffect(s, anchor: .top)
                    .frame(width: geo.size.width, height: geo.size.height, alignment: .top)
            }
        }
    }
}

/// Screen-size switches for the shortest phones (iPhone SE: 667 x 375 in landscape, no safe-area margins).
enum FFLayout {
    static var isSmall: Bool { let b = UIScreen.main.bounds; return max(b.width, b.height) < 700 }
    /// Results: every iPhone (375 to 440 pt high) is too short for the roomy layout with the double-coins button.
    static var isCompactResults: Bool { UIDevice.current.userInterfaceIdiom != .pad }
    /// Side margin of list screens. Phones with a notch already get the safe-area inset on top of this.
    static var side: CGFloat { isSmall ? 24 : 56 }
    /// R3-2: one UI scale factor for menus, HUD and buttons on iPad.
    static var uiScale: CGFloat { UIDevice.current.userInterfaceIdiom == .pad ? 1.3 : 1 }
}

/// Lays the content out at screen size / `FFLayout.uiScale` and scales it up to fill the screen, so a
/// phone layout reads at the right size on iPad (R3-2). No effect on phones.
struct PadScaled: ViewModifier {
    var scale: CGFloat = FFLayout.uiScale
    func body(content: Content) -> some View {
        if scale == 1 {
            content
        } else {
            GeometryReader { geo in
                content
                    .frame(width: geo.size.width / scale, height: geo.size.height / scale)
                    .scaleEffect(scale)
                    .frame(width: geo.size.width, height: geo.size.height)
            }
            .ignoresSafeArea()
        }
    }
}

extension View {
    func padScaled() -> some View { modifier(PadScaled()) }
}
