# Flare & Frost — level sources

Each world is one file: `w1.mjs` (Ember Ruins), `w2.mjs` (Glacier Halls), `w3.mjs` (Steam Works), `w4.mjs` (Neon Depths).
Each exports an array of level objects. `node tools/make-levels.mjs` writes `app/FlareFrost/Resources/Levels/<id>.json`.

Check every change with all three, from the repo root:

```
node tools/make-levels.mjs 3        # writes the JSON files of world 3 (no number = all worlds)
node tools/validate-levels.mjs      # layout rules (must print no ✗)
node tools/sim/run.mjs 3-1 3-2      # plays the levels with two bots (must print ✓); -v prints more; --seeds 6
node tools/sim/show.mjs 3-1         # prints a level as text with objects marked
```

`tools/sim/` is a JavaScript copy of the game's simulation (`GameWorld.swift`) and buddy (`Companion.swift`).
CI replays every level the same way in Swift, so a level that passes here should pass there.

## Level object

```js
{
  id: '3-4', name: 'Short Name', parSeconds: 75,
  tiles: [ 12 strings of 26 characters ],          // row 0 = top
  spawns: { flare: {x, y}, frost: {x, y} },       // the tile the hero stands in
  doors:  { flare: {x, y}, frost: {x, y} },       // top tile of a 2-tall door; the door stands on row y+2
  gems: [ { hero: 'flare', x, y }, ... ],         // 2 per hero (4 total); index in this array = gem number
  objects: [ ... ],
  hints: [ 'One to three short sentences that describe THE solution, in order.' ],
  companion: { flare: [jobs], frost: [jobs] },     // see "Buddy scripts"
}
```

Coordinates: `x` from the left (0-25), `y` from the top (0-11). "Standing in (x, y)" means the hero's body is in tile
(x, y) and tile (x, y+1) below it is solid (or a lift/block/frozen water).

### Tiles
- `.` empty, `#` stone, `I` ice wall (solid; Flare's heat pulse melts it for good, flood-filling connected `I`)
- `W` water: kills Flare, Frost swims in it (slower, can jump out). Frost's Freeze turns its surface row to solid ice for 6 s.
- `L` lava: kills Frost, Flare swims in it.
- `O` ooze: kills both.

### Objects
- `{ id, type: 'pressurePlate', x, y, width }` — on the floor of tile (x, y). Pressed while a hero or a push block is on it.
- `{ id, type: 'lever', x, y }` — toggles each time a hero newly touches it (walking through it twice turns it back off).
- `{ id, type: 'gate', x, y, height, openWhen: [ids] }` — solid column from (x, y) down `height` tiles; open while ALL ids are
  active (plates pressed / levers on). Only plates and levers can be in `openWhen` / `activeWhile`.
- `{ id, type: 'movingPlatform', width, from: {x,y}, to: {x,y}, speed, activeWhile: [ids] }` — a lift `width` tiles wide whose
  top is the top of tile row y. It moves toward `to` while all ids are active (or always, if `activeWhile` is empty) and
  back toward `from` otherwise. It does not loop. Speed in tiles/second (2 is normal). A hero stands on it at row y-1.
  Lifts carry heroes and blocks.
- `{ id, type: 'pushBlock', x, y }` — 1 tile, falls, pushed by a hero walking into it on the ground, presses plates.
- `{ id, type: 'fireGate', x, y, height }` — red barrier: only Flare passes (solid for Frost and blocks).
- `{ id, type: 'iceGate', x, y, height }` — blue barrier: only Frost passes.
- `{ id, type: 'fan', x, y, width, height, activeWhile: [ids] }` — updraft (World 3 onwards). (x, y) is the bottom-left tile
  of the updraft, which must stand on solid ground; it reaches `height` tiles up and must be empty tiles. A hero who is in the
  air inside it is lifted (up to 260 pt/s); standing in it does nothing, so heroes **jump into it** and ride to the top,
  then steer off sideways. Always on if `activeWhile` is empty.

### Powers and movement
- Run 190 pt/s (6 tiles/s). Full jump: about 3.4 tiles high (a ledge 3 tiles up is reachable), about 4 tiles across on flat
  ground. Short taps give lower jumps. Coyote time and jump buffer are forgiving.
- Frost: Freeze (cooldown 1 s) — freezes water surface tiles within 3 columns of Frost and from 1 row above Frost's feet to
  5 rows below, spreading along the connected surface up to 12 tiles each way. Ice lasts 6 s, is solid for everyone,
  and blocks can be pushed across it. A tile with a hero in it does not freeze.
- Flare: Heat pulse (cooldown 1 s) — melts ice walls within 2 tiles of Flare's middle and unfreezes frozen water within 3.
- Heroes do not collide with each other. Both must stand at their own door to finish.

### Layout rules (checked by validate-levels)
- The level is always 26 × 12. Keep spawns, doors, plates, levers, blocks and gems out of: the top 2 rows (HUD), columns 0
  and 25, the bottom-left 5 × 4 tiles and the bottom-right 6 × 4 tiles (touch controls).
- No `W`, `L`, `O` in the bottom 4 rows at x ≤ 5 or x ≥ 19.
- Spawns at least 2 tiles apart; nothing deadly or solid right next to a spawn.
- 2 gems per hero. Each hero can only collect their own gems. Gems are optional for finishing but give a star.

## Buddy scripts (`companion`)

In solo play the player controls one hero and the game plays the other with these scripts: `companion.flare` is used
when Flare is the buddy, `companion.frost` when Frost is. **Every level has ONE planned solution**: Flare's script is
Flare's half of it and Frost's script is Frost's half, and the hints describe the same plan. Then the duo check (both
heroes run by their scripts at once) proves the level can be solved, and a human who follows the hints always has a
buddy who does the other half.

