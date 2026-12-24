// SceneArt.swift
// Textures for the premium "Enchanted Temple" level look (designer hand-off, P4 + style board),
// drawn once with Core Graphics and cached. Glows are pre-rendered radial sprites drawn with
// additive blending, never live blur (hand-off rule: steady 60 fps on iPhone SE).

import SpriteKit
import SwiftUI
import UIKit

enum SceneArt {
    private static var cache: [String: SKTexture] = [:]

    private static func texture(_ key: String, size: CGSize, draw: (CGContext, CGSize) -> Void) -> SKTexture {
        if let t = cache[key] { return t }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 2
        format.opaque = false
        let img = UIGraphicsImageRenderer(size: size, format: format).image { ctx in draw(ctx.cgContext, size) }
        let t = SKTexture(image: img)
        cache[key] = t
        return t
    }

    private static func cg(_ hex: String, _ a: CGFloat = 1) -> CGColor {
        UIColor(Color(hex: hex)).withAlphaComponent(a).cgColor
    }

    private static func linear(_ ctx: CGContext, _ colors: [CGColor], from: CGPoint, to: CGPoint) {
        let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors as CFArray, locations: nil)!
        ctx.drawLinearGradient(g, start: from, end: to, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }

    /// Soft round glow, white in the centre fading to clear. Tint it with `color` + `colorBlendFactor = 1`.
    static var glow: SKTexture {
        texture("glow", size: CGSize(width: 128, height: 128)) { ctx, s in
            let colors = [UIColor.white.cgColor, UIColor.white.withAlphaComponent(0.35).cgColor, UIColor.white.withAlphaComponent(0).cgColor]
            let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors as CFArray, locations: [0, 0.4, 1])!
            ctx.drawRadialGradient(g, startCenter: CGPoint(x: s.width / 2, y: s.height / 2), startRadius: 0,
                                   endCenter: CGPoint(x: s.width / 2, y: s.height / 2), endRadius: s.width / 2, options: [])
        }
    }

    /// Soft radial glow with a fuller centre (R3-7, R3-6): 100 % in the middle, 45 % at half radius, 0 at the edge.
    static var soft: SKTexture {
        texture("soft", size: CGSize(width: 128, height: 128)) { ctx, s in
            let colors = [UIColor.white.cgColor, UIColor.white.withAlphaComponent(0.45).cgColor, UIColor.white.withAlphaComponent(0).cgColor]
            let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors as CFArray, locations: [0, 0.5, 1])!
            ctx.drawRadialGradient(g, startCenter: CGPoint(x: s.width / 2, y: s.height / 2), startRadius: 0,
                                   endCenter: CGPoint(x: s.width / 2, y: s.height / 2), endRadius: s.width / 2, options: [])
        }
    }

    /// A soft (not additive) glow sprite in a colour, for the hero aura and floor light.
    static func softSprite(_ color: UIColor, size: CGSize, alpha: CGFloat, additive: Bool = true) -> SKSpriteNode {
        let n = SKSpriteNode(texture: soft, size: size)
        n.color = color
        n.colorBlendFactor = 1
        n.blendMode = additive ? .add : .alpha
        n.alpha = alpha
        return n
    }

    /// Bricks continuing below the level floor on tall screens (iPad, R3-2), darkening with depth.
    static func brickBand(cols: Int, rows: Int, ts: CGFloat, warm: Bool, world: Int = 0) -> SKTexture {
        let size = CGSize(width: CGFloat(cols) * ts, height: CGFloat(rows) * ts)
        return texture("band-\(cols)x\(rows)-\(Int(ts))-\(warm)-w\(world)", size: size) { ctx, s in
            let tile = brick(ts: ts, topEdge: false, warm: warm, world: world).cgImage()
            for r in 0..<rows { for c in 0..<cols {
                ctx.draw(tile, in: CGRect(x: CGFloat(c) * ts, y: CGFloat(r) * ts, width: ts, height: ts))
            } }
            linear(ctx, [cg("#05040C", 0.15), cg("#05040C", 0.85)], from: .zero, to: CGPoint(x: 0, y: s.height))
        }
    }

    /// An additive glow sprite in a colour.
    static func glowSprite(_ color: UIColor, size: CGSize, alpha: CGFloat) -> SKSpriteNode {
        let n = SKSpriteNode(texture: glow, size: size)
        n.color = color
        n.colorBlendFactor = 1
        n.blendMode = .add
        n.alpha = alpha
        return n
    }

    /// Stone bricks for one tile: brick face, grout, light top edge, dark bottom edge.
    /// World 3 Steam Works: brass/rust bricks; World 4 Neon Depths: violet bricks with a magenta rim
    /// (designer R5-9, until their tile sets arrive).
    static func brick(ts: CGFloat, topEdge: Bool, warm: Bool, world: Int = 0) -> SKTexture {
        texture("brick-\(Int(ts))-\(topEdge)-\(warm)-w\(world)", size: CGSize(width: ts, height: ts)) { ctx, s in
            let grout = world == 3 ? "#2E1C12" : world == 4 ? "#1A0F33" : world == 5 ? "#151D2B" : "#26233E"
            ctx.setFillColor(cg(grout)); ctx.fill(CGRect(origin: .zero, size: s))   // grout
            let face = world == 3 ? ["#7A4A2A", "#633B22"] : world == 4 ? ["#3A2266", "#2E1B54"] : world == 5 ? ["#44546E", "#35435A"]
                : (warm ? ["#463A5A", "#3A3656"] : ["#3E4166", "#33355A"])
            let rows: [(CGFloat, [CGFloat])] = [(0, [0, 0.5]), (0.5, [0.25, 0.75])]
            for (y0, xs) in rows {
                var starts = xs
                if y0 > 0 { starts = [-0.25, 0.25, 0.75] }
                for x0 in starts {
                    let r = CGRect(x: x0 * s.width + 1, y: y0 * s.height + 1, width: s.width * 0.5 - 2, height: s.height * 0.5 - 2)
                    ctx.saveGState()
                    ctx.addPath(UIBezierPath(roundedRect: r, cornerRadius: 2).cgPath)
                    ctx.clip()
                    linear(ctx, [cg(face[0]), cg(face[1])], from: CGPoint(x: 0, y: r.minY), to: CGPoint(x: 0, y: r.maxY))
                    ctx.restoreGState()
                }
            }
            if topEdge {
                ctx.setFillColor(cg(world == 3 ? "#C98A4E" : world == 4 ? "#E05AD8" : world == 5 ? "#B8D0EA" : "#6E6894")); ctx.fill(CGRect(x: 0, y: 0, width: s.width, height: 3))
                ctx.setFillColor(cg("#FFFFFF", 0.12)); ctx.fill(CGRect(x: 0, y: 3, width: s.width, height: 1))
            }
            ctx.setFillColor(cg("#120F24", 0.45)); ctx.fill(CGRect(x: 0, y: s.height - 2, width: s.width, height: 2))
        }
    }

    /// Vertical gradient body for liquids.
    static func liquid(_ kind: String, size: CGSize) -> SKTexture {
        let stops: [String]
        switch kind {
        case "lava": stops = ["#FFE38A", "#FF6A1F", "#D42E0C", "#8A1606"]
        case "water": stops = ["#8EE0FF", "#2E95E8", "#1660B0", "#0B3466"]
        default: stops = ["#D8B8FF", "#9B5CFF", "#6A2FD0", "#3A1580"]
        }
        return texture("liquid-\(kind)-\(Int(size.width))x\(Int(size.height))", size: size) { ctx, s in
            linear(ctx, stops.map { cg($0) }, from: .zero, to: CGPoint(x: 0, y: s.height * 1.4))
        }
    }

    /// Ice bridge tile: white to sky blue, white rim.
    static func ice(ts: CGFloat) -> SKTexture {
        texture("icebridge-\(Int(ts))", size: CGSize(width: ts, height: ts)) { ctx, s in
            linear(ctx, [cg("#FFFFFF"), cg("#BFEFFF"), cg("#7FD0FF")], from: .zero, to: CGPoint(x: 0, y: s.height))
            ctx.setStrokeColor(cg("#FFFFFF", 0.9)); ctx.setLineWidth(2)
            ctx.stroke(CGRect(x: 1, y: 1, width: s.width - 2, height: s.height - 2))
            ctx.setFillColor(cg("#FFFFFF", 0.8)); ctx.fill(CGRect(x: 5, y: 5, width: 9, height: 2.5))
        }
    }

    /// Ice wall block from the style board: pale glassy block with a highlight.
    static func iceWall(ts: CGFloat) -> SKTexture {
        texture("icewall-\(Int(ts))", size: CGSize(width: ts, height: ts)) { ctx, s in
            let r = CGRect(x: 1, y: 1, width: s.width - 2, height: s.height - 2)
            ctx.addPath(UIBezierPath(roundedRect: r, cornerRadius: 4).cgPath); ctx.clip()
            linear(ctx, [cg("#E6F7FF"), cg("#9FDCFF"), cg("#5BB8F0")], from: .zero, to: CGPoint(x: 0, y: s.height))
            ctx.resetClip()
            ctx.setStrokeColor(cg("#FFFFFF", 0.85)); ctx.setLineWidth(1.5)
            ctx.addPath(UIBezierPath(roundedRect: r, cornerRadius: 4).cgPath); ctx.strokePath()
            ctx.setFillColor(cg("#FFFFFF", 0.75)); ctx.fill(CGRect(x: 6, y: 6, width: 10, height: 3))
        }
    }

    /// Rune door: arched, gold frame, glowing core in the hero colour.
    static func door(hero: Hero, size: CGSize) -> SKTexture {
        texture("door-\(hero)-\(Int(size.width))x\(Int(size.height))", size: size) { ctx, s in
            let r = CGRect(origin: .zero, size: s).insetBy(dx: 2, dy: 2)
            let arch = UIBezierPath()
            arch.move(to: CGPoint(x: r.minX, y: r.maxY))
            arch.addLine(to: CGPoint(x: r.minX, y: r.minY + r.width / 2))
            arch.addArc(withCenter: CGPoint(x: r.midX, y: r.minY + r.width / 2), radius: r.width / 2, startAngle: .pi, endAngle: 0, clockwise: true)
            arch.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
            arch.close()
            ctx.saveGState()
            ctx.addPath(arch.cgPath); ctx.clip()
            let core = hero == .flare ? ["#FFB070", "#E0581E", "#4A1606"] : ["#BFEFFF", "#2E95E8", "#06223F"]
            let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: core.map { cg($0) } as CFArray, locations: [0, 0.45, 1])!
            ctx.drawRadialGradient(g, startCenter: CGPoint(x: r.midX, y: r.midY + r.height * 0.15), startRadius: 0,
                                   endCenter: CGPoint(x: r.midX, y: r.midY), endRadius: r.height * 0.75, options: [.drawsAfterEndLocation])
            ctx.restoreGState()
            ctx.setStrokeColor(cg("#F5C46B")); ctx.setLineWidth(3.5)
            ctx.addPath(arch.cgPath); ctx.strokePath()
            ctx.setStrokeColor(cg("#FFE7A0", 0.6)); ctx.setLineWidth(1)
            ctx.addPath(arch.cgPath); ctx.strokePath()
        }
    }

    /// Faceted gem in the hero colour.
    static func gem(hero: Hero) -> SKTexture {
        texture("gem-\(hero)", size: CGSize(width: 20, height: 24)) { ctx, s in
            let p = UIBezierPath()
            p.move(to: CGPoint(x: s.width / 2, y: s.height - 1))
            p.addLine(to: CGPoint(x: 1, y: s.height * 0.32))
            p.addLine(to: CGPoint(x: s.width * 0.26, y: 1))
            p.addLine(to: CGPoint(x: s.width * 0.74, y: 1))
            p.addLine(to: CGPoint(x: s.width - 1, y: s.height * 0.32))
            p.close()
            ctx.saveGState(); ctx.addPath(p.cgPath); ctx.clip()
            let c = hero == .flare ? ["#FFC8A8", "#FF6A2B", "#B83008"] : ["#E6F7FF", "#3FA9F5", "#1660B0"]
            linear(ctx, c.map { cg($0) }, from: .zero, to: CGPoint(x: 0, y: s.height))
            // Facets.
            ctx.setStrokeColor(cg("#FFFFFF", 0.45)); ctx.setLineWidth(0.8)
            ctx.move(to: CGPoint(x: 1, y: s.height * 0.32)); ctx.addLine(to: CGPoint(x: s.width - 1, y: s.height * 0.32))
            ctx.move(to: CGPoint(x: s.width * 0.26, y: 1)); ctx.addLine(to: CGPoint(x: s.width / 2, y: s.height - 1))
            ctx.move(to: CGPoint(x: s.width * 0.74, y: 1)); ctx.addLine(to: CGPoint(x: s.width / 2, y: s.height - 1))
            ctx.strokePath()
            ctx.restoreGState()
            ctx.setStrokeColor(cg("#FFFFFF", 0.7)); ctx.setLineWidth(1)
            ctx.addPath(p.cgPath); ctx.strokePath()
        }
    }

    /// Gold plate / platform bar with a light top.
    static func goldBar(size: CGSize) -> SKTexture {
        texture("goldbar-\(Int(size.width))x\(Int(size.height))", size: size) { ctx, s in
            let r = CGRect(origin: .zero, size: s)
            ctx.addPath(UIBezierPath(roundedRect: r, cornerRadius: min(5, s.height / 2)).cgPath); ctx.clip()
            linear(ctx, [cg("#FFF0B0"), cg("#FFC23E"), cg("#C98410")], from: .zero, to: CGPoint(x: 0, y: s.height))
        }
    }

    /// Moving platform: stone slab with a gold trim.
    static func slab(size: CGSize) -> SKTexture {
        texture("slab-\(Int(size.width))x\(Int(size.height))", size: size) { ctx, s in
            let r = CGRect(origin: .zero, size: s).insetBy(dx: 1, dy: 1)
            let path = UIBezierPath(roundedRect: r, cornerRadius: 5)
            ctx.saveGState(); ctx.addPath(path.cgPath); ctx.clip()
            linear(ctx, [cg("#5A5480"), cg("#3A3656"), cg("#26233E")], from: .zero, to: CGPoint(x: 0, y: s.height))
            ctx.setFillColor(cg("#F5C46B")); ctx.fill(CGRect(x: 0, y: 0, width: s.width, height: 3))
            ctx.restoreGState()
            ctx.setStrokeColor(cg("#F5C46B", 0.8)); ctx.setLineWidth(1.5)
            ctx.addPath(path.cgPath); ctx.strokePath()
        }
    }

    /// Wooden crate with iron corners.
    static func crate(ts: CGFloat) -> SKTexture {
        texture("crate-\(Int(ts))", size: CGSize(width: ts, height: ts)) { ctx, s in
            let r = CGRect(origin: .zero, size: s).insetBy(dx: 1, dy: 1)
            ctx.saveGState(); ctx.addPath(UIBezierPath(roundedRect: r, cornerRadius: 4).cgPath); ctx.clip()
            linear(ctx, [cg("#9A7550"), cg("#6B4E33")], from: .zero, to: CGPoint(x: 0, y: s.height))
            ctx.setStrokeColor(cg("#4A3422")); ctx.setLineWidth(2)
            ctx.move(to: CGPoint(x: 5, y: 5)); ctx.addLine(to: CGPoint(x: s.width - 5, y: s.height - 5))
            ctx.move(to: CGPoint(x: s.width - 5, y: 5)); ctx.addLine(to: CGPoint(x: 5, y: s.height - 5))
            ctx.strokePath()
            ctx.restoreGState()
            ctx.setStrokeColor(cg("#C9A070")); ctx.setLineWidth(1.5)
            ctx.addPath(UIBezierPath(roundedRect: r, cornerRadius: 4).cgPath); ctx.strokePath()
        }
    }

    /// Cave backdrop behind the level: dark gradient, far arches and hanging icicles.
    static func cave(size: CGSize, warm: Bool) -> SKTexture {
        texture("cave-\(Int(size.width))x\(Int(size.height))-\(warm)", size: size) { ctx, s in
            // R3-6: warm on the left to cold on the right (#3A1A20 -> #10264A), darker towards the top
            // and the floor so the level reads in front of it.
            let sideColors = warm ? ["#3A1A20", "#22182E", "#10264A"] : ["#2A1A2E", "#16203E", "#10264A"]
            linear(ctx, sideColors.map { cg($0) }, from: .zero, to: CGPoint(x: s.width, y: 0))
            linear(ctx, [cg("#05040C", 0.45), cg("#05040C", 0), cg("#05040C", 0.35)], from: .zero, to: CGPoint(x: 0, y: s.height))
            // Far arches.
            ctx.setFillColor(cg("#000000", 0.18))
            let w = s.width / 5
            for i in 0..<5 {
                let r = CGRect(x: CGFloat(i) * w + w * 0.1, y: s.height * 0.35, width: w * 0.8, height: s.height)
                let p = UIBezierPath()
                p.move(to: CGPoint(x: r.minX, y: r.maxY)); p.addLine(to: CGPoint(x: r.minX, y: r.minY + r.width / 2))
                p.addArc(withCenter: CGPoint(x: r.midX, y: r.minY + r.width / 2), radius: r.width / 2, startAngle: .pi, endAngle: 0, clockwise: true)
                p.addLine(to: CGPoint(x: r.maxX, y: r.maxY)); p.close()
                ctx.addPath(p.cgPath); ctx.fillPath()
            }
            // Icicles along the top.
            ctx.setFillColor(cg(warm ? "#3A2E48" : "#2A3C6A", 0.75))
            var x: CGFloat = 12
            var i = 0
            while x < s.width {
                let len = CGFloat([22, 12, 30, 16, 26][i % 5])
                ctx.move(to: CGPoint(x: x - 7, y: 0)); ctx.addLine(to: CGPoint(x: x, y: len)); ctx.addLine(to: CGPoint(x: x + 7, y: 0))
                ctx.fillPath()
                x += CGFloat([70, 110, 85, 130][i % 4]); i += 1
            }
        }
    }

    /// Embers rising (warm worlds) or snow falling (cold worlds). Under 40 particles on screen.
    static func ambient(warm: Bool, width: CGFloat, height: CGFloat) -> SKEmitterNode {
        let e = SKEmitterNode()
        e.particleTexture = glow
        e.particleColor = warm ? UIColor(Color(hex: "#FFB24A")) : UIColor(Color(hex: "#EAF8FF"))
        e.particleColorBlendFactor = 1
        e.particleBlendMode = .add
        // R3-6: 20-30 on screen, spread over the whole level so they are visible everywhere.
        e.particleBirthRate = 5
        e.particleLifetime = 5.5
        e.particleLifetimeRange = 1.5
        e.particleSize = CGSize(width: 10, height: 10)
        e.particleScaleRange = 0.5
        e.particleAlpha = 0.95
        e.particleAlphaRange = 0.2
        e.particleAlphaSequence = SKKeyframeSequence(keyframeValues: [0, 0.95, 0.95, 0], times: [0, 0.15, 0.7, 1])
        e.particlePositionRange = CGVector(dx: width, dy: height)
        e.particleSpeed = warm ? 22 : 18
        e.particleSpeedRange = 8
        e.emissionAngle = warm ? .pi / 2 : -.pi / 2
        e.emissionAngleRange = 0.5
        e.position = CGPoint(x: width / 2, y: height / 2)
        e.advanceSimulationTime(6)
        e.zPosition = 12
        return e
    }
}
