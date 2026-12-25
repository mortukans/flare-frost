// Ads.swift — AdMob for free players (design plan § Monetization, GameConstants.AdRules).
//   Interstitial: only when leaving the results screen, at most once every 3 finished levels and every 4 minutes,
//                 never in the tutorial, never online (it would interrupt the partner), never for Pro.
//   Rewarded:     the player chooses it — a hint, a skip after 5 failed tries, or double coins on results.
//                 If no ad is ready, the reward is given anyway: a player is never punished for a missing ad.
//   No banners.
// Consent: Google UMP (GDPR form in the EEA/UK/CH) after the tutorial, then Apple's tracking prompt (ATT, once;
// the owner chose to ask, 2026-12-22), then the SDK starts. Ads work either way; "Allow" gives better-paying ads.
// Debug and TestFlight builds use Google's sample ad units, so no tester ever taps a real ad.
// UI and unit tests never load the SDK; rewarded actions are granted at once there.

import SwiftUI
import GoogleMobileAds
import UserMessagingPlatform
import AppTrackingTransparency

enum AdsConfig {
    static let testInterstitial = "ca-app-pub-3940256099942544/4411468910"
    static let testRewarded = "ca-app-pub-3940256099942544/1712485313"
    /// AdMob › Apps › Flare & Frost › "Results interstitial" / "Hint skip coins rewarded".
    static let realInterstitial = "ca-app-pub-8093231342012061/2809515525"
    static let realRewarded = "ca-app-pub-8093231342012061/3617174040"
    static var interstitialUnit: String { LaunchConfig.isTestBuild ? testInterstitial : realInterstitial }
    static var rewardedUnit: String { LaunchConfig.isTestBuild ? testRewarded : realRewarded }
    /// UI tests and unit tests never touch the SDK.
    static var sdkOff: Bool { LaunchConfig.isUITest || NSClassFromString("XCTestCase") != nil }
}

final class Ads: NSObject, ObservableObject, FullScreenContentDelegate {
    static let shared = Ads()

    /// Set by RootView: true while the player has Pro (no ads at all).
    var isPro: () -> Bool = { false }

    @Published private(set) var ready = false
    /// Settings shows "Ad privacy choices" when this is true (EEA/UK/CH).
    @Published private(set) var privacyOptionsRequired = false
    /// One line for the TestFlight settings section.
    @Published private(set) var status = "not started"

    private var started = false
    private var gathering = false
    private var interstitial: InterstitialAd?
    private var rewarded: RewardedAd?
    private var loadingInterstitial = false
    private var loadingRewarded = false
    private var completionsSinceAd = 0
    private var lastInterstitial = Date.distantPast
    private var afterInterstitial: (() -> Void)?
    private var rewardDone: ((Bool) -> Void)?
    private var earned = false
    private var openedAt = Date.distantPast
    /// Tests: stands in for an ad that is ready to be shown.
    var standIn: (() -> Void)?
    /// An ad is opening or on screen. The buttons under it still take a quick second tap; that must not start the
    /// game behind the ad. (If an ad never reports its end, the next tap after 3 s counts again.)
    private var showing: Bool {
        guard rewardDone != nil || afterInterstitial != nil else { return false }
        return Date().timeIntervalSince(openedAt) < 3 || Self.somethingIsPresented
    }

    // MARK: Consent + start

    /// Call after the tutorial (never during it), for free players only.
    func start() {
        guard !AdsConfig.sdkOff, !isPro(), !gathering, !started else { return }
        gathering = true
        status = "asking consent"
        ConsentInformation.shared.requestConsentInfoUpdate(with: RequestParameters()) { [weak self] error in
            guard let self else { return }
            if let error {
                // Keep going: canRequestAds may still be true from an earlier session.
                self.status = "consent error \((error as NSError).code)"
                self.finishConsent()
                return
            }
            ConsentForm.loadAndPresentIfRequired(from: nil) { [weak self] formError in
                if let formError { self?.status = "consent form error \((formError as NSError).code)" }
                self?.finishConsent()
            }
        }
    }

