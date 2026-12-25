import XCTest
import UIKit

/// Saves a real simulator screenshot (attachment + file in SCREENSHOT_DIR on CI).
enum Shot {
    static func save(_ app: XCUIApplication, _ name: String) {
        checkHeaderOnScreen(app, name)
        checkAllEdges(app, name)
        let png = upright(XCUIScreen.main.screenshot().image, app: app)
        let attachment = XCTAttachment(data: png, uniformTypeIdentifier: "public.png")
        attachment.name = name
        attachment.lifetime = .keepAlways
        XCTContext.runActivity(named: "shot \(name)") { $0.add(attachment) }
        guard let dir = ProcessInfo.processInfo.environment["SCREENSHOT_DIR"], !dir.isEmpty else { return }
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        try? png.write(to: URL(fileURLWithPath: dir).appendingPathComponent("\(name).png"))
    }
}

extension Shot {
    /// R5-1: the simulator hands back landscape screens as portrait images. Turn them upright, and fail
    /// if a capture is still taller than wide.
    static func upright(_ img: UIImage, app: XCUIApplication) -> Data {
        // `image.size` already honours imageOrientation; drawing it bakes that orientation into the pixels.
        var src = img
        if img.size.height > img.size.width, let cg = img.cgImage {
            // The interface side decides which way the portrait capture is turned (the app reports it).
            let probe = app.descendants(matching: .any).matching(identifier: "ui.orientation").firstMatch
            let side = probe.exists ? probe.label : "unknown"
            src = UIImage(cgImage: cg, scale: img.scale, orientation: side == "landscapeLeft" ? .right : .left)
        }
        let format = UIGraphicsImageRendererFormat(); format.scale = img.scale
        let out = UIGraphicsImageRenderer(size: src.size, format: format).image { _ in src.draw(at: .zero) }
        XCTAssertTrue(out.size.width > out.size.height, "R5-1: screenshot is not landscape")
        return out.pngData() ?? XCUIScreen.main.screenshot().pngRepresentation
    }

    /// Designer review R2-2: a screen's back button, title and top line must stay inside the screen
    /// (content taller than the phone used to push them off the top).
    static func checkHeaderOnScreen(_ app: XCUIApplication, _ name: String) {
        let win = app.windows.firstMatch.frame
        guard win.height > 0 else { return }
        for id in ["back", "screen.title", "results.top", "paywall.close"] {
            let e = app.descendants(matching: .any).matching(identifier: id).firstMatch
            guard e.exists else { continue }
            let f = e.frame
            XCTAssertTrue(f.minY >= win.minY - 0.5 && f.maxY <= win.maxY + 0.5,
                          "\(name): '\(id)' is outside the screen (\(f) in \(win))")
        }
    }
}

extension Shot {
    /// Designer review R3-1: every button and text must sit fully inside the screen on all four edges,
    /// at least 2 pt in. Things inside a scroll view are skipped (they may scroll off on purpose), as
    /// are full-screen tap catchers. Prints one line per screen so the CI log shows the result.
    static func checkAllEdges(_ app: XCUIApplication, _ name: String) {
        guard let root = try? app.snapshot() else { return }
        let win = app.windows.firstMatch.frame
        guard win.width > 0 else { return }
        let inside = win.insetBy(dx: 2, dy: 2)
        var checked = 0, bad: [String] = []
        func walk(_ e: XCUIElementSnapshot, inScroll: Bool) {
            let scroll = inScroll || e.elementType == .scrollView
            let f = e.frame
            if !scroll, e.elementType == .button || e.elementType == .staticText,
               f.width > 1, f.height > 1, f.width < win.width * 0.9, f.height < win.height * 0.9 {
                checked += 1
                if !inside.contains(f) {
                    let label = e.identifier.isEmpty ? e.label : e.identifier
                    bad.append("'\(label.prefix(30))' \(Int(f.minX)),\(Int(f.minY)) \(Int(f.width))x\(Int(f.height))")
                }
            }
            for c in e.children { walk(c, inScroll: scroll) }
        }
        walk(root, inScroll: false)
        print("R3-1 edges \(name): \(checked) elements, \(bad.isEmpty ? "all inside" : "\(bad.count) outside")")
        for b in bad { XCTFail("\(name): \(b) is outside the screen (\(Int(win.width))x\(Int(win.height)))") }
    }
}

/// One screenshot per screen, named by the number in the designer's hand-off (design/screens/NN-*.png).
/// Launch arguments are documented in FlareFrost/Core/LaunchConfig.swift.
final class ScreensUITests: XCTestCase {

