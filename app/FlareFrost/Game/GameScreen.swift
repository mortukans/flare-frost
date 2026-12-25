// GameScreen.swift
// Screens 06 (solo) and 07 (online duo) with the overlays 02 (tutorial coach), 08 (emotes),
// 09 (pause), 10 (stuck: hint or skip) and 17 (partner disconnected).

import SwiftUI
import SpriteKit

struct GameScreen: View {
    @EnvironmentObject var app: AppModel
    @EnvironmentObject var save: SaveStore
    @EnvironmentObject var store: StoreService
    @ObservedObject var session: GameSession
    @State private var showEmotes = LaunchConfig.screen == "emotes"
    @State private var hintText: String?

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color.black.ignoresSafeArea()
                SpriteView(scene: session.scene, options: [.ignoresSiblingOrder])
                    .ignoresSafeArea()
                    .onAppear { fit(geo) }
                    .onChange(of: geo.size) { _, _ in fit(geo) }
                    .accessibilityLabel("Level \(session.level.id) \(session.level.name)")
                    .accessibilityIdentifier("game.scene")
                    .gesture(pingGesture(in: geo.size))

                let controls = controlGeometry(geo)
                if session.phase == .playing || session.phase == .dying {
                    TouchControls(session: session, geometry: controls, layout: save.settings.layout, leftHanded: save.settings.leftHanded)
                }
                let k = FFLayout.uiScale
                hud.padScaled()
                if let coach = session.coach, session.phase == .playing {
                    CoachBanner(step: coach, hero: session.activeHero).padScaled()
                    CoachPointers(session: session, step: coach, geometry: controls,
                                  swapCenter: CGPoint(x: geo.size.width + geo.safeAreaInsets.leading - (20 + 28) * k,
                                                      y: geo.safeAreaInsets.top + (8 + 28) * k))
                }
                if let hintText { hintBanner(hintText).padScaled() }
                overlays.padScaled()
            }
        }
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .onChange(of: session.phase) { _, phase in
            if phase == .complete, let r = session.result { app.showResults(r) }
        }
        .onAppear {
            // The partner finished the level while we were in Settings: this screen was not there to notice.
            if session.phase == .complete, let r = session.result { app.showResults(r) }
            if LaunchConfig.screen == "pause" { DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { session.pause() } }
            if LaunchConfig.screen == "stuck" { DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { session.phase = .stuck } }
            if LaunchConfig.screen == "disconnected" { DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { session.phase = .partnerLost } }
        }
    }

    /// The level is drawn below the HUD and inside the horizontal safe area (Dynamic Island, rounded corners).
    private func fit(_ geo: GeometryProxy) {
        session.scene.fitInsets = LevelFrame.insets(safe: Self.safe(geo))
    }

    static func safe(_ geo: GeometryProxy) -> UIEdgeInsets {
        let i = geo.safeAreaInsets
        return UIEdgeInsets(top: i.top, left: i.leading, bottom: i.bottom, right: i.trailing)
    }

    static func screenSize(_ geo: GeometryProxy) -> CGSize {
        let i = geo.safeAreaInsets
        return CGSize(width: geo.size.width + i.leading + i.trailing, height: geo.size.height + i.top + i.bottom)
    }

    /// Jump and Power fitted to the level's button zone on this screen (R2-1).
    private func controlGeometry(_ geo: GeometryProxy) -> ControlGeometry {
        let screen = Self.screenSize(geo)
        let frame = LevelFrame.make(screen: screen, fit: LevelFrame.insets(safe: Self.safe(geo)), cols: session.level.width, rows: session.level.visibleRows)
        return ControlGeometry.make(screen: screen, level: frame, layout: save.settings.layout, leftHanded: save.settings.leftHanded)
    }

    // MARK: HUD

    private var hud: some View {
        VStack {
            HStack(alignment: .top, spacing: 12) {
                IconButton(systemName: "pause.fill", label: "Pause") { session.pause() }
                    .accessibilityIdentifier("game.pause")
                // Glass HUD (premium P4): level · time · gems, with thin dividers.
                Chip {
                    // R3-12: online on iPhone SE the chat button and partner chip need the room; the
                    // level name is in Pause.
                    Text(FFLayout.isSmall && session.isOnline ? session.level.id : "\(session.level.id) \(session.level.name)")
                        .font(FFFont.display(17)).foregroundStyle(FFColor.snow).oneLine()
                    if !session.isTutorial {
                        divider
                        Image(systemName: "clock").font(.system(size: 14, weight: .semibold)).foregroundStyle(PColor.trimGoldLight)
                        Text(formatTime(session.clock)).font(FFFont.display(17)).foregroundStyle(PColor.trimGoldLight).monospacedDigit()
                        divider
                        gemCount(.flare, session.gems.flare, session.gems.flareTotal)
                        gemCount(.frost, session.gems.frost, session.gems.frostTotal)
                    }
                }
                Spacer()
                if session.isOnline { partnerChip } else if session.isCompanion { buddyChip } else { swapControl }
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            Spacer()
        }
    }

    private var divider: some View {
        Rectangle().fill(PColor.trimGold.opacity(0.35)).frame(width: 1, height: 20)
    }

    private func gemCount(_ hero: Hero, _ n: Int, _ total: Int) -> some View {
        HStack(spacing: 4) {
            GemIcon(hero: hero, size: 16)
            Text("\(n)/\(total)").font(FFFont.display(16)).foregroundStyle(FFColor.snow).monospacedDigit()
                .lineLimit(1).fixedSize()   // R4-1: never wrap "0/" above "2"
        }
        .fixedSize()
        .accessibilityLabel("\(hero.displayName) gems \(n) of \(total)")
    }

    private var swapControl: some View {
        HStack(spacing: 10) {
            Chip {
                (Text("Playing as ").foregroundColor(FFColor.textSecondary) + Text(session.activeHero.displayName).foregroundColor(session.activeHero.textColor).bold())
                    .font(FFFont.body(14))
            }
            Button { session.swap() } label: {
                ZStack(alignment: .bottomTrailing) {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(session.activeHero.other == .flare ? FFColor.warmBackground : FFColor.coldBackground)
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(session.activeHero.other.color, lineWidth: 3))
                        .overlay(HeroImage(hero: session.activeHero.other, height: 38))
                        .frame(width: 56, height: 56)
                    Image(systemName: "arrow.left.arrow.right")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(FFColor.midnight)
                        .frame(width: 24, height: 24)
                        .background(Circle().fill(FFColor.snow))
                        .offset(x: 6, y: 6)
                }
            }
            .accessibilityLabel("Swap to \(session.activeHero.other.displayName)")
            .accessibilityIdentifier("game.swap")
        }
    }

    /// C3: the buddy status chip (portrait + badge). Tapping waves and says an idle line; it is not
    /// a command and not a swap button.
    private var buddyChip: some View {
        let buddy = session.buddyHero ?? .frost
        let (icon, text): (String, String) = {
            switch session.buddyStatus {
            case .following: return ("shoeprints.fill", "Following")
            case .working: return ("gearshape.fill", "On it")
            case .idea: return ("lightbulb.fill", "Has an idea")
            case .atDoor: return ("door.left.hand.open", "At the door")
            }
        }()
        return Button { session.pokeBuddy() } label: {
            HStack(spacing: 10) {
                VStack(alignment: .trailing, spacing: 0) {
                    Text("Buddy").font(FFFont.body(11, weight: .bold)).foregroundStyle(FFColor.textSecondary)
                    Text(text).font(FFFont.body(14, weight: .semibold)).foregroundStyle(FFColor.snow).oneLine()
                }
                ZStack(alignment: .bottomTrailing) {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(buddy == .flare ? FFColor.warmBackground : FFColor.coldBackground)
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(buddy.color, lineWidth: 3))
                        .overlay(HeroImage(hero: buddy, height: 38))
                        .frame(width: 56, height: 56)
                    Image(systemName: icon)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(FFColor.midnight)
                        .frame(width: 24, height: 24)
                        .background(Circle().fill(session.buddyStatus == .idea ? FFColor.gold : FFColor.snow))
                        .offset(x: 6, y: 6)
                }
            }
            .padding(.leading, 12)
            .glassPanel(radius: 18)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Buddy \(buddy.displayName): \(text)")
        .accessibilityIdentifier("game.buddy")
    }

    private var partnerChip: some View {
        HStack(spacing: 10) {
            Button { showEmotes = true } label: {
                Image(systemName: "bubble.left").font(.system(size: 19, weight: .semibold)).foregroundStyle(FFColor.snow)
                    .frame(width: 44, height: 44).glassPanel(radius: 14)
            }
            .accessibilityLabel("Emotes")
            .accessibilityIdentifier("game.emotes")
            Chip {
                Text(String((session.partnerName ?? "P").prefix(1)).uppercased()).font(FFFont.name(14)).foregroundStyle(.white)
                    .frame(width: 30, height: 30)
                    .background(Circle().fill(session.localHero.other.color))
                    .overlay(Circle().strokeBorder(PColor.trimGold, lineWidth: 2))
                Text(session.partnerName ?? "Partner").font(FFFont.name(14, weight: .semibold)).foregroundStyle(FFColor.snow).oneLine()
                Text("as \(session.localHero.other.displayName)").font(FFFont.body(13)).foregroundStyle(FFColor.textSecondary)
                ConnectionBars(bars: session.connectionBars)
            }
        }
    }

    private func pingGesture(in size: CGSize) -> some Gesture {
        LongPressGesture(minimumDuration: 0.45)
            .sequenced(before: DragGesture(minimumDistance: 0))
            .onEnded { value in
                guard session.isOnline, case .second(true, let drag?) = value else { return }
                session.ping(atWorld: session.scene.worldPoint(fromViewPoint: drag.location))
            }
    }

    private func hintBanner(_ text: String) -> some View {
        VStack {
            Spacer()
            HStack(spacing: 10) {
                Image(systemName: "lightbulb.fill").foregroundStyle(FFColor.gold)
                Text(text).font(FFFont.body(15)).foregroundStyle(FFColor.snow).fixedSize(horizontal: false, vertical: true)
                Button { hintText = nil } label: { Image(systemName: "xmark").foregroundStyle(FFColor.textSecondary) }
                    .accessibilityLabel("Close hint")
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 16).fill(Color.black.opacity(0.8)))
            .frame(maxWidth: 520)
            .padding(.bottom, 120)
        }
        .transition(.opacity)
    }

    // MARK: Overlays

    /// Hints and skips: free for Pro and online (an ad would stall the partner); otherwise a rewarded ad first.
    private func rewarded(_ give: @escaping () -> Void) {
        if store.isPro || session.isOnline { give(); return }
        Ads.shared.showRewarded { ok in if ok { give() } }
    }

    @ViewBuilder private var overlays: some View {
        switch session.phase {
        case .paused:
            PauseOverlay(session: session, onHint: { rewarded { hintText = session.useHint(); session.resume() } },
                         onSettings: { app.push(.settings) }, onQuit: { session.leave() })
        case .stuck:
            StuckOverlay(session: session, isPro: store.isPro,
                         onHint: { rewarded { hintText = session.useHint(); session.resume() } },
                         onSkip: { rewarded { session.skipLevel() } },
                         onPro: { app.push(.paywall) })
        case .partnerLost:
            DisconnectedOverlay(session: session)
        default:
            if showEmotes && session.isOnline {
                EmotePicker(session: session) { showEmotes = false }
            }
        }
    }
}

