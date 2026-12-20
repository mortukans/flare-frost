// GameScene.swift
// Draws a GameWorld with SpriteKit and drives the fixed 60 Hz step. Grey-box-plus art:
// shapes in the brand colours, the two heroes from the brand PNGs, hazards with patterns
// (waves, bubbles, spikes) so they read without colour.

import SpriteKit
import SwiftUI

final class GameScene: SKScene {
    weak var session: GameSession?
    private(set) var world: GameWorld
    private var last: TimeInterval = 0
    private var accumulator: Double = 0

    private let root = SKNode()
    private var iceNodes: [Int: SKNode] = [:]
    private var frozenNodes: [Int: SKSpriteNode] = [:]
    private var plateNodes: [SKSpriteNode] = []
    private var leverNodes: [SKNode] = []
    private var gateNodes: [SKNode] = []
    private var platformNodes: [SKNode] = []
    private var blockNodes: [SKNode] = []
    private var gemNodes: [SKNode] = []
    private var doorNodes: [Hero: SKShapeNode] = [:]
    private var heroNodes: [Hero: SKSpriteNode] = [:]
    private var glowNodes: [Hero: SKShapeNode] = [:]
    private var ringNodes: [Hero: SKShapeNode] = [:]
    private var tagNodes: [Hero: SKLabelNode] = [:]
    private var landSquash: [Hero: Double] = [:]

    /// Space (in view points) kept clear around the level: the HUD on top, safe-area insets at the sides.
    /// The level is scaled to fit inside what is left (designer review G3, G8).
    var fitInsets: UIEdgeInsets = .zero { didSet { if fitInsets != oldValue { layoutRoot() } } }
    /// Off in the button layout editor, where there is no player to label (review R2-8).
    var showsTags = true

