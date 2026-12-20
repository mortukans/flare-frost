// PremiumTheme.swift
// Flare & Frost — premium "Enchanted Temple" look in SwiftUI.
// Builds on Theme.swift from the first handoff (Color(hex:), FFColor, FFFont).
// From the designer's premium hand-off (code/PremiumTheme.swift), extended with the background,
// stars, coins, gems, pedestals and hero art the redesigned screens share.

import SwiftUI

enum PColor {
    static let night = Color(hex: "#090A1C")
    static let trimGold = Color(hex: "#F5C46B")
    static let trimGoldLight = Color(hex: "#FFE7A0")
    static let textPrimary = Color(hex: "#F6F1E6")
    static let textSecondary = Color(hex: "#C3C6DD")

    static let rarityCommon = Color(hex: "#A9ADC6")
    static let rarityRare = Color(hex: "#3FA9F5")
    static let rarityEpic = Color(hex: "#B07CFF")
    static let rarityLegendary = Color(hex: "#FFC13B")
    static let templeStone = Color(hex: "#1C1A38")
    static let sunGold = Color(hex: "#FFC13B")
}

/// Glossy gem button: three-stop gradient, inner highlight, solid edge, coloured glow.
struct GemButtonStyle: ButtonStyle {
    enum Kind { case fire, ice, gold, glass }
    var kind: Kind = .fire
    var height: CGFloat = 56

    private var stops: [Color] {
        switch kind {
        case .fire: return [Color(hex: "#FFA162"), Color(hex: "#F2601F"), Color(hex: "#C9400F")]
        case .ice: return [Color(hex: "#8EDCFF"), Color(hex: "#2E95E8"), Color(hex: "#1A66BE")]
        case .gold: return [Color(hex: "#FFF0B0"), Color(hex: "#FFC23E"), Color(hex: "#E08F0E")]
        case .glass: return [Color(red: 70/255, green: 74/255, blue: 130/255).opacity(0.9),
                             Color(red: 36/255, green: 38/255, blue: 76/255).opacity(0.95)]
        }
    }
    private var edge: Color {
        switch kind {
        case .fire: return Color(hex: "#7E2406")
        case .ice: return Color(hex: "#0C3A78")
        case .gold: return Color(hex: "#8A5200")
        case .glass: return Color(hex: "#15172E")
        }
    }
    private var glow: Color {
        switch kind {
        case .fire: return Color(hex: "#FF6A2B")
        case .ice: return Color(hex: "#3FA9F5")
        case .gold: return Color(hex: "#FFC13B")
        case .glass: return .black
        }
    }
    private var textColor: Color { kind == .gold ? Color(hex: "#3A1E00") : .white }

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        configuration.label
            .font(FFFont.display(20))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, 10)
            .foregroundStyle(textColor)
            .shadow(color: .black.opacity(kind == .gold ? 0 : 0.25), radius: 0, x: 0, y: 2)
            .frame(maxWidth: .infinity, minHeight: height)
            .background(
                ZStack {
                    shape.fill(edge).offset(y: pressed ? 0 : 5)            // pressed edge
                        .opacity(pressed ? 0 : 1)
                    shape.fill(LinearGradient(colors: stops, startPoint: .top, endPoint: .bottom))
                    // inner bottom shade
                    shape.fill(LinearGradient(colors: [.clear, .black.opacity(0.18)], startPoint: .center, endPoint: .bottom))
                    shape.strokeBorder(.white.opacity(0.28), lineWidth: 1)
                    // inner top highlight
                    shape.inset(by: 1.5)
                        .trim(from: 0.0, to: 1.0)
                        .stroke(LinearGradient(colors: [.white.opacity(0.45), .clear],
                                               startPoint: .top, endPoint: .center), lineWidth: 2)
                }
                .shadow(color: glow.opacity(pressed ? 0.25 : 0.5), radius: 13, x: 0, y: 10)
            )
            .offset(y: pressed ? 5 : 0)
            .animation(.easeOut(duration: 0.08), value: pressed)
            .sensoryFeedback(.impact(weight: .medium), trigger: pressed)
    }
}

