# Flare & Frost — build 1, real screens for design review

Every image in `screens/` (2622 × 1206, iPhone 17 Pro simulator) is a screenshot of the running app (iPhone simulator, landscape), taken by
the UI tests on GitHub's Mac runner. Nothing here is a mockup. File names start with the screen number
from your hand-off (`design/screens/NN-*.png`), so you can compare them side by side.

App: native Swift, SwiftUI menus, SpriteKit gameplay, iOS 17+, iPhone and iPad, landscape only.
Fonts: your Fredoka and Inter (converted from the woff2 files to TTF; PostScript names `FredokaLight-*`, `Inter-*`).
Colours: exactly `brand/tokens.json`. Heroes and app icon: your PNGs from `brand/`.

## What is real in build 1

- **Movement engine**: custom tile-grid platformer at a fixed 60 Hz (no SpriteKit physics), run, variable
  jump, coyote time, jump buffer, as in the plan. Jump was raised from 620 to 650 so 3-tile ledges are reachable.
- **Hazards**: water kills Flare, lava kills Frost, ooze kills both; restart in 0.8 s. Hazards have patterns
  (waves, bubbles, spikes), not only colour.
- **Powers**: Frost's Freeze turns the whole connected water surface into ice for 6 s (it spreads along the
  surface, so one freeze bridges a lake). Flare's Heat pulse melts a connected ice wall and thaws frozen water.
- **Objects**: pressure plates, levers, gates, moving platforms, push blocks, gems, doors. Fire/ice gates are
  in the engine but no level uses them yet.
- **11 levels**: World 1 Ember Ruins 1-1…1-7, World 2 Glacier Halls 2-1…2-4 (2-4 is your Frozen Crossing,
  unchanged). Every level needs both heroes. World 2 opens at 10 stars (the plan's 30 assumes 15 levels).
- **Solo with swap**, touch controls (floating stick, Jump, Power with cooldown ring), game controllers.
- **Online**: Game Center sign-in, invite a friend, 6-letter room codes, quick match per world, lobby,
  hero state 30×/s, host-owned objects (snapshots 15×/s), deaths/restart/finish, emotes and pings,
  disconnect wait with "keep playing solo". Not yet tested on two phones.
- **Progress**: stars (finish, all gems, par), best times, coins, world unlocks, daily challenge (one bundled
  level per day), skins bought with coins.
- **StoreKit 2** code for Pro (monthly, yearly with trial), skin pack, level pack, coins, restore. The products
  are not created in App Store Connect yet, so buying shows "not available in this test build".

## Simplified or missing (on purpose, for this round)

- **Art**: grey-box-plus. Tiles are flat shapes in the brand colours, no world tilesets, no hero animations
  (sprites flip and stretch), simple particle bursts. Final art, five tilesets and music are still to come.
- **No ads, no consent or tracking prompts** in this build. Hints and skips are free and say so.
- **Sound**: none yet. The Sound and Music switches exist.
- **Daily leaderboard**: shows only your own best time; Game Center leaderboards come later.
- **Worlds 3, 4 and Storm Peaks**: cards are shown ("Coming soon" / "Pro world"); steam, fans, mirrors,
  light beams and wind are not built.
- **iCloud save**: local save only for now.
- **Report player**: stores the block on the phone; there is no server to send reports to.

## Screens

| # | File | Notes |
| --- | --- | --- |
| 01 | 01_splash | Wordmark, both heroes, progress bar (1.3 s) |
| 02 | 02_tutorial_* | Level 1-1 with coach marks, 7 steps: move, jump, swap, freeze, cross, melt, doors |
| 03 | 03_home | Profile chip, Shop, Awards (opens Profile), coins, Go Pro, Settings, Play, Play online, daily card |
| 04 | 04_world_map | 5 world cards, stars per world, locks, "You are here", Pro world |
| 05 | 05_level_select | 15 slots per world; unbuilt slots say "Soon"; Solo/Online toggle |
| 06 | 06_gameplay_solo, 06b | Swap portrait, "Playing as", "waiting" tag on the idle hero, power ring |
| 07 | 07_gameplay_online_duo | Partner chip with connection bars, emote button (sample partner "Liga") |
| 08 | 08_emote_picker | 8 emotes, ping instructions |
| 09 | 09_pause | Resume, Restart, Hint ("Free in beta" instead of "Ad"), Settings, Quit |
| 10 | 10_stuck_hint_or_skip | After 5 failed tries |
| 11 | 11_results | Stars animate in, time vs par, gems, coins, Replay / Next level |
| 12 | 12_world_unlocked | Shown once, after the results that unlock a world |
| 13 | 13_play_online_hub | Invite (Game Center sheet) or Create room, Join with code, Quick match |
| 14 | 14_join_with_code | Searching state |
| 15 | 15_quick_match_search | Timer, tip, "Play solo while waiting" after 45 s |
| 16 | 16_room_lobby | Both players, heroes, ready, host picks level and swaps heroes, room code + Share |
| 17 | 17_partner_disconnected | 30 s countdown ring |
| 18 | 18_report_player | 4 reasons, don't match again |
| 19 | 19_pro_paywall | Yearly (trial) / Monthly, Restore, Terms, Privacy |
| 20 | 20_welcome_to_pro | |
| 21 | 21_shop_skins | Preview, Flare/Frost tabs, 5 skins each (colour tints of the base hero for now) |
| 22 | 22_shop_packs_and_coins | Storm Peaks pack, 3 coin bundles |
| 23 | 23_daily_challenge | |
| 24 | 24_profile | Stats and 5 achievements |
| 25 | 25_settings | Sound, music, haptics, layout, left-handed, reduced motion, less shake, assist mode, report a bug, request a feature, shake-to-report, restore; a test-build "Act as Pro" switch |
| 26 | 26_button_layout_editor | Drag Jump and Power, size and move-area sliders |
| — | L1-1 … L2-4 | Every level at spawn |

## Known layout issues (fixed in build 2)

- Home: the player chip wrapped "Player" onto two lines.
- Results: the two heroes overlapped the Replay / Next buttons; they are now smaller and further out.

## Questions for you

1. Hero art: the sprites are the static brand PNGs. Can you send run, jump, land, push and death frames
   (or a sprite sheet) for both heroes?
2. Tilesets: World 1 and World 2 tiles (stone, platform edge, ice wall, gate, plate, lever, lift, block).
3. Skins are tinted copies of the base heroes for now. Do you want to draw the 8 skins, or keep tints?
4. Level select shows "Soon" in the 8 empty World 1 slots. Keep that, or hide unbuilt slots?
