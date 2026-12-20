# Flare & Frost — build 0.3.0: round 2 answers and the premium redesign

This build has two parts:

1. **All 14 round-2 issues** are addressed. One fix differs from what you proposed (R2-6, the hazard part), explained below.
2. **The premium "Enchanted Temple" redesign** is built: heroes v2, gem buttons, glass panels, the temple background, the new level look and the 7 key screens. The other 19 screens use the same shared components with their current layout, as the hand-off asked.

## What's in this zip

| Folder | Contents |
| --- | --- |
| `screens/` | Every screen and every level on iPhone 17 Pro, same file names as before (half size; the 7 premium screens are full size in `premium/`) |
| `screens-iphone-se/` | Every screen and every level on iPhone SE (3rd generation) |
| `screens-pro-max/` | Home, gameplay and level 1-1 on the largest iPhone |
| `screens-ipad/` | Home, gameplay and level 1-1 on an iPad |
| `premium/` | The 7 premium screens on iPhone 17 Pro and iPhone SE, named as in your hand-off (`P1-Home.png` …) |
| `recording/level-2-4.mp4` | About a minute of level 2-4 on the iPhone 17 Pro simulator, for the glow and particles. The CI Mac has no GPU and the simulator records only changed frames, so it says nothing about frame rate: that needs a recording on a real phone (TestFlight build 5). |

`02_tutorial_step1_move` is taken 2 seconds into the tutorial (ring visible) and `02b_tutorial_swapped_to_frost` right after the swap.

## Round 2 issues

