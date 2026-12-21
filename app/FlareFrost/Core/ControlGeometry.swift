// ControlGeometry.swift
// Where the level and the touch controls sit on screen. Shared by the game screen, the button
// layout editor and the unit test that checks every level on every device size (designer review R2-1).

import CoreGraphics
import UIKit

/// The level's rectangle in view points (origin top-left), as GameScene draws it.
struct LevelFrame: Equatable {
    var rect: CGRect
    var tile: CGFloat
    var cols: Int
    var rows: Int

    /// Clear space around the level: the HUD on top, the safe area at the sides and bottom.
    /// `hudScale` is the iPad UI scale (R3-2): the HUD row is that much taller.
    static func insets(safe: UIEdgeInsets, hudScale: CGFloat = FFLayout.uiScale) -> UIEdgeInsets {
        UIEdgeInsets(top: 62 * hudScale + safe.top, left: max(safe.left, 8), bottom: max(safe.bottom, 4), right: max(safe.right, 8))
    }

    /// `screen` is the full screen size (safe area included), `fit` the insets from `insets(safe:)`.
    static func make(screen: CGSize, fit: UIEdgeInsets, cols: Int, rows: Int, tileSize: CGFloat = 32) -> LevelFrame {
        let worldW = CGFloat(cols) * tileSize, worldH = CGFloat(rows) * tileSize
        let w = max(1, screen.width - fit.left - fit.right)
        let h = max(1, screen.height - fit.top - fit.bottom)
        let scale = min(w / worldW, h / worldH)
        let x = fit.left + (w - worldW * scale) / 2
        // GameScene positions from the bottom; convert to a top-left origin.
        var yFromBottom = fit.bottom + (h - worldH * scale) / 2
        // R4-4 (same rule as GameScene.layoutRoot): centre on the whole screen when that still clears the HUD.
        let centred = (screen.height - worldH * scale) / 2
        if centred > yFromBottom, centred + worldH * scale <= screen.height - fit.top { yFromBottom = centred }
        let y = screen.height - yFromBottom - worldH * scale
        return LevelFrame(rect: CGRect(x: x, y: y, width: worldW * scale, height: worldH * scale), tile: tileSize * scale, cols: cols, rows: rows)
    }

    /// Screen rect of a tile (x from the left, y from the top, as in the level files).
    func tileRect(_ x: Int, _ y: Int, width: Int = 1, height: Int = 1) -> CGRect {
        CGRect(x: rect.minX + CGFloat(x) * tile, y: rect.minY + CGFloat(y) * tile, width: CGFloat(width) * tile, height: CGFloat(height) * tile)
    }
}

/// Where Jump, Power and the move-stick hint sit for one screen.
struct ControlGeometry: Equatable {
    var jump: CGPoint
    var jumpSize: CGFloat
    var power: CGPoint
    var powerSize: CGFloat
    var stickRest: CGPoint
    var stickSize: CGFloat

    /// Level-design rule (tools/validate-levels.mjs): nothing interactive in the bottom 4 rows of the
    /// first 5 columns (move) or the last 6 columns (buttons).
    static let zoneRows = 4, leftZoneCols = 5, rightZoneCols = 6
    static let baseJump: CGFloat = 96, basePower: CGFloat = 76, baseStick: CGFloat = 104

    /// With the standard layout the buttons are fitted inside the button zone (extended to the screen
    /// edge), so they never cover a door, gem or plate on any device. A layout the player dragged in
    /// the editor is used as placed.
    static func make(screen: CGSize, level: LevelFrame, layout: ControlLayout, leftHanded: Bool, uiScale: CGFloat = FFLayout.uiScale) -> ControlGeometry {
        let zoneTop = level.rect.minY + CGFloat(level.rows - zoneRows) * level.tile
        let rightZone = CGRect(x: level.rect.minX + CGFloat(level.cols - rightZoneCols) * level.tile, y: zoneTop, width: 0, height: 0)
        let leftW = level.rect.minX + CGFloat(leftZoneCols) * level.tile
        // Left-handed: the buttons are mirrored into the smaller left zone.
        let zoneW = leftHanded ? leftW : screen.width - rightZone.minX
        let zoneH = screen.height - zoneTop

        func mirror(_ p: CGPoint) -> CGPoint { leftHanded ? CGPoint(x: screen.width - p.x, y: p.y) : p }

        // Stick hint: centre of the move zone (5 x 4 tiles plus the margin to the screen edge).
        let stickSize = min(baseStick * layout.scale, leftW * 0.9, zoneH * 0.9)
        let stickRest = mirror(CGPoint(x: leftW / 2, y: zoneTop + zoneH / 2))

        if layout.isCustom {
            return ControlGeometry(
                jump: mirror(CGPoint(x: layout.jump.x * screen.width, y: layout.jump.y * screen.height)), jumpSize: baseJump * layout.scale,
                power: mirror(CGPoint(x: layout.power.x * screen.width, y: layout.power.y * screen.height)), powerSize: basePower * layout.scale,
                stickRest: stickRest, stickSize: stickSize)
        }

        // Jump in the corner, Power up and to the left of it. Offsets at size 1, then scaled to fit.
        // R3-13: Jump's outer edge stays 16 pt from the side, clear of the rounded screen corner.
        // The pads are fixed points; only the buttons and their spacing scale.
        let padX: CGFloat = 16, padY: CGFloat = 8
        let j = baseJump, p = basePower
        let gap = (j + p) / 2 + 6
        let jumpC = CGPoint(x: -j / 2, y: -j / 2)
        let powerC = CGPoint(x: jumpC.x - gap * 0.92, y: jumpC.y - gap * 0.36)
        let needW = -(powerC.x - p / 2)
        let needH = max(-(jumpC.y - j / 2), -(powerC.y - p / 2))
        let u = max(0.5, min(layout.scale * uiScale, (zoneW - padX) / needW, (zoneH - padY) / needH))
        let corner = CGPoint(x: screen.width - padX, y: screen.height - padY)
        return ControlGeometry(
            jump: mirror(CGPoint(x: corner.x + jumpC.x * u, y: corner.y + jumpC.y * u)), jumpSize: j * u,
            power: mirror(CGPoint(x: corner.x + powerC.x * u, y: corner.y + powerC.y * u)), powerSize: p * u,
            stickRest: stickRest, stickSize: stickSize)
    }

    var jumpRect: CGRect { CGRect(x: jump.x - jumpSize / 2, y: jump.y - jumpSize / 2, width: jumpSize, height: jumpSize) }
    var powerRect: CGRect { CGRect(x: power.x - powerSize / 2, y: power.y - powerSize / 2, width: powerSize, height: powerSize) }

    /// True if a circle of this control overlaps the rect.
    static func circle(center: CGPoint, diameter: CGFloat, intersects r: CGRect) -> Bool {
        let cx = min(max(center.x, r.minX), r.maxX), cy = min(max(center.y, r.minY), r.maxY)
        let dx = center.x - cx, dy = center.y - cy
        return dx * dx + dy * dy < (diameter / 2) * (diameter / 2)
    }
}

extension ControlLayout {
    /// The player moved a button in the editor.
    var isCustom: Bool { jump != ControlLayout.standard.jump || power != ControlLayout.standard.power }
}
