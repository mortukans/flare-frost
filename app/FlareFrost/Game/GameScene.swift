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
    private var plateNodes: [SKNode] = []
    private var leverNodes: [SKNode] = []
    private var gateNodes: [SKNode] = []
    private var platformNodes: [SKNode] = []
    private var blockNodes: [SKNode] = []
    private var fanNodes: [SKNode] = []
    private var gemNodes: [SKNode] = []
    private var doorNodes: [Hero: SKSpriteNode] = [:]
    private var doorGlows: [Hero: SKSpriteNode] = [:]
    private var floorLights: [Hero: SKSpriteNode] = [:]
    private var heroNodes: [Hero: SKSpriteNode] = [:]
    private var glowNodes: [Hero: SKSpriteNode] = [:]
    private var ringNodes: [Hero: SKSpriteNode] = [:]
    private var tagNodes: [Hero: SKLabelNode] = [:]
    /// Companion speech bubble (spec §6.2): white rounded box, coloured edge, tail toward the buddy.
    private var speech: (node: SKNode, box: SKShapeNode, label: SKLabelNode, text: String)?
    private var hintRing: SKShapeNode?
    private var landSquash: [Hero: Double] = [:]
    /// R5-3: each plate or lever has one colour, shared by everything it drives (stripe on gates, lifts, fans).
    private var linkColor: [String: UIColor] = [:]
    /// Tall levels use all eight, the others the first six.
    static let linkPalette: [UIColor] = ["#FFB020", "#2DD4BF", "#FF5FA2", "#A3E635", "#A78BFA", "#F1F5F9", "#38BDF8", "#F87171"].map { UIColor(Color(hex: $0)) }

    // Tall levels: the window onto the level is 12 rows high and follows the player.
    private let backdrop = SKNode()          // cave and lights: stay with the screen
    private var viewHeight: CGFloat { CGFloat(world.level.visibleRows) * world.ts }
    private var cameraY: CGFloat = 0
    private var cameraGoal: CGFloat = 0
    private var rootBase: CGPoint = .zero
    private var partnerArrow: SKShapeNode?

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
        addChild(backdrop)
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
        let scale = min(w / world.size.width, h / viewHeight)
        root.setScale(scale); backdrop.setScale(scale)
        var y = fitInsets.bottom + (h - viewHeight * scale) / 2
        // R4-4: when there is room to spare (iPad), centre the level on the whole screen if that still
        // keeps it clear of the HUD, instead of sitting low.
        let centred = (size.height - viewHeight * scale) / 2
        if centred > y, centred + viewHeight * scale <= size.height - fitInsets.top { y = centred }
        rootBase = CGPoint(x: fitInsets.left + (w - world.size.width * scale) / 2, y: y)
        backdrop.position = rootBase
        root.position = CGPoint(x: rootBase.x, y: rootBase.y - cameraY * scale)
    }

    /// The player stands about 5 rows above the bottom of the window, clear of the buttons. Small hops do not move the camera.
    private func followPlayer(_ dt: Double, snap: Bool = false) {
        guard world.level.isTall else { cameraY = 0; return }
        let hero = session.map { $0.isOnline ? $0.localHero : $0.activeHero } ?? .flare
        guard let b = world.heroes[hero] else { return }
        let limit = max(0, world.size.height - viewHeight)
        let want = max(0, min(limit, b.pos.y - 5 * world.ts))
        if snap || b.onGround || abs(want - cameraGoal) > 3 * world.ts { cameraGoal = want }
        cameraY = snap ? cameraGoal : cameraY + (cameraGoal - cameraY) * CGFloat(1 - exp(-dt * 5))
        root.position = CGPoint(x: rootBase.x, y: rootBase.y - cameraY * root.yScale)
        updatePartnerArrow(for: hero.other)
    }

    /// A small arrow at the edge of the window when the other hero is above or below it.
    private func updatePartnerArrow(for hero: Hero) {
        let arrow: SKShapeNode
        if let a = partnerArrow { arrow = a } else {
            let p = CGMutablePath()
            p.move(to: CGPoint(x: 0, y: 9)); p.addLine(to: CGPoint(x: -10, y: -7)); p.addLine(to: CGPoint(x: 10, y: -7)); p.closeSubpath()
            arrow = SKShapeNode(path: p)
            arrow.lineWidth = 2; arrow.zPosition = 30
            root.addChild(arrow); partnerArrow = arrow
        }
        guard let b = world.heroes[hero], b.alive else { arrow.isHidden = true; return }
        let above = b.pos.y > cameraY + viewHeight, below = b.pos.y + 28 < cameraY
        arrow.isHidden = !(above || below)
        arrow.fillColor = UIColor(hero.color); arrow.strokeColor = UIColor(FFColor.snow)
        arrow.zRotation = above ? 0 : .pi
        arrow.position = CGPoint(x: b.pos.x, y: above ? cameraY + viewHeight - 16 : cameraY + 16)
    }

    func checkpointEffect(at hero: Hero) {
        guard let b = world.heroes[hero] else { return }
        let l = SKLabelNode(text: "Checkpoint")
        l.fontName = "AvenirNext-Bold"; l.fontSize = 20; l.fontColor = UIColor(FFColor.gold)
        l.position = CGPoint(x: b.pos.x, y: b.pos.y + 56); l.zPosition = 31
        root.addChild(l)
        l.run(.sequence([.wait(forDuration: 0.9), .fadeOut(withDuration: 0.5), .removeFromParent()]))
    }

    required init?(coder aDecoder: NSCoder) { fatalError("not used") }

    override func didMove(to view: SKView) {
        view.preferredFramesPerSecond = 120
        view.ignoresSiblingOrder = true
    }

    func load(_ world: GameWorld) {
        self.world = world
        root.removeAllChildren(); backdrop.removeAllChildren(); partnerArrow = nil
        iceNodes = [:]; frozenNodes = [:]; plateNodes = []; leverNodes = []; gateNodes = []
        platformNodes = []; blockNodes = []; gemNodes = []; doorNodes = [:]; heroNodes = [:]
        glowNodes = [:]; ringNodes = [:]; tagNodes = [:]; doorGlows = [:]; floorLights = [:]; speech = nil; hintRing = nil
        fanNodes = []
        build()
        followPlayer(0, snap: true)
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
        followPlayer(dt)
    }

    // MARK: Build

    private var worldTint: Color { [2: FFColor.coldBackground, 3: Color(hex: "#1C150C"), 4: Color(hex: "#140C22"), 5: Color(hex: "#121A26")][world.level.world] ?? Color(hex: "#1A100C") }
    /// Worlds 1 and 3 use the warm stone art, 2 and 4 the cold.
    private var warmWorld: Bool { world.level.world % 2 == 1 && world.level.world != 5 }

    private func build() {
        backgroundColor = UIColor([2: Color(hex: "#070F1A"), 3: Color(hex: "#120D07"), 4: Color(hex: "#0A0612"), 5: Color(hex: "#080D16")][world.level.world] ?? Color(hex: "#100B09"))
        let ts = world.ts
        let warm = warmWorld
        // Cave backdrop (premium P4): dark gradient, far arches and icicles. It runs on past the level
        // edges, under the safe-area bars and the HUD, so the level is not boxed in (review R2-12).
        let m = ts * 12
        let caveSize = CGSize(width: world.size.width + 2 * m, height: viewHeight + 2 * m)
        let cave = SKSpriteNode(texture: SceneArt.cave(size: CGSize(width: caveSize.width / 2, height: caveSize.height / 2), warm: warm), size: caveSize)
        cave.anchorPoint = .zero
        cave.position = CGPoint(x: -m, y: -m)
        cave.zPosition = -11
        backdrop.addChild(cave)
        // Warm light from the left, cold from the right.
        let warmLight = SceneArt.glowSprite(UIColor(red: 1, green: 0.43, blue: 0.16, alpha: 1), size: CGSize(width: world.size.width * 0.9, height: viewHeight * 1.3), alpha: warm ? 0.22 : 0.10)
        warmLight.position = CGPoint(x: world.size.width * 0.1, y: viewHeight * 0.35); warmLight.zPosition = -10
        backdrop.addChild(warmLight)
        let coldLight = SceneArt.glowSprite(UIColor(red: 0.27, green: 0.67, blue: 1, alpha: 1), size: CGSize(width: world.size.width * 0.9, height: viewHeight * 1.3), alpha: warm ? 0.10 : 0.22)
        coldLight.position = CGPoint(x: world.size.width * 0.9, y: viewHeight * 0.6); coldLight.zPosition = -10
        backdrop.addChild(coldLight)
        if !(session?.reducedMotion ?? false) {
            backdrop.addChild(SceneArt.ambient(warm: warm, width: world.size.width, height: viewHeight))
        }

        // R3-2: on tall screens the level leaves a band under the floor; continue the bricks into it
        // (and past the sides) so the floor does not end in the cave backdrop.
        let band = SKSpriteNode(texture: SceneArt.brickBand(cols: world.cols + 24, rows: 12, ts: ts, warm: warm, world: world.level.world),
                                size: CGSize(width: CGFloat(world.cols + 24) * ts, height: 12 * ts))
        band.anchorPoint = CGPoint(x: 0, y: 1)
        band.position = CGPoint(x: -12 * ts, y: 0)
        band.zPosition = 0
        root.addChild(band)

        buildTiles()
        assignLinkColors()
        buildObjects()
        buildDoors()
        buildGems()
        buildHeroes()
    }

    private func buildTiles() {
        let ts = world.ts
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
                    // Stone bricks with a light top edge where open air is above (premium P4).
                    for cc in c...end {
                        let open = r > 0 && world.tile(cc, r - 1) != .stone
                        let n = SKSpriteNode(texture: SceneArt.brick(ts: ts, topEdge: open, warm: warmWorld, world: world.level.world), size: CGSize(width: ts, height: ts))
                        n.anchorPoint = .zero; n.position = CGPoint(x: CGFloat(cc) * ts, y: rect.minY); n.zPosition = 1
                        root.addChild(n)
                    }
                case .water, .lava, .ooze:
                    addLiquid(t, rect: rect, surface: world.tile(c, r - 1) != t, firstCol: c, row: r, count: run)
                case .iceWall:
                    let n = SKSpriteNode(texture: SceneArt.iceWall(ts: ts), size: rect.size)
                    n.anchorPoint = .zero; n.position = rect.origin
                    n.zPosition = 2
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
        let kind = t == .water ? "water" : (t == .lava ? "lava" : "ooze")
        let bodySize = CGSize(width: rect.width, height: surface ? rect.height - 4 : rect.height)
        let body = SKSpriteNode(texture: SceneArt.liquid(kind, size: CGSize(width: 32, height: 32)), size: bodySize)
        if !surface { body.color = fill; body.colorBlendFactor = 0.55 }
        body.anchorPoint = .zero; body.position = rect.origin; body.zPosition = 3
        root.addChild(body)
        guard surface else { return }
        // Lava lights its surroundings: a large additive glow above the surface (premium P4).
        if t == .lava || t == .ooze {
            let g = SceneArt.glowSprite(t == .lava ? UIColor(Color(hex: "#FF5A14")) : UIColor(Color(hex: "#9B5CFF")),
                                        size: CGSize(width: rect.width + ts * 4, height: ts * 6), alpha: t == .lava ? 0.6 : 0.4)   // R3-6: ~3 tiles
            g.position = CGPoint(x: rect.midX, y: rect.maxY)
            g.zPosition = 2
            root.addChild(g)
            if !(session?.reducedMotion ?? false) {
                g.run(.repeatForever(.sequence([.fadeAlpha(to: g.alpha * 0.6, duration: 1.2), .fadeAlpha(to: g.alpha, duration: 1.2)])))
            }
        }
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
            // Caustic lines inside the water.
            let caustic = SKShapeNode(path: path)
            caustic.strokeColor = UIColor.white.withAlphaComponent(0.25); caustic.lineWidth = 2.5; caustic.zPosition = 4   // R3-6
            caustic.position = CGPoint(x: 0, y: -ts * 0.45)
            root.addChild(caustic)
            caustic.run(.repeatForever(.sequence([.moveBy(x: -5, y: 0, duration: 1.1), .moveBy(x: 5, y: 0, duration: 1.1)])))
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
                // Sparkling ice bridge (premium P4).
                let ice = SKSpriteNode(texture: SceneArt.ice(ts: ts), size: CGSize(width: ts, height: ts))
                ice.anchorPoint = .zero; ice.position = tr.origin; ice.zPosition = 5; ice.isHidden = true
                let shine = SceneArt.glowSprite(.white, size: CGSize(width: ts * 1.4, height: ts * 0.9), alpha: 0.35)
                shine.position = CGPoint(x: ts / 2, y: ts * 0.8)
                ice.addChild(shine)
                root.addChild(ice)
                frozenNodes[world.key(c, row)] = ice
            }
        }
    }

    /// Switches left to right get palette colours in turn, so neighbours never match (validator: at most 6).
    private func assignLinkColors() {
        linkColor = [:]
        let switches = world.plates.map { ($0.id, $0.rect) } + world.levers.map { ($0.id, $0.rect) }
        // Tall levels count from the bottom up, so switches on screen together never share a colour.
        let tall = world.level.isTall
        let sorted = switches.sorted { a, b in
            tall && a.1.minY != b.1.minY ? a.1.minY < b.1.minY : a.1.midX < b.1.midX
        }
        let n = tall ? Self.linkPalette.count : 6
        for (i, sw) in sorted.enumerated() { linkColor[sw.0] = Self.linkPalette[i % n] }
    }

    private func colors(_ ids: [String]) -> [UIColor] { ids.compactMap { linkColor[$0] } }

    /// Coloured stripes (one per switch) laid along a rect, vertical if it is tall.
    private func stripes(_ cs: [UIColor], in r: CGRect, vertical: Bool, thickness: CGFloat = 4) -> SKNode {
        let n = SKNode()
        for (i, c) in cs.enumerated() {
            let k = CGFloat(i) - CGFloat(cs.count - 1) / 2
            let s = SKSpriteNode(color: c, size: vertical ? CGSize(width: thickness, height: r.height) : CGSize(width: r.width, height: thickness))
            s.position = vertical ? CGPoint(x: r.midX + k * (thickness + 3), y: r.midY) : CGPoint(x: r.midX, y: r.midY + k * (thickness + 3))
            n.addChild(s)
        }
        return n
    }

    private func buildObjects() {
        // R5-4: plates are a raised metal base with a glowing top in the link colour; the top sinks when pressed.
        for p in world.plates {
            let c = linkColor[p.id] ?? UIColor(FFColor.gold)
            let n = SKNode()
            n.position = p.rect.origin; n.zPosition = 6
            let glow = SceneArt.softSprite(c, size: CGSize(width: p.rect.width + 28, height: 26), alpha: 0.35)
            glow.position = CGPoint(x: p.rect.width / 2, y: 7); glow.name = "glow"
            n.addChild(glow)
            let base = SKShapeNode(rect: CGRect(x: -2, y: 0, width: p.rect.width + 4, height: 6), cornerRadius: 2)
            base.fillColor = UIColor(Color(hex: "#5A5F73")); base.strokeColor = UIColor(Color(hex: "#1E2030")); base.lineWidth = 1
            n.addChild(base)
            let top = SKShapeNode(rect: CGRect(x: 1, y: 0, width: p.rect.width - 2, height: 5), cornerRadius: 2)
            top.fillColor = c; top.strokeColor = UIColor.white.withAlphaComponent(0.5); top.lineWidth = 1
            top.position = CGPoint(x: 0, y: 6); top.name = "top"
            n.addChild(top)
            root.addChild(n)
            plateNodes.append(n)
        }
        for l in world.levers {
            let c = linkColor[l.id] ?? UIColor(FFColor.gold)
            let node = SKNode()
            node.position = CGPoint(x: l.rect.midX, y: l.rect.minY)
            node.zPosition = 6
            let glow = SceneArt.softSprite(c, size: CGSize(width: 34, height: 18), alpha: 0.3)
            glow.position = CGPoint(x: 0, y: 4)
            node.addChild(glow)
            let base = SKShapeNode(rect: CGRect(x: -10, y: 0, width: 20, height: 7), cornerRadius: 3)
            base.fillColor = UIColor(FFColor.stoneEdge); base.strokeColor = .clear
            let gem = SKShapeNode(rect: CGRect(x: -4, y: 1.5, width: 8, height: 4), cornerRadius: 2)
            gem.fillColor = c; gem.strokeColor = .clear
            base.addChild(gem)
            let stick = SKShapeNode(rect: CGRect(x: -2, y: 0, width: 4, height: 20), cornerRadius: 2)
            stick.fillColor = UIColor(FFColor.snow); stick.strokeColor = .clear
            let knob = SKShapeNode(circleOfRadius: 5)
            knob.position = CGPoint(x: 0, y: 20); knob.fillColor = c; knob.strokeColor = UIColor.white.withAlphaComponent(0.6); knob.lineWidth = 1
            stick.addChild(knob)
            stick.name = "stick"
            stick.position = CGPoint(x: 0, y: 5)
            stick.zRotation = 0.5
            node.addChild(stick)
            node.addChild(base)
            root.addChild(node)
            leverNodes.append(node)
        }
        // R5-2: gates are solid metal (no rungs, they read as ladders) with a stripe per switch and a lock plate.
        for g in world.gates {
            let r = CGRect(origin: .zero, size: g.rect.size)
            let n = SKShapeNode(rect: r, cornerRadius: 4)
            n.position = g.rect.origin
            n.fillColor = UIColor(Color(hex: "#4A4F63"))
            n.strokeColor = UIColor(Color(hex: "#9AA0B5"))
            n.lineWidth = 2
            n.zPosition = 6
            let tall = r.height > r.width
            let cs = colors(g.openWhen)
            n.addChild(stripes(cs, in: r.insetBy(dx: tall ? 0 : 3, dy: tall ? 3 : 0), vertical: tall))
            let lock = SKShapeNode(rect: CGRect(x: r.midX - 6, y: r.midY - 5, width: 12, height: 10), cornerRadius: 3)
            lock.fillColor = cs.first ?? UIColor(FFColor.gold); lock.strokeColor = UIColor(Color(hex: "#1E2030")); lock.lineWidth = 1.5
            n.addChild(lock)
            root.addChild(n)
            gateNodes.append(n)
        }
        for p in world.platforms {
            let n = SKSpriteNode(texture: SceneArt.slab(size: p.size), size: p.size)
            n.anchorPoint = .zero
            n.zPosition = 7
            // Lifts driven by a switch carry its colour on the underside (R5-3).
            let cs = colors(p.activeWhile)
            if !cs.isEmpty { n.addChild(stripes(cs, in: CGRect(x: 6, y: -1, width: p.size.width - 12, height: 4), vertical: false, thickness: 3)) }
            root.addChild(n)
            platformNodes.append(n)
        }
        for _ in world.blocks {
            let n = SKSpriteNode(texture: SceneArt.crate(ts: 32), size: CGSize(width: 32, height: 32))
            n.anchorPoint = .zero
            n.zPosition = 7
            root.addChild(n)
            blockNodes.append(n)
        }
        for f in world.fans {
            let n = fanNode(f)
            let cs = colors(f.activeWhile)
            if !cs.isEmpty {
                let band = stripes(cs, in: CGRect(x: 2, y: -6, width: f.rect.width - 4, height: 3), vertical: false, thickness: 3)
                band.zPosition = 5
                n.addChild(band)
            }
            root.addChild(n); fanNodes.append(n)
        }
        for e in world.elementGates {
            let n = SKShapeNode(rect: e.rect, cornerRadius: 4)
            n.fillColor = UIColor(e.allows == .flare ? FFColor.ember : FFColor.glacier).withAlphaComponent(0.35)
            n.strokeColor = UIColor(e.allows == .flare ? FFColor.ember : FFColor.glacier)
            n.zPosition = 6
            root.addChild(n)
        }
    }

    /// Updraft (World 3): a glowing brass fan housing on the floor, a warm light column and bright
    /// chevrons rising through it. Live test: the first version read as a faint dark pillar.
    private func fanNode(_ f: FanState) -> SKNode {
        let node = SKNode()
        node.position = f.rect.origin
        node.zPosition = 4
        let w = f.rect.width, h = f.rect.height
        let brass = UIColor(Color(hex: "#E8B66A"))
        // Light column: a vertical gradient, bright at the fan, fading upward.
        let column = SKSpriteNode(texture: Self.fanColumnTexture, size: CGSize(width: w - 2, height: h))
        column.anchorPoint = CGPoint(x: 0.5, y: 0)
        column.position = CGPoint(x: w / 2, y: 0)
        column.blendMode = .add
        column.name = "column"
        node.addChild(column)
        // Side rails so the column edges read even when the column is dim.
        for x in [CGFloat(1), w - 1] {
            let rail = SKSpriteNode(color: brass.withAlphaComponent(0.35), size: CGSize(width: 1.5, height: h))
            rail.anchorPoint = CGPoint(x: 0.5, y: 0); rail.position = CGPoint(x: x, y: 0)
            rail.name = "rail"
            node.addChild(rail)
        }
        // Housing: brass box with dark slats, sitting on the floor.
        let housing = SKShapeNode(rect: CGRect(x: -2, y: -2, width: w + 4, height: 9), cornerRadius: 3)
        housing.fillColor = UIColor(Color(hex: "#6B4E2A")); housing.strokeColor = brass; housing.lineWidth = 1.5
        housing.zPosition = 2
        node.addChild(housing)
        let slats = max(3, Int(w / 8))
        for i in 0..<slats {
            let x = w * (CGFloat(i) + 0.5) / CGFloat(slats)
            let slat = SKSpriteNode(color: UIColor(Color(hex: "#2A1C0E")), size: CGSize(width: 2, height: 5))
            slat.position = CGPoint(x: x, y: 2.5); slat.zPosition = 3
            node.addChild(slat)
        }
        let lamp = SKShapeNode(circleOfRadius: 2.5)
        lamp.position = CGPoint(x: w / 2, y: 2.5); lamp.zPosition = 4
        lamp.fillColor = UIColor(FFColor.success); lamp.strokeColor = .clear
        lamp.name = "lamp"
        node.addChild(lamp)
        // Rising chevrons.
        let streaks = SKNode()
        streaks.name = "streaks"
        let count = max(2, Int(w / 16))
        for i in 0..<count {
            let x = w * (CGFloat(i) + 0.5) / CGFloat(count)
            let path = CGMutablePath()
            path.move(to: CGPoint(x: -6, y: -3)); path.addLine(to: CGPoint(x: 0, y: 3)); path.addLine(to: CGPoint(x: 6, y: -3))
            let chevron = SKShapeNode(path: path)
            chevron.strokeColor = UIColor.white; chevron.lineWidth = 2.5; chevron.lineCap = .round
            chevron.glowWidth = 2
            chevron.position = CGPoint(x: x, y: 10)
            chevron.alpha = 0
            let travel = max(24, h - 20)
            let rise = SKAction.sequence([
                .moveTo(y: 10, duration: 0), .fadeAlpha(to: 0.95, duration: 0.12),
                .group([.moveBy(x: 0, y: travel, duration: 0.9), .sequence([.wait(forDuration: 0.6), .fadeAlpha(to: 0, duration: 0.3)])])])
            chevron.run(.sequence([.wait(forDuration: Double(i) * 0.3), .repeatForever(rise)]))
            streaks.addChild(chevron)
        }
        node.addChild(streaks)
        return node
    }

    /// Warm vertical gradient for fan columns (bright at the bottom).
    private static let fanColumnTexture: SKTexture = {
        let size = CGSize(width: 8, height: 64)
        let img = UIGraphicsImageRenderer(size: size).image { ctx in
            let colors = [UIColor(Color(hex: "#FFD48A")).withAlphaComponent(0.55).cgColor,
                          UIColor(Color(hex: "#FFB347")).withAlphaComponent(0.18).cgColor,
                          UIColor(Color(hex: "#FFB347")).withAlphaComponent(0.0).cgColor] as CFArray
            let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 0.55, 1])!
            // UIKit's y runs down: start at the bottom.
            ctx.cgContext.drawLinearGradient(g, start: CGPoint(x: 0, y: size.height), end: .zero, options: [])
        }
        return SKTexture(image: img)
    }()

    /// Rune doors with gold frames and a glow in the hero colour (premium P4).
    private func buildDoors() {
        for (h, rect) in world.doors {
            let glow = SceneArt.glowSprite(UIColor(h.color), size: CGSize(width: rect.width * 3, height: rect.height * 2), alpha: 0.45)
            glow.position = CGPoint(x: rect.midX, y: rect.midY)
            glow.zPosition = 4
            root.addChild(glow)
            doorGlows[h] = glow
            let n = SKSpriteNode(texture: SceneArt.door(hero: h, size: CGSize(width: rect.width, height: rect.height)), size: rect.size)
            n.anchorPoint = .zero
            n.position = rect.origin
            n.zPosition = 5
            root.addChild(n)
            doorNodes[h] = n
        }
    }

    /// Glowing faceted gems (premium P4).
    private func buildGems() {
        let still = session?.reducedMotion ?? false
        for g in world.gems {
            let n = SKSpriteNode(texture: SceneArt.gem(hero: g.hero), size: CGSize(width: 17, height: 21))
            n.position = CGPoint(x: g.rect.midX, y: g.rect.midY)
            n.zPosition = 8
            let glow = SceneArt.glowSprite(UIColor(g.hero == .flare ? FFColor.ember : FFColor.glacier), size: CGSize(width: 46, height: 46), alpha: 0.55)
            glow.zPosition = -1
            n.addChild(glow)
            root.addChild(n)
            if !still {
                n.run(.repeatForever(.sequence([.moveBy(x: 0, y: 3, duration: 0.7), .moveBy(x: 0, y: -3, duration: 0.7)])))
                glow.run(.repeatForever(.sequence([.fadeAlpha(to: 0.3, duration: 0.9), .fadeAlpha(to: 0.6, duration: 0.9)])))
            }
            gemNodes.append(n)
        }
    }

    private func buildHeroes() {
        for h in Hero.allCases {
            guard let b = world.heroes[h] else { continue }
            // Aura behind the hero and a coloured light on the floor under it (premium P4), both
            // additive sprites so they can pulse without blur.
            let glow = SceneArt.glowSprite(UIColor(h.color), size: CGSize(width: 84, height: 84), alpha: 0.42)
            glow.zPosition = 9
            root.addChild(glow)
            glowNodes[h] = glow
            if !(session?.reducedMotion ?? false) {
                glow.run(.repeatForever(.sequence([.fadeAlpha(to: 0.28, duration: 1.2), .fadeAlpha(to: 0.45, duration: 1.2)])))
            }
            // R3-6: coloured floor light, 2 tiles wide at 50 %.
            let floor = SceneArt.softSprite(UIColor(h.color), size: CGSize(width: world.ts * 2, height: world.ts * 0.6), alpha: 0.5)
            floor.zPosition = 9
            root.addChild(floor)
            floorLights[h] = floor

            // R3-7: the active hero is marked by a soft radial glow, not a hard outline.
            let ring = SceneArt.softSprite(UIColor(h.color), size: CGSize(width: 70, height: 78), alpha: 0.45)
            ring.zPosition = 9
            root.addChild(ring)
            ringNodes[h] = ring

            let skin = session?.skin(for: h)
            let art = HeroArt.assetName(hero: h, skinId: skin?.hasArt == true ? skin?.id : nil, mood: .classic, glow: false)
            let sprite = SKSpriteNode(imageNamed: art)
            // Heroes v2 canvas is 120 x 140 with a little air at the bottom; the hitbox stays 22 x 28 (review G9).
            sprite.size = CGSize(width: 44, height: 51)
            sprite.anchorPoint = CGPoint(x: 0.5, y: 0.035)
            sprite.zPosition = 10
            if let skin, !skin.hasArt, skin.tint != .clear {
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

    private func updateSpeech(_ text: String?, buddy: HeroBody) {
        guard let text else { speech?.node.isHidden = true; return }
        if speech == nil {
            let node = SKNode(); node.zPosition = 30
            let box = SKShapeNode(); box.fillColor = .white; box.lineWidth = 2
            let label = SKLabelNode(fontNamed: "Fredoka-SemiBold")
            label.fontColor = UIColor(FFColor.midnight)
            label.verticalAlignmentMode = .center; label.horizontalAlignmentMode = .center
            node.addChild(box); node.addChild(label)
            root.addChild(node)
            speech = (node, box, label, "")
        }
        guard var sp = speech else { return }
        // R5-6: sized in screen points (Fredoka 14 pt, 13 on SE), whatever the level's scale.
        let k = 1 / max(root.xScale, 0.05)
        if sp.text != text || abs(sp.label.fontSize - (FFLayout.isSmall ? 13 : 14) * FFLayout.uiScale * k) > 0.5 {
            // "*waves*" lines are actions: shown without the stars, in a softer colour.
            let action = text.hasPrefix("*")
            sp.label.text = action ? text.trimmingCharacters(in: CharacterSet(charactersIn: "*")) : text
            sp.label.fontColor = UIColor(action ? Color(hex: "#6B6F8E") : FFColor.midnight)
            sp.label.fontSize = (FFLayout.isSmall ? 13 : 14) * FFLayout.uiScale * k
            let w = max(40 * k, sp.label.frame.width + 24 * k), h: CGFloat = 30 * k, tail = 8 * k
            let path = CGMutablePath()
            path.addRoundedRect(in: CGRect(x: -w / 2, y: 0, width: w, height: h), cornerWidth: 12 * k, cornerHeight: 12 * k)
            path.move(to: CGPoint(x: -tail, y: 0)); path.addLine(to: CGPoint(x: 0, y: -tail)); path.addLine(to: CGPoint(x: tail, y: 0))
            sp.box.path = path
            sp.box.lineWidth = 2 * k
            sp.box.strokeColor = UIColor(buddy.hero == .flare ? FFColor.ember : FFColor.glacier)
            sp.label.position = CGPoint(x: 0, y: h / 2)
            sp.text = text
            speech = sp
            sp.node.setScale(0.6)
            sp.node.run(.scale(to: 1, duration: 0.12))
        }
        sp.node.isHidden = false
        // Keep the bubble inside the level horizontally.
        let half = (sp.box.frame.width) / 2 + 4
        sp.node.position = CGPoint(x: min(max(buddy.pos.x, half), world.size.width - half), y: buddy.pos.y + 36 + 8 * k)
    }

    /// Soft gold ring on what the buddy points at during a stuck nudge (C5).
    private func updateHintRing(_ tile: TilePoint?) {
        guard let tile else { hintRing?.removeFromParent(); hintRing = nil; return }
        if hintRing == nil {
            let r = SKShapeNode(circleOfRadius: world.ts * 0.8)
            r.strokeColor = UIColor(FFColor.gold); r.lineWidth = 3; r.glowWidth = 4; r.fillColor = UIColor(FFColor.gold).withAlphaComponent(0.12)
            r.zPosition = 25
            root.addChild(r)
            if !(session?.reducedMotion ?? false) { r.run(.repeatForever(.sequence([.scale(to: 1.15, duration: 0.6), .scale(to: 1, duration: 0.6)]))) }
            hintRing = r
        }
        let rect = world.tileRect(tile.x, tile.y)
        hintRing?.position = CGPoint(x: rect.midX, y: rect.midY)
    }

    /// Catch-up teleport: ember puff for Flare, snow puff for Frost.
    /// A box that sank pops back to its start (soft-lock guard).
    func blockPoof(from: CGPoint, to: CGPoint) {
        burst(at: from, color: Color(hex: "#C8A16A"), count: 10)
        burst(at: to, color: Color(hex: "#C8A16A"), count: 10)
    }

    func poof(at p: CGPoint, hero: Hero) {
        burst(at: CGPoint(x: p.x, y: p.y + 14), color: hero == .flare ? FFColor.ember : FFColor.iceWhite, count: 12)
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
            plateNodes[i].childNode(withName: "top")?.position.y = p.pressed ? 1.5 : 6
            plateNodes[i].childNode(withName: "glow")?.alpha = p.pressed ? 0.8 : 0.35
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
        for (i, f) in world.fans.enumerated() where i < fanNodes.count {
            let on = world.fanOn(f)
            let n = fanNodes[i]
            n.childNode(withName: "streaks")?.isHidden = !on
            n.childNode(withName: "column")?.alpha = on ? 1 : 0.12
            (n.childNode(withName: "lamp") as? SKShapeNode)?.fillColor = on ? UIColor(FFColor.success) : UIColor(Color(hex: "#E5484D"))
        }
        for (i, g) in world.gems.enumerated() where i < gemNodes.count {
            if g.collected && !gemNodes[i].isHidden {
                gemNodes[i].isHidden = true
                if !reduce { burst(at: CGPoint(x: g.rect.midX, y: g.rect.midY), color: g.hero == .flare ? FFColor.ember : FFColor.frost) }
            } else if !g.collected { gemNodes[i].isHidden = false }
        }
        let active = session?.activeHero
        let solo = session?.isSolo ?? true
        let buddy = session?.buddyHero
        if let buddy, let bb = world.heroes[buddy] { updateSpeech(session?.bubble(for: buddy), buddy: bb) }
        updateHintRing(session?.brain?.hintTarget)
        for h in Hero.allCases {
            guard let b = world.heroes[h], let s = heroNodes[h] else { continue }
            s.position = b.pos
            s.xScale = b.facingRight ? 1 : -1
            s.alpha = b.alive ? 1 : 0.25
            if b.onGround && (landSquash[h] ?? 0) <= 0 && b.vel.dy == 0 && abs(b.vel.dx) < 1 { s.yScale = 1 }
            if b.vel.dy > 200 { s.yScale = reduce ? 1 : 1.08 } else if b.vel.dy < -300 { s.yScale = reduce ? 1 : 1.05 } else if b.onGround { s.yScale = 1 }
            glowNodes[h]?.position = CGPoint(x: b.pos.x, y: b.pos.y + 22)
            floorLights[h]?.position = CGPoint(x: b.pos.x, y: b.pos.y + (b.onGround ? 1 : -8))
            floorLights[h]?.alpha = b.onGround ? 0.5 : 0.2
            ringNodes[h]?.position = CGPoint(x: b.pos.x, y: b.pos.y + 23)
            ringNodes[h]?.isHidden = !(solo ? h == active : !(b.remote))
            if let tag = tagNodes[h] {
                if !showsTags {
                    tag.isHidden = true
                } else if h == buddy {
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
            doorGlows[h]?.setScale(b.atDoor ? 1.35 : 1)
        }
    }

    // MARK: Effects

    func powerEffect(_ hero: Hero, hit: Bool) {
        guard let b = world.heroes[hero] else { return }
        let ring = SKShapeNode(circleOfRadius: 10)
        ring.position = CGPoint(x: b.pos.x, y: b.pos.y + 14)
        // R5-7: a soft ring in the hero colour, not a hard grey circle.
        ring.strokeColor = UIColor(hero == .flare ? FFColor.ember : FFColor.frost).withAlphaComponent(0.55)
        ring.lineWidth = 1.5; ring.glowWidth = 5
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
            // Uneven angles and distances, so a burst never freezes into a dotted ring on a screenshot.
            let a = (Double(i) + Double.random(in: -0.35...0.35)) / Double(count) * .pi * 2
            let dist = CGFloat.random(in: 14...26)
            d.setScale(CGFloat.random(in: 0.7...1.2))
            d.run(.sequence([.group([.moveBy(x: cos(a) * dist, y: sin(a) * dist + 4, duration: 0.35), .fadeOut(withDuration: 0.35)]), .removeFromParent()]))
        }
    }

    /// Converts a point in the SpriteView (SwiftUI, origin top-left) to world coordinates.
    func worldPoint(fromViewPoint p: CGPoint) -> CGPoint {
        guard view != nil else { return .zero }
        return root.convert(convertPoint(fromView: p), from: self)
    }
}