/// Frosted glass panel with gold trim.
struct GlassPanel: ViewModifier {
    var radius: CGFloat = 20
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content
            .background(
                ZStack {
                    shape.fill(.ultraThinMaterial)
                    shape.fill(LinearGradient(colors: [Color(red: 40/255, green: 42/255, blue: 86/255).opacity(0.80),
                                                       Color(red: 17/255, green: 18/255, blue: 42/255).opacity(0.86)],
                                              startPoint: .top, endPoint: .bottom))
                    shape.strokeBorder(PColor.trimGold.opacity(0.32), lineWidth: 1)
                }
                .shadow(color: .black.opacity(0.45), radius: 16, x: 0, y: 14)
            )
            .environment(\.colorScheme, .dark)
    }
}

extension View {
    func glassPanel(radius: CGFloat = 20) -> some View { modifier(GlassPanel(radius: radius)) }

    /// Gold gradient title text with a hard drop shadow.
    func goldTitle(_ colors: [Color] = [Color(hex: "#FFFBEF"), Color(hex: "#F5C46B")]) -> some View {
        self.foregroundStyle(LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom))
            .shadow(color: .black.opacity(0.35), radius: 0, x: 0, y: 3)
    }
}

/// The logo as text: three gradient words.
struct LogoView: View {
    var size: CGFloat = 44
    var body: some View {
        HStack(spacing: 0) {
            Text("Flare").foregroundStyle(LinearGradient(colors: [Color(hex: "#FFE7A0"), Color(hex: "#FF8A3D"), Color(hex: "#D9381A")], startPoint: .top, endPoint: .bottom))
            Text(" & ").foregroundStyle(LinearGradient(colors: [Color(hex: "#FFFBEF"), Color(hex: "#F5C46B")], startPoint: .top, endPoint: .bottom))
            Text("Frost").foregroundStyle(LinearGradient(colors: [Color(hex: "#F4FCFF"), Color(hex: "#8FD8FF"), Color(hex: "#2F8FE0")], startPoint: .top, endPoint: .bottom))
        }
        .font(FFFont.display(size))
        .shadow(color: .black.opacity(0.4), radius: 0, x: 0, y: 4)
        .shadow(color: Color(hex: "#FFAA5A").opacity(0.25), radius: 18)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Flare and Frost")
    }
}

/// Rising embers (warm side) or falling snow (cold side). Stops with Reduce Motion.
struct AmbientParticles: View {
    enum Kind { case embers, snow }
    var kind: Kind
    var count = 14
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { timeline in
            Canvas { ctx, size in
                let t = timeline.date.timeIntervalSinceReferenceDate
                for i in 0..<count {
                    let seed = Double(i) * 12.9898
                    let x = CGFloat(sin(seed) * 0.5 + 0.5) * size.width
                    let speed = 20 + (cos(seed) * 0.5 + 0.5) * 20
                    // With Reduce Motion the timeline is paused: particles stay where they are.
                    let phase = CGFloat((t * speed / 120 + Double(i) * 0.37).truncatingRemainder(dividingBy: 1))
                    let y = kind == .embers ? size.height * (1 - phase) : size.height * phase
                    let r: CGFloat = kind == .embers ? 2.0 : 1.5
                    let color: Color = kind == .embers ? Color(hex: "#FFB24A") : Color(hex: "#EAF8FF")
                    ctx.opacity = kind == .embers ? Double(1 - phase) : 0.8
                    ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: r * 2, height: r * 2)), with: .color(color))
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}


extension ButtonStyle where Self == GemButtonStyle {
    static func gem(_ kind: GemButtonStyle.Kind, height: CGFloat = 56) -> GemButtonStyle { GemButtonStyle(kind: kind, height: height) }
}

// MARK: - Temple background