struct ConnectionBars: View {
    let bars: Int
    var body: some View {
        HStack(alignment: .bottom, spacing: 2) {
            ForEach(0..<4) { i in
                RoundedRectangle(cornerRadius: 1)
                    .fill(i < bars ? FFColor.success : FFColor.stoneEdge)
                    .frame(width: 4, height: CGFloat(5 + i * 3))
            }
        }
        .accessibilityLabel("Connection \(bars) of 4")
    }
}

// MARK: - Touch controls

struct TouchControls: View {
    @ObservedObject var session: GameSession
    let geometry: ControlGeometry
    let layout: ControlLayout
    let leftHanded: Bool
    @State private var stickOrigin: CGPoint?
    @State private var stickPoint: CGPoint?
    @State private var jumpDown = false
    @State private var powerDown = false

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let moveW = w * layout.moveAreaWidth
            ZStack(alignment: .topLeading) {
                moveArea(width: moveW, height: h, offsetX: leftHanded ? w - moveW : 0)
                    .position(x: leftHanded ? w - moveW / 2 : moveW / 2, y: h / 2)
                powerButton
                    .position(geometry.power)
                jumpButton
                    .position(geometry.jump)
            }
        }
        .ignoresSafeArea()
    }

    /// Floating stick: invisible until the left thumb touches. The ring shows at its rest point in the
    /// first 3 seconds of a World 1 level, and for as long as the tutorial's move step is active (R2-5).
    private func moveArea(width: CGFloat, height: CGFloat, offsetX: CGFloat) -> some View {
        let rest = CGPoint(x: geometry.stickRest.x - offsetX, y: geometry.stickRest.y)
        let tutorialMove = session.isTutorial && session.coach == .move
        let hint = stickOrigin == nil && (tutorialMove || (session.level.world == 1 && session.clock < 3))
        let ring = geometry.stickSize
        return ZStack {
            Color.white.opacity(0.001)
            if let origin = stickOrigin {
                Circle().stroke(Color.white.opacity(0.3), lineWidth: 3).frame(width: ring, height: ring)
                    .position(origin)
                Circle().fill(Color.white.opacity(0.4)).frame(width: ring * 0.44, height: ring * 0.44)
                    .position(knob(origin: origin))
            } else if hint {
                Circle().stroke(Color.white.opacity(tutorialMove ? 0.45 : 0.3), lineWidth: 3).frame(width: ring, height: ring)
                    .position(rest)
                Circle().fill(Color.white.opacity(tutorialMove ? 0.3 : 0.2)).frame(width: ring * 0.44, height: ring * 0.44)
                    .position(rest)
            }
        }
        .frame(width: width, height: height)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { v in
                    if stickOrigin == nil { stickOrigin = v.startLocation }
                    stickPoint = v.location
                    let dx = v.location.x - (stickOrigin?.x ?? v.startLocation.x)
                    var m = max(-1, min(1, dx / (40 * layout.scale)))
                    if abs(m) < 0.18 { m = 0 }
                    session.controls.moveX = m
                }
                .onEnded { _ in
                    stickOrigin = nil
                    stickPoint = nil
                    session.controls.moveX = 0
                }
        )
        .accessibilityLabel("Move area: drag left or right")
        .accessibilityIdentifier("game.move")
    }

    private func knob(origin: CGPoint) -> CGPoint {
        guard let p = stickPoint else { return origin }
        let dx = max(-40, min(40, p.x - origin.x))
        return CGPoint(x: origin.x + dx, y: origin.y)
    }

    /// Ring and fill at 45 % so the level shows through; the label and icon at 85 % so they stay
    /// readable on a dark level (R2-9).
    private var jumpButton: some View {
        let size = geometry.jumpSize
        let dim = jumpDown ? 0.8 : 0.45
        return ZStack {
            Circle().fill(Color.black.opacity(jumpDown ? 0.6 : 0.4)).opacity(dim)
            Circle().stroke(Color.white.opacity(0.35), lineWidth: 4).opacity(dim)
            Text("Jump")
                .font(FFFont.display(20 * min(1, size / ControlGeometry.baseJump)))
                .foregroundStyle(FFColor.snow)
                .opacity(0.85)
        }
        .frame(width: size, height: size)
        .scaleEffect(jumpDown ? 0.94 : 1)
        .contentShape(Circle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    if !jumpDown { jumpDown = true; session.controls.jumpQueued = true; session.controls.jumpHeld = true }
                }
                .onEnded { _ in jumpDown = false; session.controls.jumpHeld = false }
        )
        .accessibilityElement()
        .accessibilityLabel("Jump")
        .accessibilityIdentifier("game.jump")
        .accessibilityAddTraits(.isButton)
    }

    private var powerButton: some View {
        let size = geometry.powerSize
        let hero = session.isOnline ? session.localHero : session.activeHero
        let dim = powerDown ? 0.85 : 0.45
        return ZStack {
            Circle().fill(hero == .flare ? FFColor.warmBackground : FFColor.coldBackground).opacity(powerDown ? 1 : 0.85).opacity(dim)
            Circle().stroke(hero.color, lineWidth: 4).opacity(dim)
            Circle().trim(from: 0, to: session.cooldown).stroke(Color.white.opacity(0.85), style: StrokeStyle(lineWidth: 4, lineCap: .round)).rotationEffect(.degrees(-90))
            Image(systemName: hero.powerSymbol)
                .font(.system(size: size * 0.37, weight: .bold))
                .foregroundStyle(hero == .flare ? FFColor.gold : FFColor.frost)
                .opacity(0.85)
        }
        .frame(width: size, height: size)
        .scaleEffect(powerDown ? 0.94 : 1)
        .contentShape(Circle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in if !powerDown { powerDown = true; session.controls.powerQueued = true } }
                .onEnded { _ in powerDown = false }
        )
        .accessibilityElement()
        .accessibilityLabel(hero.powerName)
        .accessibilityIdentifier("game.power")
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - 02 Tutorial coach marks