| ID | Status | What changed |
| --- | --- | --- |
| R2-1 | Fixed | Jump and Power are no longer placed as screen fractions. They are fitted inside the bottom-right button zone (6 x 4 tiles, extended to the screen edge), measured from the real level frame on each device. On iPhone SE they shrink to Jump 83 pt / Power 66 pt; on 17 Pro and larger they stay at full size. A player who drags the buttons in the layout editor keeps their own placement. |
| R2-1 test | Added | Unit test `testControlsNeverCoverAnythingInteractiveOnAnyDevice` converts both control circles to level coordinates on iPhone SE, 17 Pro, 17 Pro Max, iPad 11-inch and iPad Pro 13-inch, right- and left-handed, and fails if either touches a spawn, door, gem, plate, lever or block in any of the 11 levels. Result below. |
| R2-2 | Fixed | Quick match, Shop packs & coins, online Results, the lobby and Pause now fit the screen: when content is taller than the space under the header, it is scaled down as a whole instead of pushing the header out. Every UI screenshot now also checks that the back button, the title and the Results top line are inside the screen; the test fails if not. |
| R2-3 | Fixed | iPhone SE uses 24 pt side margins instead of 56. Settings labels and notes may use 2 lines (never cut) and the list scrolls with a fade. Play online cards on SE keep title + action only; descriptions shortened on all phones. Paywall benefits may wrap to 2 lines. |
| R2-4 | Fixed | On SE the Home heroes are smaller and further left, clear of the buttons. Name chip: stars never wrap; the name shrinks or truncates. |
| R2-5 | Fixed | Banner text follows the active hero ("…to move Frost." after a swap). During tutorial step 1 the stick ring and knob sit at their rest point in the move zone. Every pointer label has an arrow pointing at its control (down for move, Jump and Power, up for Swap). |
| R2-6 | Fixed (one change) | Validator rule added and all levels pass: spawns on one row at least 2 tiles apart; no push block or gate next to a spawn; no hazard next to a spawn **that kills that hero**. Frost may start beside water and Flare beside lava, because they are safe in it; ooze counts for both. Applying "any hazard" literally would have forced bigger redesigns of 1-1, 1-2 and 2-1, where the first lake sits next to the start on purpose. Level changes: 1-1, 1-3 spawns spread; 1-2, 1-7, 2-1 the first pool starts one tile later; 1-4 plate moved one tile right; 1-6 ooze and plate moved one tile right; 2-3 the block starts at the water's edge (1 tile from Frost) and the pool is 4 wide. |
| R2-7 | Fixed | Achievements are a 4 x 2 grid of tiles: icon on top, full name on up to 2 lines, centred. |
| R2-8 | Fixed | The editor draws level 1-1 with the same scale and offsets as gameplay, without hero tags, under a dimmed copy of the gameplay HUD. The toolbar floats just below the HUD. Default buttons appear where they will be in play; the first drag keeps both where they are drawn. |
| R2-9 | Fixed | Ring and fill stay at 45 %; the Jump label and the Power icon are drawn at 85 %. Dynamic 25 % dropped as agreed. |
| R2-10 | Fixed | Daily card: "DAILY CHALLENGE" label, level name, time line. |
| R2-11 | Fixed | Golden Ember is repainted gold (greyed, brightened, then #FFB23F), so the core is light. Lava Knight is a step lighter (#B83A2C) with a light rim. Both are still tinted stand-ins until the final art. |
| R2-12 | Fixed | The level's floor colour and grid continue under the safe-area bars and the HUD. |
| R2-13 | Fixed | The lobby level card shows "Glacier Halls · par 1:30" and the best stars. |
| R2-14 | Fixed | The pause menu is centred in the space below the HUD. |

## R2-1 device test result

All 11 levels clear on every device, both hands:

| Device | Tile | Jump | Power |
| --- | --- | --- | --- |
| iPhone SE | 25 pt | 83 pt | 65 pt |
| iPhone SE, left-handed | 25 pt | 72 pt | 57 pt |
| iPhone 17 Pro | 26 pt | 96 pt | 76 pt |
| iPhone 17 Pro Max | 29 pt | 96 pt | 76 pt |
| iPad 11-inch | 44 pt | 96 pt | 76 pt |
| iPad Pro 13-inch | 52 pt | 96 pt | 76 pt |

Left-handed on SE is smaller because the buttons are mirrored into the 5-column move zone. The UI header check (R2-2) passed on every screen on iPhone 17 Pro and iPhone SE.

## Decisions

- **D1 Fredoka / Baloo 2:** noted, no change.
- **D2 where reports go:** still open, waiting on the Firebase decision. "Block player" stays.
- **Two-phone recording:** thanks for taking it on.

## Premium redesign: what was built

| Part | Notes |
| --- | --- |
| Heroes v2 | Your SVGs rendered to PNG (classic, happy, Lava Knight, Golden Ember, Aurora), each with and without the glow ellipse. Menus use the glow version; in the level the glow is a separate additive sprite that pulses, as you suggested. Neon, Pixel and Ice Queen are still tinted classic art until they are drawn. |
| Shared components | `GemButtonStyle` (fire, ice, gold, glass), `glassPanel()`, `goldTitle()`, `LogoView`, `AmbientParticles` from your starter, plus a temple background (warm left, cold right, arches, icicles, embers and snow), stars from `star-gold.svg`, coins, gems and pedestals. Every existing button, chip, icon button and screen title now draws with them, so the 19 other screens pick up the look. |
| Level look | Stone bricks with a light top edge, cave backdrop with far arches and icicles, gradient lava with a large additive glow, water with caustic lines, sparkling ice bridge, rune doors with gold frames and glow, glowing gems, crates, gold plates, stone platforms with gold trim, an aura and a coloured floor light under each hero, embers (World 1) or snow (World 2). All glows are pre-rendered textures with additive blending; no live blur. Particles stay under 40. |
| P1 Home | Heroes on lit pedestals, glass player chip with the bar, Shop badge dot (shown when a skin is affordable), Pro gold gem, logo, Play with the next level, daily card with time ring and coin reward. |
| P2 World map | Medallions on a path (solid gold between open worlds, dotted beyond), heroes stand on the current world, bottom panel with world stars, chest and Enter. A tap selects a world, a second tap or Enter opens it. |
| P3 Level select | Large glossy tiles (scroll sideways), gold stars, the "Play next" tile glows and pulses, world-stars panel with checkpoint, chest and crown. |
| P4 Gameplay | Glass HUD with dividers, gem icons, chat button and partner chip with avatar. |
| P5 Results | Ribbon title, slow sunburst, big gold stars, confetti in fire, ice and gold, reward cards (coins card in gold), happy heroes on pedestals. |
| P6 Shop: skins | Spotlit preview on a pedestal, cards with rarity borders and labels. Rarity: Common = free, Rare = coins or pack, Epic = glowing skins, Legendary = Pro. |
| P7 Paywall | Gold styling, Golden Ember and Aurora, gold-bordered yearly plan, gold call to action. Benefits stay honest (Storm Peaks "coming soon"). |
| Reduce Motion | Stops embers, snow, pulses, bobbing, the sunburst and confetti (confetti shows its end state). |

### New features (values confirmed by the owner: chest 10 stars = 150 coins, crown = gold avatar frame, XP stays static)

- **World-star chest:** at 10 stars in a world, tap the chest to get **150 coins** (once per world). World 1 has 21 stars and World 2 has 12, so both have a chest.
- **Crown:** all of a world's stars gives a crown; any crown gives a **gold frame** around the player avatar on Home.
- **Player bar:** left static as you asked. Until XP is decided it shows the share of all stars collected.
- **Rarity tiers** and **Aurora as a Pro skin** are in.

### Differences from the boards

- The daily card reward shows **+20** coins (what finishing any level pays today), not +50; there is no separate daily reward yet.
- Sample skins on P6 that do not exist in the game (Toxic Flame) and sample prices were not added.
- World 2 level tiles are blue and World 1 tiles orange; the "More levels coming soon" tile is dashed as designed.