/// The lit temple behind every menu: warm light from the left, cold from the right, dark arches,
/// icicles at the top and drifting embers and snow (stopped by Reduce Motion).
struct TempleBackground: View {
    enum Mood { case split, night, cold, gold }
    var mood: Mood = .split
    var particles = true

    private var colors: [Color] {
        switch mood {
        case .split: return [Color(hex: "#2A0E06"), Color(hex: "#1E0C10"), Color(hex: "#0D1130"), Color(hex: "#071A33")]
        case .night: return [Color(hex: "#1A0E1E"), Color(hex: "#110F2A"), Color(hex: "#0B0F2A"), Color(hex: "#090A1C")]
        case .cold: return [Color(hex: "#0E1838"), Color(hex: "#0B1A3A"), Color(hex: "#081733"), Color(hex: "#061226")]
        case .gold: return [Color(hex: "#2A1806"), Color(hex: "#1E1008"), Color(hex: "#140D14"), Color(hex: "#0C0A18")]
        }
    }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            ZStack {
                LinearGradient(colors: colors, startPoint: .leading, endPoint: .trailing)
                // Temple arches, darker than the wall.
                ArchShape().fill(Color.black.opacity(0.20)).frame(width: w * 0.30, height: h * 0.78).position(x: w * 0.06, y: h * 0.62)
                ArchShape().fill(Color.black.opacity(0.18)).frame(width: w * 0.30, height: h * 0.78).position(x: w * 0.96, y: h * 0.62)
                RadialGradient(colors: [Color(red: 1, green: 0.43, blue: 0.16).opacity(mood == .cold ? 0.08 : 0.30), .clear],
                               center: UnitPoint(x: 0.18, y: 0.62), startRadius: 4, endRadius: w * 0.42)
                RadialGradient(colors: [Color(red: 0.27, green: 0.67, blue: 1).opacity(mood == .gold ? 0.06 : 0.24), .clear],
                               center: UnitPoint(x: 0.82, y: 0.45), startRadius: 4, endRadius: w * 0.42)
                if mood == .gold {
                    RadialGradient(colors: [PColor.sunGold.opacity(0.18), .clear], center: UnitPoint(x: 0.25, y: 0.3), startRadius: 4, endRadius: w * 0.5)
                }
                Icicles().fill(Color(hex: "#3B4A78").opacity(0.55)).frame(width: w * 0.32, height: 46).position(x: w * 0.74, y: 23)
                if particles {
                    HStack(spacing: 0) {
                        AmbientParticles(kind: .embers, count: 10).frame(width: w * 0.45)
                        Spacer(minLength: 0)
                        AmbientParticles(kind: .snow, count: 12).frame(width: w * 0.45)
                    }
                    .opacity(0.8)
                }
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

struct ArchShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let rad = r.width / 2
        p.move(to: CGPoint(x: r.minX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX, y: r.minY + rad))
        p.addArc(center: CGPoint(x: r.midX, y: r.minY + rad), radius: rad, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        p.closeSubpath()
        return p
    }
}

/// A row of icicles hanging from the top edge.
struct Icicles: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let spots: [(CGFloat, CGFloat, CGFloat)] = [(0.05, 0.08, 1.0), (0.32, 0.06, 0.55), (0.62, 0.07, 0.85), (0.9, 0.05, 0.6)]
        for (x, half, len) in spots {
            p.move(to: CGPoint(x: r.minX + r.width * (x - half), y: r.minY))
            p.addLine(to: CGPoint(x: r.minX + r.width * x, y: r.minY + r.height * len))
            p.addLine(to: CGPoint(x: r.minX + r.width * (x + half), y: r.minY))
            p.closeSubpath()
        }
        return p
    }
}

// MARK: - Rewards: stars, coins, gems