struct CoachBanner: View {
    let step: CoachStep
    let hero: Hero
    var body: some View {
        VStack {
            HStack(spacing: 12) {
                Text("\(step.rawValue + 1)/\(CoachStep.allCases.count)")
                    .font(FFFont.display(15))
                    .foregroundStyle(FFColor.midnight)
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .background(Capsule().fill(FFColor.gold))
                Text(step.text(for: hero)).font(FFFont.body(16, weight: .semibold)).foregroundStyle(FFColor.snow)
            }
            .padding(.horizontal, 18).padding(.vertical, 12)
            .background(Capsule().fill(Color.black.opacity(0.75)))
            .overlay(Capsule().stroke(FFColor.gold.opacity(0.6), lineWidth: 1.5))
            .padding(.top, 74)
            Spacer()
        }
        .allowsHitTesting(false)
        .accessibilityIdentifier("coach.step\(step.rawValue + 1)")
    }
}

// MARK: - 09 Pause

struct PauseOverlay: View {
    @EnvironmentObject var save: SaveStore
    @EnvironmentObject var store: StoreService
    @ObservedObject var session: GameSession
    let onHint: () -> Void
    let onSettings: () -> Void
    let onQuit: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.72).ignoresSafeArea()
            FitHeight { HStack(alignment: .center, spacing: FFLayout.isSmall ? 20 : 40) {
                VStack(alignment: .leading, spacing: 14) {
                    Text("\(session.level.id) \(session.level.name.uppercased()) · \(formatTime(session.clock))")
                        .font(FFFont.body(15, weight: .semibold)).foregroundStyle(FFColor.textSecondary)
                        .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                    Text("Paused").font(FFFont.display(FFLayout.isSmall ? 44 : 56)).foregroundStyle(FFColor.snow)
                    let best = save.record(session.level.id).stars
                    let starChip = Chip(fill: FFColor.stone) {
                        Image(systemName: "star").foregroundStyle(FFColor.gold)
                        Text(best == 0 ? "No stars yet" : "Best: \(best) \(best == 1 ? "star" : "stars")")
                            .font(FFFont.body(15, weight: .semibold)).foregroundStyle(FFColor.snow).fixedSize()
                    }
                    let parChip = Chip(fill: FFColor.stone) {
                        Text("Par \(formatTime(Double(session.level.parSeconds)))").font(FFFont.body(15, weight: .semibold)).foregroundStyle(FFColor.snow).fixedSize()
                    }
                    // R3-1: stack the chips when the column is narrow.
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 10) { starChip; parChip }
                        VStack(alignment: .leading, spacing: 6) { starChip; parChip }
                    }
                    if session.isOnline {
                        Text("In an online game, pausing shows your partner a \"Paused\" banner but does not stop the timer.")
                            .font(FFFont.body(14)).foregroundStyle(FFColor.textSecondary).frame(maxWidth: 360, alignment: .leading)
                    }
                }
                Spacer(minLength: 0)
                VStack(spacing: 10) {
                    Button { session.resume() } label: { Label("Resume", systemImage: "play.fill") }
                        .buttonStyle(.ffPrimary)
                        .accessibilityIdentifier("pause.resume")
                    MenuRow(icon: "arrow.counterclockwise", title: session.hasCheckpoint ? "Back to checkpoint" : "Restart level") { session.restart() }
                    MenuRow(icon: "lightbulb", title: "Hint", badge: store.isPro ? "Pro" : (session.isOnline ? "Free" : "Ad"), action: onHint)
                    MenuRow(icon: "gearshape", title: "Settings", action: onSettings)
                    MenuRow(icon: "rectangle.portrait.and.arrow.right", title: session.isOnline ? "Leave game" : "Quit to level select", action: onQuit)
                        .accessibilityIdentifier("pause.quit")
                }
                .frame(width: FFLayout.isSmall ? 280 : 330)
            }
            .frame(maxHeight: .infinity)
            }
            .padding(.horizontal, FFLayout.side)
            .padding(.top, 72)   // below the HUD, clear of the swap portrait (R2-14)
            .padding(.bottom, 12)
        }
    }
}