    init(world: GameWorld) {
        self.world = world
        super.init(size: world.size)
        scaleMode = .resizeFill
        anchorPoint = .zero
        addChild(root)
        build()
    }

    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        layoutRoot()
    }

    private func layoutRoot() {
        let w = max(1, size.width - fitInsets.left - fitInsets.right)
        let h = max(1, size.height - fitInsets.top - fitInsets.bottom)
        let scale = min(w / world.size.width, h / world.size.height)
        root.setScale(scale)
        root.position = CGPoint(x: fitInsets.left + (w - world.size.width * scale) / 2,
                                y: fitInsets.bottom + (h - world.size.height * scale) / 2)
    }

    required init?(coder aDecoder: NSCoder) { fatalError("not used") }

    override func didMove(to view: SKView) {
        view.preferredFramesPerSecond = 120
        view.ignoresSiblingOrder = true
    }

    func load(_ world: GameWorld) {
        self.world = world
        root.removeAllChildren()
        iceNodes = [:]; frozenNodes = [:]; plateNodes = []; leverNodes = []; gateNodes = []
        platformNodes = []; blockNodes = []; gemNodes = []; doorNodes = [:]; heroNodes = [:]
        glowNodes = [:]; ringNodes = [:]; tagNodes = [:]
        build()
        layoutRoot()
        accumulator = 0
    }

    // MARK: Loop

    override func update(_ currentTime: TimeInterval) {
        if last == 0 { last = currentTime }
        let dt = min(0.25, currentTime - last)
        last = currentTime
        if let s = session, s.isSimulating {
            accumulator += dt
            var steps = 0
            while accumulator >= Physics.fixedStep && steps < 8 {
                s.fixedStep(Physics.fixedStep)
                accumulator -= Physics.fixedStep
                steps += 1
            }
        } else {
            accumulator = 0
        }
        sync(dt)
    }

    // MARK: Build

    private var worldTint: Color { world.level.world == 2 ? FFColor.coldBackground : Color(hex: "#1A100C") }

    private func build() {
        backgroundColor = UIColor(world.level.world == 2 ? Color(hex: "#070F1A") : Color(hex: "#100B09"))
        let ts = world.ts
        // The floor colour and the faint grid run on past the level edges, under the safe-area bars
        // and the HUD, so the level is not boxed in (review R2-12). Nothing interactive is out there.
        let m = ts * 12
        let floor = SKSpriteNode(color: UIColor(world.level.world == 2 ? Color(hex: "#0A1626") : Color(hex: "#181210")),
                                 size: CGSize(width: world.size.width + 2 * m, height: world.size.height + 2 * m))
        floor.anchorPoint = .zero
        floor.position = CGPoint(x: -m, y: -m)
        floor.zPosition = -11
        root.addChild(floor)
        // Faint tile grid, as in the gameplay screens.
        let grid = CGMutablePath()
        let extra = 12
        for c in -extra...(world.cols + extra) { grid.move(to: CGPoint(x: CGFloat(c) * ts, y: -m)); grid.addLine(to: CGPoint(x: CGFloat(c) * ts, y: world.size.height + m)) }
        for r in -extra...(world.rows + extra) { grid.move(to: CGPoint(x: -m, y: CGFloat(r) * ts)); grid.addLine(to: CGPoint(x: world.size.width + m, y: CGFloat(r) * ts)) }
        let gridNode = SKShapeNode(path: grid)
        gridNode.strokeColor = UIColor.white.withAlphaComponent(0.035)
        gridNode.lineWidth = 1
        gridNode.zPosition = -10
        root.addChild(gridNode)

        buildTiles()
        buildObjects()
        buildDoors()
        buildGems()
        buildHeroes()
    }

    private func buildTiles() {
        let ts = world.ts
        let stone = UIColor(FFColor.stoneLight), edge = UIColor(FFColor.stoneEdge)
        for r in 0..<world.rows {
            var c = 0
            while c < world.cols {
                let t = world.tile(c, r)
                var end = c
                while end + 1 < world.cols && world.tile(end + 1, r) == t && t != .iceWall { end += 1 }
                let run = end - c + 1
                let rect = CGRect(x: CGFloat(c) * ts, y: CGFloat(world.rows - 1 - r) * ts, width: CGFloat(run) * ts, height: ts)
                switch t {
                case .stone:
                    let n = SKSpriteNode(color: stone, size: rect.size)
                    n.anchorPoint = .zero; n.position = rect.origin; n.zPosition = 1
                    root.addChild(n)
                    // Top edge where open air is above.
                    for cc in c...end where world.tile(cc, r - 1) != .stone && r > 0 {
                        let e = SKSpriteNode(color: edge, size: CGSize(width: ts, height: 4))
                        e.anchorPoint = .zero; e.position = CGPoint(x: CGFloat(cc) * ts, y: rect.maxY - 4); e.zPosition = 2
                        root.addChild(e)
                    }
                case .water, .lava, .ooze:
                    addLiquid(t, rect: rect, surface: world.tile(c, r - 1) != t, firstCol: c, row: r, count: run)
                case .iceWall:
                    let n = SKShapeNode(rect: rect.insetBy(dx: 1, dy: 1), cornerRadius: 3)
                    n.fillColor = UIColor(FFColor.frost).withAlphaComponent(0.85)
                    n.strokeColor = UIColor(FFColor.iceWhite)
                    n.lineWidth = 1.5
                    n.zPosition = 2
                    let shine = SKShapeNode(rect: CGRect(x: rect.minX + 6, y: rect.maxY - 12, width: 10, height: 3), cornerRadius: 1.5)
                    shine.fillColor = .white; shine.strokeColor = .clear; shine.alpha = 0.7
                    n.addChild(shine)
                    root.addChild(n)
                    iceNodes[world.key(c, r)] = n
                case .empty:
                    break
                }
                c = end + 1
            }
        }
    }

    private func addLiquid(_ t: Tile, rect: CGRect, surface: Bool, firstCol: Int, row: Int, count: Int) {
        let ts = world.ts
        let fill: UIColor, pattern: UIColor
        switch t {
        case .water: fill = UIColor(Color(hex: "#1E7FD0")); pattern = UIColor(FFColor.frost)
        case .lava: fill = UIColor(Color(hex: "#FF4D1F")); pattern = UIColor(FFColor.gold)
        default: fill = UIColor(Color(hex: "#7A3FE0")); pattern = UIColor(Color(hex: "#B88CFF"))
        }
        let body = SKSpriteNode(color: fill, size: CGSize(width: rect.width, height: surface ? rect.height - 4 : rect.height))
        body.anchorPoint = .zero; body.position = rect.origin; body.zPosition = 3
        root.addChild(body)
        guard surface else { return }
        let top = rect.maxY - 4
        switch t {
        case .water:
            let path = CGMutablePath()
            path.move(to: CGPoint(x: rect.minX, y: top))
            var x = rect.minX
            while x < rect.maxX {
                path.addQuadCurve(to: CGPoint(x: min(rect.maxX, x + 16), y: top), control: CGPoint(x: x + 8, y: top + 7))
                x += 16
            }
            let wave = SKShapeNode(path: path)
            wave.strokeColor = pattern; wave.lineWidth = 3; wave.zPosition = 4
            root.addChild(wave)
            wave.run(.repeatForever(.sequence([.moveBy(x: 4, y: 0, duration: 0.8), .moveBy(x: -4, y: 0, duration: 0.8)])))
            let cap = SKSpriteNode(color: fill, size: CGSize(width: rect.width, height: 4))
            cap.anchorPoint = .zero; cap.position = CGPoint(x: rect.minX, y: top); cap.zPosition = 3; cap.alpha = 0.6
            root.addChild(cap)
        case .lava:
            let cap = SKSpriteNode(color: fill, size: CGSize(width: rect.width, height: 4))
            cap.anchorPoint = .zero; cap.position = CGPoint(x: rect.minX, y: top); cap.zPosition = 3
            root.addChild(cap)
            for i in 0..<max(1, count) {
                let b = SKShapeNode(circleOfRadius: 4)
                b.fillColor = pattern; b.strokeColor = .clear; b.zPosition = 4
                b.position = CGPoint(x: rect.minX + CGFloat(i) * ts + CGFloat((i * 11) % 20) + 6, y: top - 6)
                root.addChild(b)
                let d = 0.9 + Double(i % 3) * 0.35
                b.run(.repeatForever(.sequence([.group([.moveBy(x: 0, y: 6, duration: d), .fadeAlpha(to: 0.2, duration: d)]),
                                                .group([.moveBy(x: 0, y: -6, duration: 0), .fadeAlpha(to: 1, duration: 0)])])))
            }
        default:
            let path = CGMutablePath()
            var x = rect.minX
            path.move(to: CGPoint(x: x, y: top))
            while x < rect.maxX {
                path.addLine(to: CGPoint(x: x + 5, y: top + 8))
                path.addLine(to: CGPoint(x: min(rect.maxX, x + 10), y: top))
                x += 10
            }
            path.addLine(to: CGPoint(x: rect.maxX, y: top - 2))
            path.addLine(to: CGPoint(x: rect.minX, y: top - 2))
            path.closeSubpath()
            let spikes = SKShapeNode(path: path)
            spikes.fillColor = pattern; spikes.strokeColor = .clear; spikes.zPosition = 4
            root.addChild(spikes)
        }
        // Ice bridge overlays for each water surface tile.
        if t == .water {
            for c in firstCol..<(firstCol + count) {
                let tr = world.tileRect(c, row)
                let ice = SKSpriteNode(color: UIColor(FFColor.iceWhite), size: CGSize(width: ts, height: ts))
                ice.anchorPoint = .zero; ice.position = tr.origin; ice.zPosition = 5; ice.isHidden = true
                let edge = SKSpriteNode(color: UIColor(FFColor.frost), size: CGSize(width: ts, height: 4))
                edge.anchorPoint = .zero; edge.position = CGPoint(x: 0, y: ts - 4)
                ice.addChild(edge)
                root.addChild(ice)
                frozenNodes[world.key(c, row)] = ice
            }
        }
    }

    private func buildObjects() {
        for p in world.plates {
            let n = SKSpriteNode(color: UIColor(FFColor.gold), size: p.rect.size)
            n.anchorPoint = .zero; n.position = p.rect.origin; n.zPosition = 6
            root.addChild(n)
            plateNodes.append(n)
        }
        for l in world.levers {
            let node = SKNode()
            node.position = CGPoint(x: l.rect.midX, y: l.rect.minY)
            node.zPosition = 6
            let base = SKShapeNode(rect: CGRect(x: -10, y: 0, width: 20, height: 7), cornerRadius: 3)
            base.fillColor = UIColor(FFColor.stoneEdge); base.strokeColor = .clear
            let stick = SKShapeNode(rect: CGRect(x: -2, y: 0, width: 4, height: 20), cornerRadius: 2)
            stick.fillColor = UIColor(FFColor.snow); stick.strokeColor = .clear
            let knob = SKShapeNode(circleOfRadius: 5)
            knob.position = CGPoint(x: 0, y: 20); knob.fillColor = UIColor(FFColor.gold); knob.strokeColor = .clear
            stick.addChild(knob)
            stick.name = "stick"
            stick.position = CGPoint(x: 0, y: 5)
            stick.zRotation = 0.5
            node.addChild(stick)
            node.addChild(base)
            root.addChild(node)
            leverNodes.append(node)
        }
        for g in world.gates {
            let n = SKShapeNode(rect: CGRect(origin: .zero, size: g.rect.size), cornerRadius: 4)
            n.position = g.rect.origin
            n.fillColor = UIColor(FFColor.gateFill)
            n.strokeColor = UIColor(FFColor.gateBars)
            n.lineWidth = 2
            n.zPosition = 6
            var y: CGFloat = 8
            while y < g.rect.height - 4 {
                let bar = SKSpriteNode(color: UIColor(FFColor.gateBars).withAlphaComponent(0.7), size: CGSize(width: g.rect.width - 8, height: 3))
                bar.anchorPoint = .zero; bar.position = CGPoint(x: 4, y: y)
                n.addChild(bar)
                y += 12
            }
            root.addChild(n)
            gateNodes.append(n)
        }
        for p in world.platforms {
            let n = SKShapeNode(rect: CGRect(origin: .zero, size: p.size), cornerRadius: 4)
            n.fillColor = UIColor(FFColor.stoneEdge)
            n.strokeColor = UIColor(FFColor.gold)
            n.lineWidth = 2
            n.zPosition = 7
            root.addChild(n)
            platformNodes.append(n)
        }
        for _ in world.blocks {
            let n = SKShapeNode(rect: CGRect(x: 0, y: 0, width: 32, height: 32), cornerRadius: 4)
            n.fillColor = UIColor(Color(hex: "#6B5A48"))
            n.strokeColor = UIColor(Color(hex: "#A08868"))
            n.lineWidth = 2
            n.zPosition = 7
            let cross = CGMutablePath()
            cross.move(to: CGPoint(x: 6, y: 6)); cross.addLine(to: CGPoint(x: 26, y: 26))
            cross.move(to: CGPoint(x: 26, y: 6)); cross.addLine(to: CGPoint(x: 6, y: 26))
            let x = SKShapeNode(path: cross)
            x.strokeColor = UIColor(Color(hex: "#A08868")); x.lineWidth = 2
            n.addChild(x)
            root.addChild(n)
            blockNodes.append(n)
        }
        for e in world.elementGates {
            let n = SKShapeNode(rect: e.rect, cornerRadius: 4)
            n.fillColor = UIColor(e.allows == .flare ? FFColor.ember : FFColor.glacier).withAlphaComponent(0.35)
            n.strokeColor = UIColor(e.allows == .flare ? FFColor.ember : FFColor.glacier)
            n.zPosition = 6
            root.addChild(n)
        }
    }

    private func buildDoors() {
        for (h, rect) in world.doors {
            let path = CGMutablePath()
            let r = rect.insetBy(dx: 1, dy: 0)
            path.move(to: CGPoint(x: r.minX, y: r.minY))
            path.addLine(to: CGPoint(x: r.minX, y: r.maxY - r.width / 2))
            path.addArc(center: CGPoint(x: r.midX, y: r.maxY - r.width / 2), radius: r.width / 2, startAngle: .pi, endAngle: 0, clockwise: true)
            path.addLine(to: CGPoint(x: r.maxX, y: r.minY))
            path.closeSubpath()
            let n = SKShapeNode(path: path)
            n.fillColor = UIColor(h == .flare ? Color(hex: "#5A2412") : Color(hex: "#0E3356"))
            n.strokeColor = UIColor(h.color)
            n.lineWidth = 3
            n.zPosition = 5
            n.glowWidth = 0
            root.addChild(n)
            doorNodes[h] = n
        }
    }

    private func buildGems() {
        for g in world.gems {
            let path = CGMutablePath()
            let c = CGPoint(x: g.rect.midX, y: g.rect.midY)
            path.move(to: CGPoint(x: c.x, y: c.y + 9)); path.addLine(to: CGPoint(x: c.x + 8, y: c.y + 1))
            path.addLine(to: CGPoint(x: c.x, y: c.y - 10)); path.addLine(to: CGPoint(x: c.x - 8, y: c.y + 1)); path.closeSubpath()
            let n = SKShapeNode(path: path)
            n.fillColor = UIColor(g.hero == .flare ? FFColor.ember : FFColor.frost)
            n.strokeColor = UIColor.white.withAlphaComponent(0.5)
            n.lineWidth = 1
            n.zPosition = 8
            root.addChild(n)
            n.run(.repeatForever(.sequence([.moveBy(x: 0, y: 3, duration: 0.7), .moveBy(x: 0, y: -3, duration: 0.7)])))
            gemNodes.append(n)
        }
    }

    private func buildHeroes() {
        for h in Hero.allCases {
            guard let b = world.heroes[h] else { continue }
            let glow = SKShapeNode(circleOfRadius: 32)
            glow.fillColor = UIColor(h.color).withAlphaComponent(0.16)
            glow.strokeColor = .clear
            glow.zPosition = 9
            root.addChild(glow)
            glowNodes[h] = glow

            let ring = SKShapeNode(ellipseOf: CGSize(width: 50, height: 58))
            ring.strokeColor = UIColor(h.color).withAlphaComponent(0.55)
            ring.lineWidth = 2
            ring.fillColor = .clear
            ring.zPosition = 9
            root.addChild(ring)
            ringNodes[h] = ring

            let sprite = SKSpriteNode(imageNamed: h == .flare ? "flare" : "frost")
            sprite.size = CGSize(width: 38, height: 46)   // ~1.4 tiles; the hitbox stays 22 x 28 (review G9)
            sprite.anchorPoint = CGPoint(x: 0.5, y: 0)
            sprite.zPosition = 10
            if let skin = session?.skin(for: h), skin.tint != .clear {
                sprite.color = UIColor(skin.tint)
                sprite.colorBlendFactor = 0.45
            }
            root.addChild(sprite)
            heroNodes[h] = sprite

            let tag = SKLabelNode(fontNamed: "Inter-SemiBold")
            tag.fontSize = 11
            tag.fontColor = UIColor(FFColor.gold)
            tag.zPosition = 11
            tag.isHidden = true
            root.addChild(tag)
            tagNodes[h] = tag
            sprite.position = b.pos
        }
    }

    // MARK: Sync

    private func sync(_ dt: Double) {
        let reduce = session?.reducedMotion ?? false
        for (k, n) in iceNodes where n.parent != nil {
            let c = k % world.cols, r = k / world.cols
            if world.tile(c, r) != .iceWall {
                n.removeFromParent()
                if !reduce { burst(at: CGPoint(x: (CGFloat(c) + 0.5) * world.ts, y: world.tileRect(c, r).midY), color: FFColor.frost) }
            }
        }
        for (k, n) in frozenNodes {
            let c = k % world.cols, r = k / world.cols
            let left = world.frozenTimeLeft(c, r)
            n.isHidden = left <= 0
            if left > 0 { n.alpha = left < 1.5 ? CGFloat(0.45 + 0.4 * abs(sin(left * 9))) : 0.92 }
        }
        for (i, p) in world.plates.enumerated() where i < plateNodes.count {
            plateNodes[i].size.height = p.pressed ? 2.5 : 6
            plateNodes[i].color = UIColor(p.pressed ? FFColor.success : FFColor.gold)
        }
        for (i, l) in world.levers.enumerated() where i < leverNodes.count {
            leverNodes[i].childNode(withName: "stick")?.zRotation = l.on ? -0.5 : 0.5
        }
        for (i, g) in world.gates.enumerated() where i < gateNodes.count {
            gateNodes[i].yScale = max(0.04, 1 - g.amount)
            gateNodes[i].alpha = 1 - g.amount * 0.5
            (gateNodes[i] as? SKShapeNode)?.strokeColor = UIColor(g.open ? FFColor.gold : FFColor.gateBars)
        }
        for (i, p) in world.platforms.enumerated() where i < platformNodes.count { platformNodes[i].position = p.origin }
        for (i, b) in world.blocks.enumerated() where i < blockNodes.count { blockNodes[i].position = b.origin }
        for (i, g) in world.gems.enumerated() where i < gemNodes.count {
            if g.collected && !gemNodes[i].isHidden {
                gemNodes[i].isHidden = true
                if !reduce { burst(at: CGPoint(x: g.rect.midX, y: g.rect.midY), color: g.hero == .flare ? FFColor.ember : FFColor.frost) }
            } else if !g.collected { gemNodes[i].isHidden = false }
        }
        let active = session?.activeHero
        let solo = session?.isSolo ?? true
        for h in Hero.allCases {
            guard let b = world.heroes[h], let s = heroNodes[h] else { continue }
            s.position = b.pos
            s.xScale = b.facingRight ? 1 : -1
            s.alpha = b.alive ? 1 : 0.25
            if b.onGround && (landSquash[h] ?? 0) <= 0 && b.vel.dy == 0 && abs(b.vel.dx) < 1 { s.yScale = 1 }
            if b.vel.dy > 200 { s.yScale = reduce ? 1 : 1.08 } else if b.vel.dy < -300 { s.yScale = reduce ? 1 : 1.05 } else if b.onGround { s.yScale = 1 }
            glowNodes[h]?.position = CGPoint(x: b.pos.x, y: b.pos.y + 22)
            ringNodes[h]?.position = CGPoint(x: b.pos.x, y: b.pos.y + 23)
            ringNodes[h]?.isHidden = !(solo ? h == active : !(b.remote))
            if let tag = tagNodes[h] {
                if !showsTags {
                    tag.isHidden = true
                } else if let emote = session?.bubble(for: h) {
                    tag.text = emote
                    tag.fontColor = UIColor(FFColor.snow)
                    tag.isHidden = false
                } else if solo && h != active {
                    tag.text = "waiting"
                    tag.fontColor = UIColor(FFColor.gold)
                    tag.isHidden = false
                } else if !solo && b.remote {
                    tag.text = session?.partnerName ?? "Partner"
                    tag.fontColor = UIColor(FFColor.snow)
                    tag.isHidden = false
                } else {
                    tag.isHidden = true
                }
                tag.position = CGPoint(x: b.pos.x, y: b.pos.y + 52)
            }
            if let door = doorNodes[h] { door.glowWidth = b.atDoor ? 6 : 0 }
        }
    }

    // MARK: Effects

    func powerEffect(_ hero: Hero, hit: Bool) {
        guard let b = world.heroes[hero] else { return }
        let ring = SKShapeNode(circleOfRadius: 10)
        ring.position = CGPoint(x: b.pos.x, y: b.pos.y + 14)
        ring.strokeColor = UIColor(hero == .flare ? FFColor.gold : FFColor.iceWhite)
        ring.lineWidth = 3
        ring.fillColor = UIColor(hero.color).withAlphaComponent(hit ? 0.25 : 0.08)
        ring.zPosition = 12
        root.addChild(ring)
        let radius = CGFloat(hero == .frost ? Powers.freezeRadiusTiles : Powers.heatPulseRadiusTiles) * world.ts
        ring.run(.sequence([.group([.scale(to: radius / 10, duration: 0.3), .fadeOut(withDuration: 0.35)]), .removeFromParent()]))
    }

    func deathEffect(_ hero: Hero) {
        guard let b = world.heroes[hero] else { return }
        burst(at: CGPoint(x: b.pos.x, y: b.pos.y + 14), color: hero.color, count: 14)
        if !(session?.lessShake ?? false) {
            root.run(.sequence([.moveBy(x: 5, y: 0, duration: 0.04), .moveBy(x: -10, y: 0, duration: 0.06), .moveBy(x: 5, y: 0, duration: 0.04)]))
        }
    }

    func pingMarker(at p: CGPoint) {
        let n = SKShapeNode(circleOfRadius: 12)
        n.position = p
        n.strokeColor = UIColor(FFColor.success)
        n.lineWidth = 3
        n.zPosition = 20
        root.addChild(n)
        n.run(.sequence([.repeat(.sequence([.scale(to: 1.5, duration: 0.3), .scale(to: 1, duration: 0.3)]), count: 3), .fadeOut(withDuration: 0.3), .removeFromParent()]))
    }

    private func burst(at p: CGPoint, color: Color, count: Int = 8) {
        for i in 0..<count {
            let d = SKShapeNode(circleOfRadius: 2.5)
            d.fillColor = UIColor(color); d.strokeColor = .clear
            d.position = p
            d.zPosition = 12
            root.addChild(d)
            let a = Double(i) / Double(count) * .pi * 2
            d.run(.sequence([.group([.moveBy(x: cos(a) * 22, y: sin(a) * 22, duration: 0.35), .fadeOut(withDuration: 0.35)]), .removeFromParent()]))
        }
    }

    /// Converts a point in the SpriteView (SwiftUI, origin top-left) to world coordinates.
    func worldPoint(fromViewPoint p: CGPoint) -> CGPoint {
        guard view != nil else { return .zero }
        return root.convert(convertPoint(fromView: p), from: self)
    }
}
