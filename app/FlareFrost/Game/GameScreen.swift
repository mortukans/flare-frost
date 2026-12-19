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
                    .accessibilityLabel("Level \(session.level.id) \(session.level.name)")
                    .accessibilityIdentifier("game.scene")
                    .gesture(pingGesture(in: geo.size))

                if session.phase == .playing || session.phase == .dying {
                    TouchControls(session: session, layout: save.settings.layout, leftHanded: save.settings.leftHanded)
                }
                hud
                if let coach = session.coach, session.phase == .playing { CoachBanner(step: coach) }
                if let hintText { hintBanner(hintText) }
                overlays
            }
        }
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .onChange(of: session.phase) { _, phase in
            if phase == .complete, let r = session.result { app.showResults(r) }
        }
        .onAppear {
            if LaunchConfig.screen == "pause" { DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { session.pause() } }
            if LaunchConfig.screen == "stuck" { DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { session.phase = .stuck } }
            if LaunchConfig.screen == "disconnected" { DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { session.phase = .partnerLost } }
        }
    }

    // MARK: HUD

    private var hud: some View {
        VStack {
            HStack(alignment: .top, spacing: 12) {
                IconButton(systemName: "pause.fill", label: "Pause") { session.pause() }
                    .accessibilityIdentifier("game.pause")
                Chip(fill: Color.black.opacity(0.55)) {
                    Text("\(session.level.id) \(session.level.name)").font(FFFont.display(17)).foregroundStyle(FFColor.snow)
                    Text(formatTime(session.clock)).font(FFFont.display(17)).foregroundStyle(FFColor.gold).monospacedDigit()
                    gemCount(.flare, session.gems.flare, session.gems.flareTotal)
                    Text("·").foregroundStyle(FFColor.textSecondary)
                    gemCount(.frost, session.gems.frost, session.gems.frostTotal)
                }
                Spacer()
                if session.isOnline { partnerChip } else { swapControl }
            }
            .padding(.horizontal, 44)
            .padding(.top, 10)
            Spacer()
        }
    }

    private func gemCount(_ hero: Hero, _ n: Int, _ total: Int) -> some View {
        HStack(spacing: 4) {
            Image(systemName: "diamond.fill").font(.system(size: 12)).foregroundStyle(hero == .flare ? FFColor.ember : FFColor.frost)
            Text("\(n)/\(total)").font(FFFont.display(16)).foregroundStyle(hero.textColor)
        }
        .accessibilityLabel("\(hero.displayName) gems \(n) of \(total)")
    }

    private var swapControl: some View {
        HStack(spacing: 10) {
            Chip(fill: Color.black.opacity(0.55)) {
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

    private var partnerChip: some View {
        HStack(spacing: 10) {
            Button { showEmotes = true } label: {
                Image(systemName: "face.smiling.inverse").font(.system(size: 20, weight: .bold)).foregroundStyle(FFColor.gold)
                    .frame(width: 44, height: 44).background(Circle().fill(Color.black.opacity(0.55)))
            }
            .accessibilityLabel("Emotes")
            .accessibilityIdentifier("game.emotes")
            Chip(fill: Color.black.opacity(0.55)) {
                Circle().fill(session.localHero.other.color).frame(width: 10, height: 10)
                Text(session.partnerName ?? "Partner").font(FFFont.body(14, weight: .semibold)).foregroundStyle(FFColor.snow)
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
                session.ping(atWorld: session.scene.convertPoint(fromView: drag.location))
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

    @ViewBuilder private var overlays: some View {
        switch session.phase {
        case .paused:
            PauseOverlay(session: session, onHint: { hintText = session.useHint(); session.resume() },
                         onSettings: { app.push(.settings) }, onQuit: { session.leave() })
        case .stuck:
            StuckOverlay(session: session, isPro: store.isPro,
                         onHint: { hintText = session.useHint(); session.resume() },
                         onSkip: { session.skipLevel() },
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
                moveArea(width: moveW, height: h)
                    .position(x: leftHanded ? w - moveW / 2 : moveW / 2, y: h / 2)
                powerButton
                    .position(point(layout.power, w, h))
                jumpButton
                    .position(point(layout.jump, w, h))
            }
        }
        .ignoresSafeArea()
    }

    private func point(_ p: CGPoint, _ w: CGFloat, _ h: CGFloat) -> CGPoint {
        CGPoint(x: (leftHanded ? 1 - p.x : p.x) * w, y: p.y * h)
    }

    private func moveArea(width: CGFloat, height: CGFloat) -> some View {
        let rest = CGPoint(x: leftHanded ? width - 120 : 120, y: height - 90)
        return ZStack {
            Color.white.opacity(0.001)
            let origin = stickOrigin ?? rest
            Circle().stroke(Color.white.opacity(0.25), lineWidth: 3).frame(width: 104 * layout.scale, height: 104 * layout.scale)
                .position(origin)
            Circle().fill(Color.white.opacity(0.35)).frame(width: 46 * layout.scale, height: 46 * layout.scale)
                .position(knob(origin: origin))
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

    private var jumpButton: some View {
        let size = 96 * layout.scale
        return Text("Jump")
            .font(FFFont.display(20))
            .foregroundStyle(FFColor.snow)
            .frame(width: size, height: size)
            .background(Circle().fill(Color.black.opacity(jumpDown ? 0.6 : 0.4)))
            .overlay(Circle().stroke(Color.white.opacity(0.35), lineWidth: 4))
            .scaleEffect(jumpDown ? 0.94 : 1)
            .contentShape(Circle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        if !jumpDown { jumpDown = true; session.controls.jumpQueued = true; session.controls.jumpHeld = true }
                    }
                    .onEnded { _ in jumpDown = false; session.controls.jumpHeld = false }
            )
            .accessibilityLabel("Jump")
            .accessibilityIdentifier("game.jump")
            .accessibilityAddTraits(.isButton)
    }

    private var powerButton: some View {
        let size = 76 * layout.scale
        let hero = session.isOnline ? session.localHero : session.activeHero
        return Image(systemName: hero.powerSymbol)
            .font(.system(size: 28 * layout.scale, weight: .bold))
            .foregroundStyle(hero == .flare ? FFColor.gold : FFColor.frost)
            .frame(width: size, height: size)
            .background(Circle().fill(hero == .flare ? FFColor.warmBackground : FFColor.coldBackground).opacity(powerDown ? 1 : 0.85))
            .overlay(Circle().stroke(hero.color, lineWidth: 4))
            .overlay(Circle().trim(from: 0, to: session.cooldown).stroke(Color.white.opacity(0.85), style: StrokeStyle(lineWidth: 4, lineCap: .round)).rotationEffect(.degrees(-90)))
            .scaleEffect(powerDown ? 0.94 : 1)
            .contentShape(Circle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in if !powerDown { powerDown = true; session.controls.powerQueued = true } }
                    .onEnded { _ in powerDown = false }
            )
            .accessibilityLabel(hero.powerName)
            .accessibilityIdentifier("game.power")
            .accessibilityAddTraits(.isButton)
    }
}

// MARK: - 02 Tutorial coach marks

struct CoachBanner: View {
    let step: CoachStep
    var body: some View {
        VStack {
            HStack(spacing: 12) {
                Text("\(step.rawValue + 1)/\(CoachStep.allCases.count)")
                    .font(FFFont.display(15))
                    .foregroundStyle(FFColor.midnight)
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .background(Capsule().fill(FFColor.gold))
                Text(step.text).font(FFFont.body(16, weight: .semibold)).foregroundStyle(FFColor.snow)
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
            HStack(alignment: .center, spacing: 40) {
                VStack(alignment: .leading, spacing: 14) {
                    Text("\(session.level.id) \(session.level.name.uppercased()) · \(formatTime(session.clock))")
                        .font(FFFont.body(15, weight: .semibold)).foregroundStyle(FFColor.textSecondary)
                    Text("Paused").font(FFFont.display(56)).foregroundStyle(FFColor.snow)
                    HStack(spacing: 10) {
                        Chip(fill: FFColor.stone) {
                            Image(systemName: "star").foregroundStyle(FFColor.gold)
                            Text("best: \(save.record(session.level.id).stars) stars").font(FFFont.body(15, weight: .semibold)).foregroundStyle(FFColor.snow)
                        }
                        Chip(fill: FFColor.stone) {
                            Text("par \(formatTime(Double(session.level.parSeconds)))").font(FFFont.body(15, weight: .semibold)).foregroundStyle(FFColor.snow)
                        }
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
                    MenuRow(icon: "arrow.counterclockwise", title: "Restart level") { session.restart() }
                    MenuRow(icon: "lightbulb", title: "Hint", badge: store.isPro ? "Pro" : "Free in beta", action: onHint)
                    MenuRow(icon: "gearshape", title: "Settings", action: onSettings)
                    MenuRow(icon: "rectangle.portrait.and.arrow.right", title: session.isOnline ? "Leave game" : "Quit to level select", action: onQuit)
                        .accessibilityIdentifier("pause.quit")
                }
                .frame(width: 330)
            }
            .padding(.horizontal, 56)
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
                    Text(badge).font(FFFont.body(12, weight: .bold)).foregroundStyle(FFColor.warmBackground)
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

// MARK: - 10 Stuck: hint or skip

struct StuckOverlay: View {
    @ObservedObject var session: GameSession
    let isPro: Bool
    let onHint: () -> Void
    let onSkip: () -> Void
    let onPro: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.78).ignoresSafeArea()
            VStack(spacing: 16) {
                Text("\(session.failedTries) TRIES ON \(session.level.id) \(session.level.name.uppercased())")
                    .font(FFFont.body(14, weight: .semibold)).foregroundStyle(FFColor.textSecondary)
                Text("Stuck? We've got you.").font(FFFont.display(36)).foregroundStyle(FFColor.snow)
                HStack(spacing: 14) {
                    choice(icon: "lightbulb.fill", tint: FFColor.gold, title: "Show me how", text: "A hint for the next step of this level.", button: "Show a hint", style: .ffPro, action: onHint)
                        .accessibilityIdentifier("stuck.hint")
                    choice(icon: "forward.end.fill", tint: FFColor.glacier, title: "Skip this level", text: "Unlock the next level. You can come back for the stars.", button: "Skip level", style: .ffOnline, action: onSkip)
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
                Text("Test build: hints and skips are free. The released game uses a short ad or Pro.")
                    .font(FFFont.body(12)).foregroundStyle(FFColor.textSecondary)
            }
            .padding(.horizontal, 60)
        }
    }

    private func choice(icon: String, tint: Color, title: String, text: String, button: String, style: FFButtonStyle, action: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: icon).font(.system(size: 22, weight: .bold)).foregroundStyle(tint)
            Text(title).font(FFFont.display(21)).foregroundStyle(FFColor.snow)
            Text(text).font(FFFont.body(14)).foregroundStyle(FFColor.textSecondary).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            Button(button, action: action).buttonStyle(style)
        }
        .padding(18)
        .frame(maxWidth: 330, minHeight: 200, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(FFColor.stone))
    }
}

// MARK: - 08 Emote picker

struct EmotePicker: View {
    @ObservedObject var session: GameSession
    let close: () -> Void
    var body: some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea().onTapGesture(perform: close)
            VStack(spacing: 14) {
                HStack {
                    Text("Send an emote").font(FFFont.display(22)).foregroundStyle(FFColor.snow)
                    Spacer()
                    IconButton(systemName: "xmark", label: "Close", size: 40, action: close)
                }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 10) {
                    ForEach(Emote.allCases, id: \.self) { e in
                        Button {
                            session.sendEmote(e)
                            close()
                        } label: {
                            VStack(spacing: 6) {
                                Image(systemName: EmoteText.symbol(e)).font(.system(size: 22)).foregroundStyle(FFColor.gold)
                                Text(EmoteText.text(e)).font(FFFont.body(14, weight: .semibold)).foregroundStyle(FFColor.snow)
                            }
                            .frame(maxWidth: .infinity, minHeight: 70)
                            .background(RoundedRectangle(cornerRadius: 16).fill(FFColor.stoneLight))
                        }
                        .buttonStyle(.plain)
                    }
                }
                Text("Ping: press and hold anywhere on the level to show your partner a spot.")
                    .font(FFFont.body(13)).foregroundStyle(FFColor.textSecondary)
            }
            .padding(20)
            .frame(width: 520)
            .background(RoundedRectangle(cornerRadius: 22).fill(FFColor.stone))
        }
    }
}

// MARK: - 17 Partner disconnected

struct DisconnectedOverlay: View {
    @ObservedObject var session: GameSession
    var body: some View {
        ZStack {
            Color.black.opacity(0.78).ignoresSafeArea()
            VStack(spacing: 16) {
                ZStack {
                    Circle().stroke(FFColor.stoneEdge, lineWidth: 8).frame(width: 96, height: 96)
                    Circle().trim(from: 0, to: CGFloat(session.disconnectSeconds) / CGFloat(NetRates.disconnectWait))
                        .stroke(FFColor.glacier, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .frame(width: 96, height: 96)
                    Text("\(max(0, session.disconnectSeconds))").font(FFFont.display(34)).foregroundStyle(FFColor.snow)
                }
                Text("\(session.partnerName ?? "Your partner") lost connection").font(FFFont.display(30)).foregroundStyle(FFColor.snow)
                Text("We'll wait \(Int(NetRates.disconnectWait)) seconds for them to come back. You can also keep playing from here on your own, with swap.")
                    .font(FFFont.body(15)).foregroundStyle(FFColor.textSecondary).multilineTextAlignment(.center).frame(maxWidth: 480)
                HStack(spacing: 14) {
                    Button("Keep playing solo") { session.continueSolo() }.buttonStyle(.ffPrimary).frame(width: 240)
                        .accessibilityIdentifier("disconnected.solo")
                    Button("Leave level") { session.leave() }.buttonStyle(FFButtonStyle(fill: FFColor.stoneLight, edge: FFColor.stone)).frame(width: 200)
                }
            }
        }
    }
}