/// The gold star from the brand art; empty stars are a dark outline.
struct StarView: View {
    var filled = true
    var size: CGFloat = 24
    var body: some View {
        Group {
            if filled {
                Image("star-gold").resizable().interpolation(.high).scaledToFit()
            } else {
                Image(systemName: "star.fill").resizable().scaledToFit()
                    .foregroundStyle(Color(hex: "#2A2850"))
                    .overlay(Image(systemName: "star").resizable().scaledToFit().foregroundStyle(Color(hex: "#4A4670")))
                    .padding(size * 0.06)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Gold coin: ring with a lighter centre.
struct CoinIcon: View {
    var size: CGFloat = 22
    var body: some View {
        ZStack {
            Circle().fill(LinearGradient(colors: [Color(hex: "#FFE38A"), Color(hex: "#FFC13B"), Color(hex: "#E08F0E")], startPoint: .top, endPoint: .bottom))
            Circle().strokeBorder(Color(hex: "#B36B00"), lineWidth: size * 0.12).padding(size * 0.2)
        }
        .frame(width: size, height: size)
        .shadow(color: PColor.sunGold.opacity(0.4), radius: size * 0.25)
        .accessibilityHidden(true)
    }
}

/// Faceted gem in the hero colour.
struct GemIcon: View {
    var hero: Hero
    var size: CGFloat = 18
    var body: some View {
        let colors = hero == .flare ? [Color(hex: "#FFB08A"), Color(hex: "#FF6A2B"), Color(hex: "#C9400F")]
                                    : [Color(hex: "#C8EEFF"), Color(hex: "#3FA9F5"), Color(hex: "#1A66BE")]
        GemShape()
            .fill(LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom))
            .overlay(GemShape().stroke(.white.opacity(0.5), lineWidth: 1))
            .frame(width: size * 0.8, height: size)
            .shadow(color: colors[1].opacity(0.6), radius: size * 0.25)
            .accessibilityHidden(true)
    }
}

struct GemShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.midX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX, y: r.minY + r.height * 0.32))
        p.addLine(to: CGPoint(x: r.minX + r.width * 0.25, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX - r.width * 0.25, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY + r.height * 0.32))
        p.closeSubpath()
        return p
    }
}

// MARK: - Heroes v2

/// Lit stone pedestal under a hero.
struct Pedestal: View {
    var hero: Hero
    var width: CGFloat = 140
    var body: some View {
        ZStack {
            Ellipse().fill(hero.color.opacity(0.45)).frame(width: width * 1.25, height: width * 0.30).blur(radius: width * 0.08)
            Ellipse().fill(LinearGradient(colors: [Color(hex: "#3A3656"), Color(hex: "#1C1A38")], startPoint: .top, endPoint: .bottom))
                .frame(width: width, height: width * 0.16)
                .overlay(Ellipse().stroke(Color(hex: "#6E6894").opacity(0.7), lineWidth: 1.5))
        }
        .accessibilityHidden(true)
    }
}

/// Heroes v2 from the brand SVGs (rendered to PNG). `glow` includes the soft aura ellipse.
struct HeroArt: View {
    enum Mood { case classic, happy }
    var hero: Hero
    var skinId: String? = nil
    var mood: Mood = .classic
    var height: CGFloat = 120
    var glow = true
    var bob = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var up = false

    static func assetName(hero: Hero, skinId: String?, mood: Mood, glow: Bool) -> String {
        var base: String
        switch skinId {
        case "flare.lavaknight": base = "flare-lava-knight"
        case "flare.gold": base = "flare-golden-ember"
        case "frost.aurora": base = "frost-aurora"
        default: base = hero == .flare ? (mood == .happy ? "flare-happy" : "flare-classic") : (mood == .happy ? "frost-happy" : "frost-classic")
        }
        return glow ? base : base + "-noglow"
    }

    var body: some View {
        Image(Self.assetName(hero: hero, skinId: skinId, mood: mood, glow: glow))
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .frame(height: height)
            .offset(y: bob && up && !reduceMotion ? -5 : 0)
            .animation(bob && !reduceMotion ? .easeInOut(duration: hero == .flare ? 1.7 : 1.9).repeatForever(autoreverses: true) : nil, value: up)
            .onAppear { if bob { up = true } }
            .accessibilityHidden(true)
    }
}