struct MenuRow: View {
    let icon: String
    let title: String
    var badge: String?
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: icon).font(.system(size: 18, weight: .semibold)).frame(width: 24)
                Text(title).font(FFFont.body(17, weight: .semibold))
                Spacer()
                if let badge {
                    HStack(spacing: 4) {
                        if badge == "Ad" { Image(systemName: "play.fill").font(.system(size: 9, weight: .bold)) }
                        Text(badge).font(FFFont.body(12, weight: .bold))
                    }
                    .foregroundStyle(FFColor.warmBackground)
                    .padding(.horizontal, 10).padding(.vertical, 4).background(Capsule().fill(FFColor.gold))
                }
            }
            .foregroundStyle(FFColor.snow)
            .padding(.horizontal, 18)
            .frame(minHeight: 50)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(FFColor.stone))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 02 Tutorial pointer labels next to the real controls

struct CoachPointers: View {
    @ObservedObject var session: GameSession
    let step: CoachStep
    let geometry: ControlGeometry
    /// Centre and size of the swap portrait in the HUD.
    let swapCenter: CGPoint

    var body: some View {
        GeometryReader { geo in
            let W = geo.size.width
            let jumpText = "Tap to jump", moveText = "Drag here to move"
            let powerText = "Power: \(session.activeHero.powerName)"
            // R3-8: labels stay 8 pt inside the screen and 6 pt apart. Power's label sits to the left of
            // Power (arrow pointing right), Jump's label above Jump.
            let jumpW = Self.width(jumpText), moveW = Self.width(moveText), powerW = Self.width(powerText) + 12
            let jumpY = geometry.jump.y - geometry.jumpSize / 2 - 24
            let jumpX = min(W - 8 - jumpW / 2, geometry.jump.x)
            ZStack {
                pointer(moveText, active: step == .move, arrow: .down)
                    .position(x: max(8 + moveW / 2, min(W - 8 - moveW / 2, geometry.stickRest.x)),
                              y: geometry.stickRest.y - geometry.stickSize / 2 - 24)
                pointer(jumpText, active: step == .jump, arrow: .down)
                    .position(x: jumpX, y: jumpY)
                // R4-5: Power's label sits above Power (beside it, it covered Flare's door in 1-1).
                pointer(powerText, active: step == .freeze || step == .melt, arrow: .down)
                    .position(x: max(8 + powerW / 2, min(W - 8 - powerW / 2, geometry.power.x)),
                              y: geometry.power.y - geometry.powerSize / 2 - 24)
                pointer("Swap", active: step == .swap || step == .cross, arrow: .up)
                    .position(x: swapCenter.x, y: swapCenter.y + 28 + 30)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    enum Arrow { case up, down, left, right }

    /// Approximate label width (13 pt bold Inter) so labels can be kept on screen before layout.
    static func width(_ text: String) -> CGFloat { CGFloat(text.count) * 7.4 + 22 }

    private func pointer(_ text: String, active: Bool, arrow dir: Arrow) -> some View {
        let fill = active ? FFColor.gold : Color.black.opacity(0.7)
        let name: String = switch dir {
        case .up: "arrowtriangle.up.fill"
        case .down: "arrowtriangle.down.fill"
        case .left: "arrowtriangle.left.fill"
        case .right: "arrowtriangle.right.fill"
        }
        let arrow = Image(systemName: name).font(.system(size: 12)).foregroundStyle(fill)
        let label = Text(text)
            .font(FFFont.body(13, weight: .bold))
            .foregroundStyle(active ? FFColor.midnight : FFColor.snow)
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background(Capsule().fill(fill))
            .fixedSize()
        return Group {
            switch dir {
            case .up: VStack(spacing: -2) { arrow; label }
            case .down: VStack(spacing: -2) { label; arrow }
            case .left: HStack(spacing: -2) { arrow; label }
            case .right: HStack(spacing: -2) { label; arrow }
            }
        }
        .scaleEffect(active ? 1.06 : 1)
    }
}

// MARK: - 10 Stuck: hint or skip

struct StuckOverlay: View {
    @ObservedObject var session: GameSession
    let isPro: Bool
    let onHint: () -> Void
    let onSkip: () -> Void
    let onPro: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.82).ignoresSafeArea()
            VStack(spacing: 12) {
                Text("\(max(session.failedTries, AdRules.skipOfferAfterFailedTries)) TRIES ON \(session.level.id) \(session.level.name.uppercased())")
                    .font(FFFont.body(13, weight: .semibold)).tracking(1).foregroundStyle(FFColor.textSecondary)
                Text("Stuck? We've got you.").font(FFFont.display(30)).foregroundStyle(FFColor.snow)
                HStack(spacing: 12) {
                    choice(icon: "lightbulb.fill", tint: FFColor.gold, title: "Show me how", text: "A hint for the next step.", button: "Show a hint", style: .ffPro, action: onHint)
                        .accessibilityIdentifier("stuck.hint")
                    choice(icon: "forward.end.fill", tint: FFColor.glacier, title: "Skip this level", text: "Come back later for the stars.", button: "Skip level", style: .ffOnline, action: onSkip)
                        .accessibilityIdentifier("stuck.skip")
                }
                HStack(spacing: 24) {
                    Button("Keep trying") { session.resume() }
                        .font(FFFont.body(15, weight: .semibold)).foregroundStyle(FFColor.snow)
                        .accessibilityIdentifier("stuck.keepTrying")
                    if !isPro {
                        Button("Pro: unlimited hints") { onPro() }
                            .font(FFFont.body(15, weight: .semibold)).foregroundStyle(FFColor.gold)
                    }
                }
                if !isPro && !session.isOnline {
                    Text("Either one plays a short ad first.").font(FFFont.body(12)).foregroundStyle(FFColor.textSecondary)
                }
            }
            .padding(22)
            .frame(width: 600)
            .background(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(FFColor.stone))
            .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).stroke(FFColor.stoneEdge, lineWidth: 1))
        }
    }

    private func choice(icon: String, tint: Color, title: String, text: String, button: String, style: FFButtonStyle, action: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: icon).font(.system(size: 18, weight: .bold)).foregroundStyle(tint)
                Text(title).font(FFFont.display(19)).foregroundStyle(FFColor.snow).oneLine()
                if !isPro && !session.isOnline { Spacer(minLength: 4); AdTag() }
            }
            Text(text).font(FFFont.body(14)).foregroundStyle(FFColor.textSecondary).fixedSize(horizontal: false, vertical: true)
            Button(button, action: action).buttonStyle(FFButtonStyle(fill: style.fill, edge: style.edge, textColor: style.textColor, height: 48))
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(FFColor.stoneLight))
    }
}