    private func finishConsent() {
        gathering = false
        privacyOptionsRequired = ConsentInformation.shared.privacyOptionsRequirementStatus == .required
        guard ConsentInformation.shared.canRequestAds, ATTrackingManager.trackingAuthorizationStatus == .notDetermined else {
            startIfAllowed()
            return
        }
        // Let the consent form finish closing, then ask once.
        status = "asking tracking"
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            ATTrackingManager.requestTrackingAuthorization { result in
                DispatchQueue.main.async {
                    self.status = "tracking \(result == .authorized ? "allowed" : "not allowed")"
                    self.startIfAllowed()
                }
            }
        }
    }

    func presentPrivacyOptions() {
        ConsentForm.presentPrivacyOptionsForm(from: nil) { [weak self] _ in self?.startIfAllowed() }
    }

    private func startIfAllowed() {
        guard ConsentInformation.shared.canRequestAds else { status = "consent: cannot request ads"; return }
        guard !started else { return }
        started = true
        status = "starting SDK"
        MobileAds.shared.start { [weak self] _ in
            DispatchQueue.main.async {
                guard let self else { return }
                self.ready = true
                self.status = LaunchConfig.isTestBuild ? "ready (sample ads)" : "ready"
                self.loadInterstitial()
                self.loadRewarded()
            }
        }
    }

    // MARK: Loading

    private func loadInterstitial() {
        guard ready, interstitial == nil, !loadingInterstitial, !isPro() else { return }
        loadingInterstitial = true
        InterstitialAd.load(with: AdsConfig.interstitialUnit, request: Request()) { [weak self] ad, error in
            DispatchQueue.main.async {
                guard let self else { return }
                self.loadingInterstitial = false
                self.interstitial = ad
                if let error { self.status = "interstitial no fill (\((error as NSError).code))" }
            }
        }
    }

    private func loadRewarded() {
        guard ready, rewarded == nil, !loadingRewarded, !isPro() else { return }
        loadingRewarded = true
        RewardedAd.load(with: AdsConfig.rewardedUnit, request: Request()) { [weak self] ad, error in
            DispatchQueue.main.async {
                guard let self else { return }
                self.loadingRewarded = false
                self.rewarded = ad
                if let error { self.status = "rewarded no fill (\((error as NSError).code))" }
            }
        }
    }

    // MARK: Interstitial

    /// A solo level was finished (not the tutorial, not skipped).
    func noteCompletion() { completionsSinceAd += 1 }

    /// Leaving the results screen: shows an interstitial if one is due, then runs `next`.
    func showInterstitialIfDue(online: Bool, then next: @escaping () -> Void) {
        if showing { return }
        guard !isPro(), !online,
              completionsSinceAd >= AdRules.interstitialEveryNthCompletion,
              Date().timeIntervalSince(lastInterstitial) >= AdRules.interstitialMinInterval,
              let show = standIn ?? takeInterstitial() else {
            next()
            return
        }
        completionsSinceAd = 0
        lastInterstitial = Date()
        openedAt = Date()
        afterInterstitial = next
        show()
    }

    private func takeInterstitial() -> (() -> Void)? {
        guard !AdsConfig.sdkOff, ready, let ad = interstitial, let vc = Self.topViewController() else { return nil }
        interstitial = nil
        return { ad.fullScreenContentDelegate = self; ad.present(from: vc) }
    }

    // MARK: Rewarded

    /// The player chose to watch an ad. `done(true)` = give the reward.
    func showRewarded(_ done: @escaping (Bool) -> Void) {
        if showing { return }
        if (AdsConfig.sdkOff && standIn == nil) || isPro() { done(true); return }
        guard let show = standIn ?? takeRewarded() else {
            // No ad ready (offline, no fill, consent refused): give it anyway.
            loadRewarded()
            done(true)
            return
        }
        earned = false
        openedAt = Date()
        rewardDone = done
        show()
    }

    private func takeRewarded() -> (() -> Void)? {
        guard let ad = rewarded, let vc = Self.topViewController() else { return nil }
        rewarded = nil
        return {
            ad.fullScreenContentDelegate = self
            ad.present(from: vc) { [weak self] in
                DispatchQueue.main.async { self?.earned = true }
            }
        }
    }

    // MARK: FullScreenContentDelegate

    func adDidDismissFullScreenContent(_ ad: FullScreenPresentingAd) {
        // The reward callback is queued on main before the dismissal, so hop once more before reading `earned`.
        DispatchQueue.main.async { self.finishFullScreen(failed: false) }
    }

    func ad(_ ad: FullScreenPresentingAd, didFailToPresentFullScreenContentWithError error: Error) {
        DispatchQueue.main.async {
            self.status = "show failed (\((error as NSError).code))"
            self.finishFullScreen(failed: true)
        }
    }

    func finishFullScreen(failed: Bool) {
        if let done = rewardDone {
            rewardDone = nil
            done(failed || earned)
        }
        if let next = afterInterstitial {
            afterInterstitial = nil
            next()
        }
        loadInterstitial()
        loadRewarded()
    }

    private static var somethingIsPresented: Bool {
        UIApplication.shared.connectedScenes.contains { ($0 as? UIWindowScene)?.keyWindow?.rootViewController?.presentedViewController != nil }
    }

    private static func topViewController() -> UIViewController? {
        var vc = UIApplication.shared.connectedScenes
            .compactMap { ($0 as? UIWindowScene)?.keyWindow?.rootViewController }.first
        while let presented = vc?.presentedViewController { vc = presented }
        return vc
    }
}

/// Designer R5: a small gold pill (play triangle + "Ad") next to anything that plays a rewarded ad.
struct AdTag: View {
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "play.fill").font(.system(size: 9, weight: .bold))
            Text("Ad").font(FFFont.body(12, weight: .bold))
        }
        .foregroundStyle(FFColor.warmBackground)
        .padding(.horizontal, 9).padding(.vertical, 3)
        .background(Capsule().fill(FFColor.gold))
        .fixedSize()
        .accessibilityLabel("Plays an ad")
    }
}
