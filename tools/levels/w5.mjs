// World 5, Storm Peaks: tall mountains built from connected stages (see stages.mjs). The camera follows the player,
// and every stage entrance is a checkpoint.
import { climb, runner, overseer, frozenRoad, lavaFerry, cargo, relay, meltdown, windTower } from './stages.mjs';

export default [
  climb({
    id: '5-1', name: 'First Ascent', parSeconds: 240,
    stages: [
      relay({ low: 'flare' }),
      runner({ low: 'frost', gates: [{ x: 10, plate: 18 }, { x: 13, plate: 9 }, { x: 16, plate: 20 }, { x: 19, plate: 11 }],
        gems: [{ index: 0, hero: 'flare', x: 11, after: 1 }] }),
      frozenRoad(),
      windTower({ first: 'flare' }),
      overseer({ low: 'flare', gates: [{ x: 9, plate: 18 }, { x: 12, plate: 9 }, { x: 15, plate: 17 }, { x: 18, plate: 11 }],
        gems: [{ index: 2, hero: 'frost', x: 14, after: 1 }] }),
      meltdown(),
      lavaFerry({ gems: [{ index: 1, hero: 'flare', x: 15, at: 3 }, { index: 3, hero: 'frost', x: 19, at: 2 }] }),
    ],
  }),
  climb({
    id: '5-2', name: 'Thin Air', parSeconds: 255,
    stages: [
      windTower({ first: 'frost' }),
      cargo({ gems: [{ index: 0, hero: 'flare', x: 15, at: 2 }] }),
      runner({ low: 'flare', gates: [{ x: 9, plate: 19 }, { x: 12, plate: 10 }, { x: 15, plate: 20, lever: 14 }, { x: 18, plate: 9 }, { x: 20, plate: 17 }] }),
      lavaFerry({ gems: [{ index: 2, hero: 'frost', x: 19, at: 2 }] }),
      relay({ low: 'frost' }),
      overseer({ low: 'frost', gates: [{ x: 9, plate: 18 }, { x: 12, plate: 8 }, { x: 15, plate: 17, lever: 13 }, { x: 18, plate: 10 }],
        gems: [{ index: 1, hero: 'flare', x: 15, after: 2 }, { index: 3, hero: 'frost', x: 10, after: 1 }] }),
      frozenRoad(),
    ],
  }),
  climb({
    id: '5-3', name: 'Eye of the Storm', parSeconds: 290,
    stages: [
      meltdown(),
      overseer({ low: 'flare', gates: [{ x: 9, plate: 18 }, { x: 11, plate: 8 }, { x: 13, plate: 16 }, { x: 16, plate: 9 }, { x: 18, plate: 14, lever: 12 }],
        gems: [{ index: 0, hero: 'flare', x: 14, after: 2 }] }),
      windTower({ first: 'flare' }),
      cargo(),
      runner({ low: 'frost', gates: [{ x: 9, plate: 20 }, { x: 11, plate: 9 }, { x: 14, plate: 18 }, { x: 17, plate: 10 }, { x: 20, plate: 19, lever: 14 }],
        gems: [{ index: 2, hero: 'frost', x: 12, after: 3 }, { index: 1, hero: 'flare', x: 15, after: 2 }] }),
      lavaFerry(),
      runner({ low: 'flare', gates: [{ x: 9, plate: 19 }, { x: 12, plate: 9 }, { x: 15, plate: 20, lever: 14 }, { x: 18, plate: 11 }] }),
      relay({ low: 'frost', gems: [{ index: 3, hero: 'frost', x: 12, at: 2 }] }),
    ],
  }),
];