// MARK: - 08 Emote picker (anchored right, under the emote button; the level stays visible)

struct EmotePicker: View {
    @ObservedObject var session: GameSession
    let close: () -> Void
    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.opacity(0.001).ignoresSafeArea().onTapGesture(perform: close)
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Emotes").font(FFFont.display(19)).foregroundStyle(FFColor.snow)
                    Spacer()
                    IconButton(systemName: "xmark", label: "Close", size: 36, action: close)
                }
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    ForEach(Emote.allCases, id: \.self) { e in
                        Button {
                            session.sendEmote(e)
                            close()
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: EmoteText.symbol(e)).font(.system(size: 15)).foregroundStyle(FFColor.gold)
                                Text(EmoteText.text(e)).font(FFFont.body(14, weight: .semibold)).foregroundStyle(FFColor.snow).oneLine()
                            }
                            .frame(maxWidth: .infinity, minHeight: 40)
                            .background(RoundedRectangle(cornerRadius: 12).fill(FFColor.stoneLight))
                        }
                        .buttonStyle(.plain)
                    }
                }
                Text("Hold anywhere on the level to ping a spot.").font(FFFont.body(12)).foregroundStyle(FFColor.textSecondary)
            }
            .padding(14)
            .frame(width: 280)
            .background(RoundedRectangle(cornerRadius: 20).fill(FFColor.stone.opacity(0.96)))
            .padding(.top, 64)
            .padding(.trailing, 70)
        }
    }
}

