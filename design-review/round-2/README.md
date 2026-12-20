# Flare & Frost — build 0.2.0, answer to review round 1

All images in `screens/` are real simulator screenshots (iPhone 17 Pro, 2622 × 1206) of version 0.2.0,
and `screens-iphone-se/` the same build on iPhone SE (1334 × 750),
same file names as round 1, plus the extras you asked for. All 11 unit tests and 32 UI tests pass.

## Status of your 35 issues

| ID | Status | What changed |
| --- | --- | --- |
| G1 | Done | All 11 levels re-laid out. Rule checked by `tools/validate-levels.mjs` (CI) and the unit test `testNothingInteractiveUnderTheControls`: no spawn, door, plate, lever, gem or block in the bottom-left 5×4 or bottom-right 6×4 tiles, the top 2 rows, or columns 0 and 25. Jump and Power at 45% opacity. *Not done:* dropping to 25% when something is behind them. |
| G2 | Done | Stick invisible until touched; faint hint ring only in the first 3 s of World 1 levels. |
| G3 | Done | The level is scaled to fit inside the horizontal safe area and below the HUD (about 28.8 pt per tile on iPhone 17 Pro). |
| G4 | Done, with a finding | Full Google Fonts files, static instances at real weights (PostScript names `Fredoka-Medium/SemiBold/Bold`, `Inter-*`). **Fredoka itself has no ā, č, ē, ģ, ī, ķ, ļ, ņ, ū** (only š and ž), even in the full family. Player names therefore use Inter everywhere (Home, Profile, Lobby, Online, Daily). See `03b_home_latvian_name` with "Mārtiņš Ķēniņš". Any Latvian UI text later needs Inter or a Fredoka alternative. |
| S02 | Done | Pointer labels next to the real controls ("Drag here to move", "Tap to jump", "Power: …", "Swap"), the current one highlighted; steps accept any order; timer and gems hidden in the tutorial; 1-1 doors moved clear of the controls. See `02c_tutorial_after_3s`. |
| S10 | Done | Counter shows the real tries (5+); content in a centred card over a dim layer that covers the HUD. |
| S13 | Done | Three equal columns, short descriptions (up to 3 lines on small phones), one world dropdown chip, fits 390 pt. |
| S19 | Done | 30 pt title on 2 lines, one-line benefits, close button clear of the cards. Benefits now only promise what exists: no ads, unlimited hints, 2 Pro-only skins, Pro badge, "Storm Peaks world (coming soon)". No monthly skin. |
| G5 | Done | Steel gates (#8C91AE on #2A2F4A), gold outline when open. |
| G6 | Done | One-line texts shrink slightly instead of truncating; long titles take 2 lines. |
| G7 | Done | One source: Game Center name, "Player" when not signed in. |
| G8 | Done | HUD sits above the level (G3) and the level rule keeps rows 0–1 free. |
| S03 | Done | Heroes ~150 pt standing on a floor band; daily title on 2 lines. |
| S04 | Done | Cards scroll to the screen edge, one-line subtitles ("World 2 · freeze & melt"), page dots. |
| S07 | Done | Partner name above their hero online; "waiting" only in solo. |
| S08 | Done | Panel anchored right under the emote button, 2 × 4. |
| S09 | Done | "No stars yet" / "Best: 2 stars" on one line. |
| S11 | Done | Stars fill left to right by count, plus "Finish ✓ · All gems ✗ · Under par ✓". Next level primary (or Levels), duplicate link removed. Online version: `11b_results_online`. |
| S15 | Done | "Play solo while waiting" only after 45 s, grey; back button and world chip in the header. |
| S16 | Done | Level card in the middle (270 pt), HOST badge, host gets Start when the partner is ready, Ready is orange with a green "✓ Ready" state. |
| S18 | Done | Now "Block player", stored on the phone. Still needs your decision on where reports go before release. |
| S20 | Done | Primary "Play", secondary "Choose skins". |
| S21 | Done | Each skin differs in colour and brightness and has an overlay (crown, visor/shield, pixel grid, glow, sparkles). 3 × 2 grid. |
| S22 | Done | Plan bundles: 500 / €0.99, 1,200 / €1.99 "Popular", 3,500 / €4.99 "Best value". No wrapping. |
| S24 | Done | Stars 26 / 33, levels 10 / 11, coins, online levels, partners; 8 achievements in a 2-row grid, locked ones greyed. |
| S25 | Done | Three columns, no scrolling, version in the header. "Act as Pro" only in TestFlight/debug builds (App Store receipt check). |
| S26 | Done | Level 1-1 dimmed behind, slim top bar, resize dot on each control, move-area outline below the bar. |
| T1 | Done | Snapshots 15/s unreliable, a reliable copy every 2 s, stale snapshots dropped by time. |
| T2 | Done | Unlock thresholds read from `Resources/config.json` (Remote Config later). |
| G9 | Done | Hero sprites ~27% bigger (hitbox unchanged). |
| S05 | Done | Unbuilt slots hidden; one "More levels coming soon" tile. |
| S12 | Later | With the final art. |
| S14 | Done | "Ask your friend for the code…" line; error state in `14b_join_room_not_found`. |
| S17 | Done | Card layout with "Your connection is fine". |
| S23 | Done | Title on 2 lines, daily picked from unlocked worlds, "Ends in N h" chip. |

## Hero animation (answer 1)

Code animation stays for now: jump stretch, fall stretch, glow and power rings. The planned sprite sheet
(idle 4, run 8, jump 2, fall 2, land 3, push 6, death 8 @3x) will drop into the hero node; send it when ready.

## What we could not do this round

- **iPhone SE**: `screens-iphone-se/` has every level plus Home, Play online, Lobby, Paywall and Settings at
  667 × 375 pt. Play online was still too tight there (buttons wrapping, middle card squeezing the others);
  fixed in the build now on TestFlight (buttons shrink slightly instead of wrapping, narrower code boxes).
- **Two-phone online recording**: this needs two real iPhones on different networks; the owner will record it.
- **Dynamic 25% opacity** for Jump/Power when something is behind them (G1a, second half).
