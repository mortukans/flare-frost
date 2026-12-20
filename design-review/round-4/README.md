# Flare & Frost: review round 4 (build 0.4.0)

This zip answers your round-3 reply (R3-1 to R3-13) and holds the first solo buddy prototype (companion phase 1).

## What's in this zip

| Folder | What |
|---|---|
| `screens/` | Every screen on iPhone 17 Pro (landscape) |
| `screens-iphone-se/` | Every screen and all 11 levels on iPhone SE |
| `screens-pro-max/` | Home, gameplay and level 1-1 on iPhone 17 Pro Max |
| `screens-ipad-11/`, `screens-ipad-13/` | Home, worlds, levels, gameplay, results, shop, daily, settings: landscape, no black bars |
| `buddy/` | Gameplay with the buddy in 1-1, 1-3 and 2-4 (both hero choices), HUD chip, Settings > Solo play, level select chip |

## Round 3: status

| ID | Status | What changed |
|---|---|---|
| R3-1 Daily + Pause on SE | Fixed | Daily uses the 24 pt SE margin, short date ("Sun, Dec 20"), chips and leaderboard header shrink to fit; Pause on SE is 280 pt wide with 20 pt spacing. A new UI check walks every visible button and label on each screen and fails if any is outside the screen (inset 2 pt). Result: every screen and level on iPhone 17 Pro and iPhone SE passes (e.g. Daily 14 elements, Pause 23, Quick match 7, all inside). |
| R3-2 iPad | Fixed | Captures are landscape. Menus, HUD and buttons are scaled 1.3× on iPad; heroes on Home 1.25×. Bricks fill the space below the level floor. |
| R3-3 World map | Fixed | Medallions sit on a winding path (up/down), labels get their own width and two lines; locked worlds keep their icon dimmed with a small lock badge. |
| R3-4 Level select | Fixed | The row is no longer clipped: tiles and the "Play next" glow run to the screen edge. |
| R3-5 Quick match | Fixed | The ring is smaller on SE and the tip is hidden there; Cancel sits outside the scaled block. |
| R3-6 Lighting | Fixed | Backdrop runs warm (left) to cold (right) with darker top and bottom; lava glow 6 tiles tall; water caustics; embers and snow across the whole level. |
| R3-7 Aura | Fixed | Soft radial glow sprite, no outline. |
| R3-8 Tutorial labels | Fixed | Labels are measured and kept 8 pt from the edges; Power's label sits left of Power with an arrow, Jump's sits above Jump. |
| R3-9 Button editor on SE | Fixed | On SE the toolbar drops the title (shown 3 s over the level instead) and uses shorter sliders. |
| R3-10 Home on 17 Pro | Fixed | Heroes stand on the pedestals; Awards moved clear of Flare's flame. |
| R3-11 Controls over hazards | Fixed | Water in 1-4 and 2-1 moved away from the control zones. The level validator now rejects water/lava/ooze in the bottom 4 rows of the outer 6–7 columns, and the control test adds hazard tiles (±1) to the things the buttons must not cover. Result: all 11 levels clear on 5 devices × both hands, hazards included. |
| R3-12 Text on SE | Fixed | "Free with\nPro" on two lines on SE; the online HUD on SE shows only the level id. |
| R3-13 Jump near the corner | Fixed | Jump and Power keep 16 pt from the side edge and 8 pt from the bottom on every device. |

### One number below your target

With the 16 pt edge pad, left-handed controls on iPhone SE leave Power at **52 pt** (Jump 80 pt). Every other device/hand gives Power ≥ 56 pt. 52 pt is above Apple's 44 pt minimum; we'd rather keep the edge pad. Say if you want a different trade.

Control sizes per device (right-handed, Jump / Power): iPhone SE 80 / 63 (left-handed 65 / 52), iPhone 17 Pro 95 / 75, 17 Pro Max 96 / 76, iPad 11-inch 124 / 98 (left-handed 121 / 96), iPad Pro 13-inch 124 / 98.

## Chest and crown values