// MARK: - 17 Partner disconnected

struct DisconnectedOverlay: View {
    @ObservedObject var session: GameSession
    var body: some View {
        ZStack {
            Color.black.opacity(0.82).ignoresSafeArea()
            HStack(spacing: 22) {
                ZStack {
                    Circle().stroke(FFColor.stoneEdge, lineWidth: 8).frame(width: 96, height: 96)
                    Circle().trim(from: 0, to: CGFloat(session.disconnectSeconds) / CGFloat(NetRates.disconnectWait))
                        .stroke(FFColor.glacier, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .frame(width: 96, height: 96)
                    Text("\(max(0, session.disconnectSeconds))").font(FFFont.display(34)).foregroundStyle(FFColor.snow)
                }
                VStack(alignment: .leading, spacing: 10) {
                    Text("\(session.partnerName ?? "Your partner") lost connection").font(FFFont.display(26)).foregroundStyle(FFColor.snow).oneLine()
                    Text("We'll wait \(Int(NetRates.disconnectWait)) seconds. You can also finish on your own.")
                        .font(FFFont.body(15)).foregroundStyle(FFColor.textSecondary).fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 6) {
                        Circle().fill(FFColor.success).frame(width: 8, height: 8)
                        Text("Your connection is fine").font(FFFont.body(13, weight: .semibold)).foregroundStyle(FFColor.success)
                    }
                    HStack(spacing: 12) {
                        Button("Keep playing solo") { session.continueSolo() }.buttonStyle(FFButtonStyle(height: 50))
                            .accessibilityIdentifier("disconnected.solo")
                        Button("Leave level") { session.leave() }.buttonStyle(FFButtonStyle(fill: FFColor.stoneLight, edge: FFColor.stone, height: 50))
                    }
                }
            }
            .padding(24)
            .frame(width: 620)
            .background(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(FFColor.stone))
        }
    }
}