    override func setUp() {
        continueAfterFailure = true
        // The app supports landscape only; on iPhone let it rotate itself (forcing the device orientation
        // produced rotated, cropped screenshots). The iPad simulator stays in portrait and pillarboxes a
        // landscape-only app, so turn the iPad to landscape (R3-2).
        if UIDevice.current.userInterfaceIdiom == .pad { XCUIDevice.shared.orientation = .landscapeLeft }
    }

    private func open(_ screen: String, _ extra: [String] = [], wait: Double = 1.6) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest", "-demo", "-screen", screen] + extra
        app.launch()
        Thread.sleep(forTimeInterval: wait)
        return app
    }

    func test01_Splash() { Shot.save(open("splash", wait: 1.2), "01_splash") }

    func test02_Tutorial() {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest", "-fresh", "-screen", "tutorial"]
        app.launch()
        Thread.sleep(forTimeInterval: 2)
        Shot.save(app, "02_tutorial_step1_move")
        let swap = app.buttons["game.swap"]
        if swap.waitForExistence(timeout: 5) { swap.tap() }
        Thread.sleep(forTimeInterval: 0.8)
        Shot.save(app, "02b_tutorial_swapped_to_frost")
    }

    func test03_Home() { Shot.save(open("home"), "03_home") }
    func test04_Worlds() { Shot.save(open("worlds"), "04_world_map") }
    func test05_Levels() { Shot.save(open("levels", ["-level", "2-4"]), "05_level_select") }

    func test06_GameplaySolo() {
        let app = open("game", ["-level", "2-4"], wait: 2.5)
        Shot.save(app, "06_gameplay_solo")
        let power = app.otherElements["game.power"].exists ? app.otherElements["game.power"] : app.buttons["game.power"]
        if power.exists { power.tap() }
        Thread.sleep(forTimeInterval: 0.25)
        Shot.save(app, "06b_gameplay_power")
    }

    func test07_GameplayDuo() { Shot.save(open("duo", ["-level", "2-4"], wait: 2.5), "07_gameplay_online_duo") }
    func test08_Emotes() { Shot.save(open("emotes", ["-level", "2-4"], wait: 2.5), "08_emote_picker") }
    func test09_Pause() { Shot.save(open("pause", ["-level", "2-4"], wait: 2.5), "09_pause") }
    func test10_Stuck() { Shot.save(open("stuck", ["-level", "2-4"], wait: 2.5), "10_stuck_hint_or_skip") }
    func test11_Results() { Shot.save(open("results", ["-level", "2-4"], wait: 3), "11_results") }
    func test11b_ResultsOnline() { Shot.save(open("resultsDuo", ["-level", "2-4"], wait: 3), "11b_results_online") }
    func test14b_JoinError() { Shot.save(open("join", ["-joinError"]), "14b_join_room_not_found") }
    func test03b_HomeLatvianName() { Shot.save(open("home", ["-level", "1-1"]), "03b_home_latvian_name") }

    func test12_WorldUnlocked() { Shot.save(open("unlocked"), "12_world_unlocked") }
    func test13_OnlineHub() { Shot.save(open("online"), "13_play_online_hub") }
    func test14_JoinCode() { Shot.save(open("join"), "14_join_with_code") }
    func test15_QuickMatch() { Shot.save(open("quick", wait: 2.5), "15_quick_match_search") }
    func test16_Lobby() { Shot.save(open("lobby"), "16_room_lobby") }
    func test16b_LobbyPartnerLeft() {
        let app = open("lobbyLeft")
        XCTAssertTrue(app.staticTexts["lobby.note"].label.hasPrefix("Liga left."))
        XCTAssertFalse(app.buttons["lobby.start"].isEnabled)
        Shot.save(app, "16b_room_lobby_partner_left")
    }
    func test17_Disconnected() { Shot.save(open("disconnected", ["-level", "2-4"], wait: 3), "17_partner_disconnected") }
    func test18_Report() { Shot.save(open("report"), "18_report_player") }
    func test19_Paywall() { Shot.save(open("paywall"), "19_pro_paywall") }
    func test20_WelcomePro() { Shot.save(open("welcomePro", ["-pro"]), "20_welcome_to_pro") }
    func test21_Skins() { Shot.save(open("skins"), "21_shop_skins") }
    func test22_Packs() { Shot.save(open("packs"), "22_shop_packs_and_coins") }
    func test23_Daily() { Shot.save(open("daily"), "23_daily_challenge") }
    func test24_Profile() { Shot.save(open("profile"), "24_profile") }
    func test25_Settings() { Shot.save(open("settings"), "25_settings") }
    func test26_Layout() { Shot.save(open("layout"), "26_button_layout_editor") }

    /// Tutorial pointer labels after a few seconds (step 1 highlighted).
    func test02c_TutorialPointers() {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest", "-fresh", "-screen", "tutorial"]
        app.launch()
        Thread.sleep(forTimeInterval: 4)
        Shot.save(app, "02c_tutorial_after_3s")
    }

    /// Every level once, as the designer asked for real level shots.
    func test30_AllLevels() {
        // Worlds 1-2 have 15 levels, worlds 3-4 have 12.
        let ids = [(1, 15), (2, 15), (3, 12), (4, 12)].flatMap { w, n in (1...n).map { "\(w)-\($0)" } }
        for id in ids {
            let app = open("game", ["-level", id], wait: 2.2)
            Shot.save(app, "L\(id)_level")
            app.terminate()
        }
    }

    /// About 15 seconds of play in 2-4 while CI records the simulator screen (premium hand-off: check
    /// glow, particles and frame rate). Not a check; it only drives the controls.
    func test50_PlayLevelForRecording() {
        let app = open("game", ["-level", "2-4"], wait: 2)
        let jump = app.descendants(matching: .any)["game.jump"]
        let power = app.descendants(matching: .any)["game.power"]
        let move = app.descendants(matching: .any)["game.move"]
        for i in 0..<6 {
            if move.exists {
                let a = move.coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.75))
                a.press(forDuration: 0.05, thenDragTo: move.coordinate(withNormalizedOffset: CGVector(dx: i % 2 == 0 ? 0.75 : 0.15, dy: 0.75)), withVelocity: .slow, thenHoldForDuration: 0.9)
            }
            if jump.exists { jump.tap() }
            Thread.sleep(forTimeInterval: 0.5)
            if i % 2 == 1, power.exists { power.tap() }
            Thread.sleep(forTimeInterval: 0.4)
        }
    }

    /// Recording for the designer: both heroes played by buddy brains through levels from every world.
    func test51_AutoplayShowcase() {
        for id in ["1-1", "1-8", "1-15", "2-4", "2-11", "3-2", "3-9", "4-6", "4-12"] {
            let app = open("game", ["-level", id, "-autoplay"], wait: 1)
            _ = app.descendants(matching: .any)["results.top"].waitForExistence(timeout: 45)
            Thread.sleep(forTimeInterval: 2.5)
            app.terminate()
        }
    }

    /// Level 1-1 on its own, for the Pro Max and iPad passes (R2-1).
    func test31_LevelOne() { Shot.save(open("game", ["-level", "1-1"], wait: 2.2), "L1-1_level") }

    /// Storm Peaks: the start of each tall level.
    func test32_StormPeaks() { for n in 1...3 { Shot.save(open("game", ["-level", "5-\(n)"], wait: 2.2), "L5-\(n)_level") } }

    /// 1.0.1: signed out, the sign-in button and every online button must show something, never nothing.
    func test41_SignedOutAlwaysGetsAnAnswer() {
        let app = open("online", ["-signedOut"])
        for id in ["online.signin", "online.create", "online.quick"] {
            let b = app.buttons[id]
            XCTAssertTrue(b.waitForExistence(timeout: 10), "\(id) is on screen")
            b.tap()
            let alert = app.alerts["Sign in to Game Center"]
            XCTAssertTrue(alert.waitForExistence(timeout: 5), "\(id) shows the sign-in steps")
            XCTAssertTrue(alert.buttons["Open Settings"].exists)
            alert.buttons["Not now"].tap()
            XCTAssertTrue(alert.waitForNonExistence(timeout: 5))
        }
    }

    /// Real play: from Home into the first level and back via pause.
    func test40_JourneyHomeToLevelAndBack() {
        let app = open("home")
        let play = app.buttons["home.play"]
        XCTAssertTrue(play.waitForExistence(timeout: 10))
        play.tap()
        let w1 = app.buttons["world.1"]
        XCTAssertTrue(w1.waitForExistence(timeout: 15))
        w1.tap()   // the demo player is in world 2, so this only selects world 1; Enter opens it
        XCTAssertTrue(app.buttons["chest.1"].waitForExistence(timeout: 15), "world 1 is selected")
        app.buttons["worlds.enter"].tap()   // one tap must be enough: do not retry here
        // 1-8 is the next level to play in the demo save: the list opens centred on it.
        let next = app.buttons["level.1-8"]
        XCTAssertTrue(next.waitForExistence(timeout: 20), "world 1 opens its levels")
        next.tap()
        let pause = app.buttons["game.pause"]
        XCTAssertTrue(pause.waitForExistence(timeout: 15))
        pause.tap()
        let quit = app.buttons["pause.quit"]
        XCTAssertTrue(quit.waitForExistence(timeout: 15))
        quit.tap()
        XCTAssertTrue(next.waitForExistence(timeout: 10), "back on level select")
    }
}
