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
    static let gold = Color(hex: "#FFB23F")
    static let goldShadow = Color(hex: "#B36B00")
    static let glacier = Color(hex: "#3FA9F5")
    static let glacierButton = Color(hex: "#1677C9")
    static let glacierShadow = Color(hex: "#0C4A80")
    static let frost = Color(hex: "#8FD8FF")
    static let iceWhite = Color(hex: "#E6F7FF")
    static let midnight = Color(hex: "#0B0D1A")
    static let stone = Color(hex: "#1C2036")
    static let stoneLight = Color(hex: "#2A2F4A")
    static let stoneEdge = Color(hex: "#3B4266")
    static let voidOoze = Color(hex: "#9B5CFF")
    static let snow = Color(hex: "#F4F1EA")
    static let textSecondary = Color(hex: "#A9ADC6")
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

/// The chunky game button: flat fill with a solid darker edge underneath.
struct FFButtonStyle: ButtonStyle {
    var fill: Color = FFColor.emberButton
    var edge: Color = FFColor.emberShadow
    var textColor: Color = .white
    var height: CGFloat = 56

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        configuration.label
            .font(FFFont.display(20))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, 8)
            .foregroundStyle(textColor)
            .frame(maxWidth: .infinity, minHeight: height)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(fill)
                    .shadow(color: edge, radius: 0, x: 0, y: pressed ? 0 : 5)
            )
            .offset(y: pressed ? 5 : 0)
            .animation(.easeOut(duration: 0.08), value: pressed)
            .sensoryFeedback(.impact(weight: .light), trigger: pressed)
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

/// Fire/ice split background used by Home, Results and the online screens.
struct SplitBackground: View {
    var body: some View {
        GeometryReader { geo in
            ZStack {
                FFColor.coldBackground
                Path { p in
                    let w = geo.size.width, h = geo.size.height
                    p.move(to: .zero)
                    p.addLine(to: CGPoint(x: w * 0.54, y: 0))
                    p.addLine(to: CGPoint(x: w * 0.40, y: h))
                    p.addLine(to: CGPoint(x: 0, y: h))
                    p.closeSubpath()
                }
                .fill(FFColor.warmBackground)
                RadialGradient(colors: [FFColor.ember.opacity(0.22), .clear], center: UnitPoint(x: 0.25, y: 0.55), startRadius: 10, endRadius: geo.size.width * 0.35)
                RadialGradient(colors: [FFColor.glacier.opacity(0.16), .clear], center: UnitPoint(x: 0.78, y: 0.5), startRadius: 10, endRadius: geo.size.width * 0.35)
            }
        }
        .ignoresSafeArea()
    }
}

/// Dark rounded chip (coins, player, timer).
struct Chip<Content: View>: View {
    var fill: Color = Color.black.opacity(0.35)
    @ViewBuilder var content: Content
    var body: some View {
        HStack(spacing: 8) { content }
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .background(Capsule().fill(fill))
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
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.black.opacity(0.35)))
        }
        .accessibilityLabel(label)
    }
}

struct ScreenTitle: View {
    let text: String
    var body: some View {
        Text(text).font(FFFont.display(28)).foregroundStyle(FFColor.snow).oneLine(0.8)
            .accessibilityIdentifier("screen.title")
    }
}

/// "Flare & Frost" wordmark in the two hero colours.
struct Wordmark: View {
    var size: CGFloat = 40
    var body: some View {
        (Text("Flare").foregroundColor(FFColor.emberText) + Text(" & ").foregroundColor(FFColor.snow) + Text("Frost").foregroundColor(FFColor.frost))
            .font(FFFont.display(size))
            .accessibilityLabel("Flare and Frost")
    }
}

/// Hero portrait from the asset catalog.
struct HeroImage: View {
    let hero: Hero
    var height: CGFloat = 120
    var body: some View {
        Image(hero == .flare ? "flare" : "frost")
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .frame(height: height)
            .accessibilityHidden(true)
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
        HeroImage(hero: skin.hero, height: height)
            .grayscale(skin.recolor ? 1 : 0)
            .brightness(skin.recolor ? 0.28 : 0)   // light core (#FFE7A3) after the multiply below
            .colorMultiply(skin.tint == .clear ? .white : skin.tint)
            .shadow(color: skin.outline ? Color.white.opacity(0.55) : .clear, radius: skin.outline ? 1.2 : 0)
            .shadow(color: skin.outline ? Color.white.opacity(0.35) : .clear, radius: skin.outline ? 2.5 : 0)
            .shadow(color: skin.glow ? skin.tint.opacity(0.9) : .clear, radius: skin.glow ? height * 0.12 : 0)
            .overlay(alignment: .top) {
                if let o = skin.overlay {
                    Image(systemName: o).font(.system(size: height * 0.24, weight: .bold))
                        .foregroundStyle(FFColor.gold)
                        .shadow(color: .black.opacity(0.5), radius: 2)
                        .offset(y: -height * 0.08)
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
                    .background(GeometryReader { g in Color.clear.preference(key: NaturalSize.self, value: g.size) })
                    .scaleEffect(s, anchor: .top)
                    .frame(width: geo.size.width, height: geo.size.height, alignment: .top)
            }
            .onPreferenceChange(NaturalSize.self) { natural = $0 }
        }
    }
}

private struct NaturalSize: PreferenceKey {
    static var defaultValue: CGSize = .zero
    static func reduce(value: inout CGSize, nextValue: () -> CGSize) { value = nextValue() }
}

/// Screen-size switches for the shortest phones (iPhone SE: 667 x 375 in landscape, no safe-area margins).
enum FFLayout {
    static var isSmall: Bool { let b = UIScreen.main.bounds; return max(b.width, b.height) < 700 }
    /// Side margin of list screens. Phones with a notch already get the safe-area inset on top of this.
    static var side: CGFloat { isSmall ? 24 : 56 }
}
