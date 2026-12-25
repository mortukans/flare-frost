// LaunchConfig.swift
// Launch arguments used by the UI tests that take the designer screenshots.
//   -uitest            no splash delay, no animations that block taps
//   -fresh             start with an empty save (first launch: tutorial)
//   -demo              sample progress (World 1 done, coins, skins) so menus look lived-in
//   -pro               behave as a Pro subscriber
//   -screen <name>     open straight on a screen: home, worlds, levels, game, pause, stuck, results,
//                      unlocked, online, join, quick, lobby, lobbyLeft, disconnected, report, paywall, welcomePro,
//                      skins, packs, daily, profile, settings, layout, emotes, tutorial, splash
//   -level <id>        level for -screen game / results (default 2-4)

import Foundation

enum LaunchConfig {
    static let args = ProcessInfo.processInfo.arguments
    static var isUITest: Bool { args.contains("-uitest") }
    /// The app is only the host of the unit tests: it leaves Game Center and the App Store to them.
    static let isUnitTest = NSClassFromString("XCTestCase") != nil
    static var isDemo: Bool { args.contains("-demo") }
    static var forcePro: Bool { args.contains("-pro") }
    /// Recording only: both heroes are played by buddy brains on the level's scripts.
    static var autoplay: Bool { args.contains("-autoplay") }

    static func value(_ flag: String) -> String? {
        guard let i = args.firstIndex(of: flag), i + 1 < args.count else { return nil }
        return args[i + 1]
    }
    static var screen: String? { value("-screen") }
    /// UI tests: behave like a player who is not signed in to Game Center.
    static var isSignedOutTest: Bool { ProcessInfo.processInfo.arguments.contains("-signedOut") }
    /// TestFlight or a debug build: test-only switches are shown (never in the App Store build).
    static var isTestBuild: Bool {
        #if DEBUG
        return true
        #else
        return Bundle.main.appStoreReceiptURL?.lastPathComponent == "sandboxReceipt"
        #endif
    }
    static var levelId: String { value("-level") ?? "2-4" }

    static func apply(to data: inout SaveData) {
        if args.contains("-fresh") { data = SaveData() }
        guard isDemo else { return }
        var d = SaveData()
        d.tutorialDone = true
        d.consentAsked = true
        d.coins = 1240
        let times: [String: Double] = ["1-1": 41, "1-2": 58, "1-3": 52, "1-4": 71, "1-5": 49, "1-6": 84, "1-7": 77, "2-1": 52, "2-2": 95, "2-3": 70]
        for (id, t) in times {
            d.records[id] = LevelRecord(completed: true, allGems: id != "1-6" && id != "2-2", underPar: id != "2-3" && id != "1-7", bestTime: t)
        }
        d.ownedSkins.insert("flare.neon")
        d.completions = 31
        d.onlineGames = 12
        d.onlineWins = 9
        d.partners = ["Liga", "Jānis", "Anna"]
        d.deaths = 64
        d.seenWorldUnlock = [1, 2]
        data = d
    }
}