`chestStars = 10`, `chestCoins = 150` now live in `config.json` (read through one `tunable()` call), so they can move to Remote Config without code changes. There is no Remote Config backend yet; it comes with analytics.

## Solo buddy: phase 1

You pick Flare or Frost; the game plays the other hero.

**Built**
- **Nav graph** per hero: standable tiles; walk, fall and jump moves found by simulating the real physics (4 jump hold times × 2 start delays × up to 5 columns each way); lethal tiles removed; frozen water only while ≥ 2.5 s of ice is left; gates, lifts and blocks as solids. Rebuilt in the background when the world changes.
- **Steering** feeds the same input path as the player (same run, jump and power code).
- **Follow** 2–3 tiles behind, facing the player. **Catch-up poof** at 9 tiles or 3 s without a path, never onto lethal tiles, never onto ice that will thaw, never onto the player's tile.
- **Job runner** (`when` / `until` / `after`, 0.25–0.45 s reaction delay), actions `usePower`, `holdPlate`, `pullLever`, `waitAt`, `goTo`, `goToDoor`, `collectGem` (+ `pushBlock`).
- **Scripts** for 1-1, 1-3 and 2-4, both hero choices.
- **Buddy death** = poof back next to the player, no restart. A jump that killed the buddy is never tried again in that attempt.
- **Lines** from your `companion-lines.json` with the cooldowns from the spec (8 s any line, 300 s same line, 20 s reactions) and three chatter levels.
- **Stuck nudges** (60 s, then 45 s, or 3 deaths; max 3): the buddy walks to the job's hint spot, points, gold ring on the hint point.
- **HUD buddy chip** with the 4 badge states; tap = poke.
- **Settings > Solo play:** Buddy / Swap, which hero you play, chatter (Quiet / Normal / Lots). **Level select chip** "You: Flare · Buddy: Frost ⇄".
- Levels without a script (8 of 11) stay in Swap mode for now. The tutorial stays in Swap mode.

**2-4 script changes:** your script was written for the older coordinates. We moved it to the current spawns (5 / 7), plate at col 19 and water at cols 9–13, added the lift ride on the way back (the original stopped at the lever), and put `goToDoor` before the last `waitAt` so the buddy never blocks the exit.

**Tests (run in the real simulation):** scripts parse and point at real objects and standable tiles; the graph never contains a lethal tile; Frost freezes the lake in 1-1, Flare crosses the ice and melts the wall in 1-1, Flare pulls the lever in 1-3, Frost freezes the water from the wall in 2-4, Flare holds the plate in 2-4, the buddy poofs back when left far behind, line cooldowns hold. All with zero buddy deaths. Graph size: 20–37 tiles and 103–254 moves per level and hero.

**Known issue in these screenshots (build 6):** on level select the new hero chip squeezes the header, so the chip and "Online" end in "…". Fixed in code after the build: the Solo/Online switch keeps its full size and the chip drops "· Buddy: Frost" when there is no room. It ships in the next build.

**Not in phase 1 yet:** C1 Choose hero screen, C6/C7 buddy on Results and Pause, the high-five, idle fun, reactions beyond start / poof / oops / player death, blip sounds, golden-run tests, analytics, Remote Config.

### Your open questions

1. **Do heroes collide?** No, never did. Nothing to turn off.
2. **Jobs that need simultaneous movement:** none in the 11 levels. The closest is 2-4 (one hero holds the plate while the other rides the lift); `holdPlate` + `until: objectAt` covers it. 1-6 (two plates, one gate) works the same way.
3. **Estimates:** phase 2 (feel and fun) 1–2 days, phase 3 (stuck help, mostly built) half a day, phase 4 (C1–C8 screens, 8 more levels × 2 scripts, golden runs) 2–3 days.

## What we need from you

- The **real-device recording** of 1-1, 1-3 and 2-4 with each hero choice (phase 1 check) has to come from a phone: Martins will record it on TestFlight build 6 (0.4.0).
- The **60 fps recording of 2-4** and the **two-phone online recording** are also with Martins.
- **D2** (where Block reports go) is still open on our side.