A job:
```js
{ id: 'fl2', do: 'holdPlate', target: 'plate1', at: {x, y}, face: 'right',
  when: { after: ['fl1'], playerNear: {x, y, r} }, until: { playerPast: { x: 20 } },
  say: 'flare.plateMine', hint: 'flare.hint.plate', hintPoint: {x, y}, optional: true }
```
- `do`: `goTo`, `waitAt` (stand at `at`), `holdPlate` (stand on `at` or on the plate `target`), `pullLever` (walk to `at`,
  then step toward `face` until lever `target` is on), `pushBlock` (from `at`, keep walking toward `face`), `usePower`
  (stand at `at` facing `face`, use the power every 1.5 s until `until`), `collectGem` (`gem` index; stands under it and
  hops; give up after 6 s), `goToDoor` (last job; the buddy stays there).
- The brain takes the **first** job in list order that is not done, whose `after` jobs are all done and whose `when` is
  true. A job is done when `until` becomes true (checked every frame, also before the job starts, except `event`).
- Conditions (all given parts must hold; "player" = the OTHER hero):
  `after: [ids]`, `playerNear: {x, y, r}` (other hero's tile within r on both axes), `playerPast: {x, dir}` (other hero's
  x ≥ x, or ≤ x with `dir: 'left'`), `playerDirection: 'left'|'right'`, `event: 'waterFrozen'|'iceMelted'|'leverPulled'|
  'platePressed'|'gem'` (in `until`: happened since the job started), `objectOn: id` (plate pressed / lever on / gate open),
  `objectAt: {id, end: 'from'|'to'}` (lift arrived), `gemCollected: n`, `atDoor: true`, `seconds: n` (since start).
- Prefer conditions on world state (`objectOn`, `objectAt`, `event`) over positions. Positions are fine for "wait until
  the other hero has crossed" (`playerPast`). Give `holdPlate` an `until` that releases the plate only once the other
  hero no longer needs it.
- Without a job, the buddy follows the other hero. A buddy that has no path for 3 s, or is following and more than
  9 tiles away, teleports next to the other hero — the duo check counts that as a failure, so scripts must keep both
  heroes busy until each is at its door.
- `say` / `hint` keys must exist in `app/FlareFrost/Resources/companion-lines.json` (validate checks). Useful ones:
  flare: `waitFreeze`, `offerMelt`, `lever`, `plateMine`, `pushBlock`, `hint.generic`, `hint.lever`, `hint.lift`,
  `hint.plate`, `hint.playerFreeze`; frost: `offerFreeze`, `offerFreezeBack`, `waitLift`, `lever`, `pushBlock`,
  `hint.generic`, `hint.freeze`, `hint.lever`, `hint.lift`, `hint.plate`.
- Add a `collectGem` job (with `optional: true`) for each of the hero's gems at a sensible moment; the duo check should
  collect all 4 gems (it prints `gems n/4`).

## Par time
`parSeconds` = the duo time (printed by run.mjs) × 3 + 20, rounded up to 5, at least 45. A human is much slower than the bots.

## Difficulty
Levels within a world get harder: more steps, more objects that depend on each other, tighter (but fair) timing with ice,
order that matters (a wrong move means restarting), longer routes. No luck, no pixel-perfect jumps: if the bots need
several tries (seeds) or it only passes on some seeds, make it fairer.

## Tall levels (Storm Peaks, `w5.mjs`)

Built by `climb()` from the stage library in `stages.mjs`: a stack of stages, mirrored left and right in turn. 26 columns wide,
any height; 12 rows are on screen and the camera follows the player. Each stage entrance is a checkpoint (a death or "Back to
checkpoint" returns there with everything as it was) and has its own hint. Jobs are `strict`: they run in order, and `until` only
counts once the job has started. Up to 8 switches in any 8 rows. Solo only: too big for one online snapshot message.

Bot time targets (owner, 2026-12-24): World 1 about 10 s, World 2 30 s, World 3 60 s, World 4 90 s; Storm Peaks above that.
`node tools/sim/stage.mjs [stage]` times one stage, `node tools/sim/trace.mjs 5-1 30 60` shows what the bots do,
`node tools/sim/seed.mjs 5-1 3` plays one seed (run several at once). Par here is about bot time x 2.5.
