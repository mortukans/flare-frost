# Flare & Frost: review round 5 (TestFlight builds 9 and 10)

This round grows the game from 11 to **54 levels**, gives **every level a solo buddy**, and adds a new mechanic, the **updraft fan** (World 3). Everything in this zip is from the real app (GitHub's iOS simulator), not mockups.

## What's in this zip

| Folder | What |
|---|---|
| `video/autoplay-all-worlds.mp4` (9½ min) | Both heroes played by buddy brains through 9 levels across all 4 worlds (1-1, 1-8, 1-15, 2-4, 2-11, 3-2, 3-9, 4-6, 4-12), each to the Results screen. Shows the fans, World 3/4 colours, lifts, gates, freeze/heat, gem pickups and the full flow. |
| `video/level-2-4.mp4` | About 15 s of 2-4 driven by the controls (same as round 4, for comparison). |
| `levels/` | All 54 levels on iPhone SE (`L1-1_level.png` … `L4-12_level.png`) |
| `screens/` | Every screen on iPhone 17 Pro (landscape) |
| `screens-iphone-se/` | Every screen on iPhone SE |
| `screens-pro-max/`, `screens-ipad-*` | Home, gameplay, level 1-1 and key screens on the largest iPhone and iPads |

The videos come from the simulator: they show art, motion and flow, but **not real frame rate**. The frame-rate check still needs a recording from a phone.

## What changed since round 4

**54 levels in four worlds, each harder than the last**

| World | Levels | Teaches |
|---|---|---|
| 1 Ember Ruins | 15 (8 new) | Hazards, plates, levers, gems, lifts; ends with fire/ice gates |
| 2 Glacier Halls | 15 (11 new) | Freeze timing, refreezing, melting walls, blocks pushed over ice |
| 3 Steam Works | 12 (new) | **Updraft fans**: jump in, ride up, steer off; fans switched by plates and levers |
| 4 Neon Depths | 12 (new) | Ooze and every mechanic combined; the last levels are 8–10 step puzzles |

- Worlds open at **30 / 60 / 90 stars** (out of 162).
- Each level has one planned co-op solution. Every level is checked automatically: two bots play both heroes from start to door with all gems, no deaths, on every CI run.
- Some old levels changed: 1-4 is now a block drop (Flare melts the shelf under the block), 1-6 plate and spawns moved, 2-2 lever moved, 2-4 plate moved and a staircase added on the right. Several gems moved.

**Updraft fan (new object, World 3+)**
- It lifts only heroes in the air: walk over it and nothing happens, jump into it and you rise.
- **Redrawn after the owner's iPhone test (build 9).** In build 8 the fan was a faint dark pillar and players couldn't see why the heroes floated. Now: a brass housing on the floor, a warm light column, bright chevrons rising through it, and a small lamp (green on, red off). When a fan is off the column fades and the chevrons stop. See 3-2 in the video at about 5:45 and `levels/L3-*.png`.
- **This is still our art, not yours.** We'd like your fan design: housing, airflow, on/off states, and how it reads against World 3's warm brass background.

**Push blocks no longer soft-lock a level (build 9)**
- From the same iPhone test: in 4-11 the block fell into the water trench and the level could never be finished. Now a block that sinks into water, lava or ooze disappears in a puff of dust and reappears at its start. Levels that sink a block on purpose (1-9, 1-15, 2-6, 4-2) keep that.
- Needs a sound and maybe a better effect than the dust puff.

**Ads (build 10, not in these screenshots)**
- Free players: a full-screen ad when leaving the results screen, at most every 3rd level and 4 minutes apart (never in the tutorial, never online, never for Pro). Rewarded ads the player chooses: hint and skip ("Stuck?" screen and pause menu, badge "Watch ad") and a new **"Watch ad: double coins"** text button under the results cards. No banners.
- The screenshots in this zip were taken before the ads went in, so the new button and badges are not shown. Please design the "double coins" button and the "Watch ad" badge style.

**Buddy on every level**
- Solo play now always has the buddy (no more swap mode except the tutorial). Both hero choices work on all 54 levels.
- Buddy fixes: finishes jumps mid-air, pushes blocks, full-height gem hops, rides lifts without stepping off, waits between jobs instead of wandering, re-plans much faster (no freeze on fan levels).

**World 3 and 4 look**
- New background tints: Steam Works warm brass/rust, Neon Depths deep violet. Text on world map and level select updated. These reuse World 1/2 tiles; **World 3/4 need their own tile sets and backdrops** from you.

**Test build switches** (TestFlight only, Settings > Test build only): *Max out everything* (all worlds and levels open, Pro, coins, skins) and *Unlock all levels*. Not shown in the App Store build.

## What we'd like from you

1. **Fan art**: housing, airflow, on/off, and a sound idea. Also the block-reset effect.
2. **World 3 Steam Works and World 4 Neon Depths**: tile set, backdrop, door and gate variants, world-map medallions.
3. **World map with 4 open worlds**: check the path and labels now that all four can be open at once.
4. **Level difficulty**: from the levels folder, flag any that look unreadable at a glance (too dense, unclear what's a hazard) — especially World 4.
5. Anything in the video that looks wrong: animation, effects, results flow.
6. **Ad touch points**: the "Watch ad: double coins" button on results and the "Watch ad" badge on Hint/Skip.

## Still waiting on our side

- More real-device recordings (60 fps 2-4, two-phone online). The owner's first iPhone recording came in this round and drove the two fixes above.
- The owner's view on difficulty: in the iPhone test, World 3 levels took 11–14 s each, so they may be too easy.
- D2 (where Block reports go).
