// Source of the hand-made levels (except 2-4, which is the designer's file). Writes app/FlareFrost/Resources/Levels/<id>.json.
// Run: node tools/make-levels.mjs && node tools/validate-levels.mjs
import { writeFileSync } from 'node:fs';
const D = '.'.repeat(26);
const rep = (s, n) => Array(n).fill(s);
const base = (id, world, worldName, name, par, tiles, rest) => ({
  format: 'flare-frost-level', version: 1, id, world, worldName, name, parSeconds: par, tileSize: 32, width: 26, height: 12, tiles, ...rest,
});
const W1 = 'Ember Ruins', W2 = 'Glacier Halls';
const levels = [
  base('1-1', 1, W1, 'First Steps', 60, [
    ...rep(D, 5),
    '................#.........',
    ...rep('................I.........', 4),
    '#######WWWWW##############', '#######WWWWW##############',
  ], {
    spawns: { flare: { x: 1, y: 9 }, frost: { x: 3, y: 9 } },
    doors: { flare: { x: 20, y: 8 }, frost: { x: 22, y: 8 } },
    gems: [{ hero: 'frost', x: 9, y: 8 }, { hero: 'flare', x: 13, y: 7 }],
    objects: [],
    hints: ['Swap to Frost and use Freeze next to the water. The ice holds for 6 seconds.', 'Swap back to Flare and cross the ice before it melts.', "Flare's heat pulse melts the ice wall. Then walk both heroes to their doors."],
  }),
  base('1-2', 1, W1, 'Lava Lift', 70, [
    ...rep(D, 10),
    '########LLLLLL###WWWWW####', '########LLLLLL###WWWWW####',
  ], {
    spawns: { flare: { x: 1, y: 9 }, frost: { x: 2, y: 9 } },
    doors: { flare: { x: 22, y: 8 }, frost: { x: 24, y: 8 } },
    gems: [{ hero: 'flare', x: 11, y: 10 }, { hero: 'flare', x: 10, y: 6 }, { hero: 'frost', x: 19, y: 8 }, { hero: 'frost', x: 6, y: 7 }],
    objects: [
      { id: 'plate1', type: 'pressurePlate', x: 4, y: 9, width: 2 },
      { id: 'lift1', type: 'movingPlatform', width: 2, from: { x: 10, y: 11 }, to: { x: 10, y: 9 }, speed: 2.0, activeWhile: ['plate1'] },
    ],
    hints: ['Flare stands on the plate. A platform rises out of the lava.', 'Swap to Frost and hop across on the platform.', 'Flare is safe in lava. Then Frost freezes the water so Flare can cross.'],
  }),
  base('1-3', 1, W1, 'Lever Up', 60, [
    ...rep('.....................#....', 7),
    ...rep(D, 3),
    '##LLLLL########WWWWW######', '##LLLLL########WWWWW######',
  ], {
    spawns: { flare: { x: 9, y: 9 }, frost: { x: 11, y: 9 } },
    doors: { flare: { x: 23, y: 8 }, frost: { x: 24, y: 8 } },
    gems: [{ hero: 'flare', x: 4, y: 8 }, { hero: 'flare', x: 4, y: 11 }, { hero: 'frost', x: 17, y: 8 }, { hero: 'frost', x: 13, y: 7 }],
    objects: [
      { id: 'lever1', type: 'lever', x: 0, y: 9 },
      { id: 'gate1', type: 'gate', x: 21, y: 7, height: 3, openWhen: ['lever1'] },
    ],
    hints: ['The lever behind the lava opens the gate. Only Flare can wade through lava.', 'Frost freezes the water so Flare can reach the doors.'],
  }),
  base('1-4', 1, W1, 'Block Party', 75, [
    ...rep('..............#...........', 5),
    '.....#........#...........',
    '.....I........#...........',
    ...rep('.....I....................', 3),
    '################WWWWW#####', '################WWWWW#####',
  ].map((r) => r.padEnd(26, '#')), {
    spawns: { flare: { x: 7, y: 9 }, frost: { x: 9, y: 9 } },
    doors: { flare: { x: 22, y: 8 }, frost: { x: 24, y: 8 } },
    gems: [{ hero: 'flare', x: 3, y: 6 }, { hero: 'flare', x: 12, y: 7 }, { hero: 'frost', x: 18, y: 8 }, { hero: 'frost', x: 1, y: 7 }],
    objects: [
      { id: 'block1', type: 'pushBlock', x: 2, y: 9 },
      { id: 'plate1', type: 'pressurePlate', x: 11, y: 9, width: 2 },
      { id: 'gate1', type: 'gate', x: 14, y: 7, height: 3, openWhen: ['plate1'] },
    ],
    hints: ["Flare melts the ice wall. The block behind it is the key.", 'Push the block onto the plate to keep the gate open.', 'Frost freezes the water for Flare.'],
  }),
  base('1-5', 1, W1, 'Two Lanes', 60, [
    ...rep('............#.............', 3),
    ...rep(D, 3),
    '######################....',
    ...rep(D, 3),
    '##########################', '##########################',
  ], {
    spawns: { flare: { x: 1, y: 9 }, frost: { x: 1, y: 5 } },
    doors: { flare: { x: 24, y: 8 }, frost: { x: 19, y: 4 } },
    gems: [{ hero: 'flare', x: 4, y: 8 }, { hero: 'flare', x: 20, y: 8 }, { hero: 'frost', x: 3, y: 4 }, { hero: 'frost', x: 16, y: 4 }],
    objects: [
      { id: 'plateB', type: 'pressurePlate', x: 5, y: 5, width: 2 },
      { id: 'gateA', type: 'gate', x: 8, y: 7, height: 3, openWhen: ['plateB'] },
      { id: 'plateA', type: 'pressurePlate', x: 16, y: 9, width: 2 },
      { id: 'gateB', type: 'gate', x: 12, y: 3, height: 3, openWhen: ['plateA'] },
    ],
    hints: ["Frost stands on the plate upstairs. It opens Flare's gate.", 'Flare stands on the plate downstairs. It opens Frost\'s gate.'],
  }),
  base('1-6', 1, W1, 'Going Up', 90, [
    ...rep(D, 6),
    ...rep('.................#########', 4),
    '#########OO###############', '#########OO###############',
  ], {
    spawns: { flare: { x: 4, y: 9 }, frost: { x: 2, y: 9 } },
    doors: { flare: { x: 20, y: 4 }, frost: { x: 22, y: 4 } },
    gems: [{ hero: 'flare', x: 16, y: 3 }, { hero: 'flare', x: 10, y: 7 }, { hero: 'frost', x: 12, y: 3 }, { hero: 'frost', x: 7, y: 7 }],
    objects: [
      { id: 'plate1', type: 'pressurePlate', x: 6, y: 9, width: 2 },
      { id: 'lift1', type: 'movingPlatform', width: 2, from: { x: 15, y: 9 }, to: { x: 15, y: 6 }, speed: 2.0, activeWhile: ['plate1'] },
      { id: 'plate2', type: 'pressurePlate', x: 24, y: 5, width: 1 },
      { id: 'lift2', type: 'movingPlatform', width: 2, from: { x: 12, y: 9 }, to: { x: 12, y: 6 }, speed: 2.0, activeWhile: ['plate2'] },
    ],
    hints: ['Frost holds the first plate. Flare rides the right lift to the top.', 'Before Flare steps on the top plate, park Frost on the left lift.', 'Flare on the top plate lifts Frost up. Jump across to the ledge.'],
  }),
  base('1-7', 1, W1, 'Ooze Ferry', 90, [
    ...rep(D, 8),
    ...rep('.....#....................', 2),
    '#######OOOOOOOOOOOO#######', '#######OOOOOOOOOOOO#######',
  ], {
    spawns: { flare: { x: 3, y: 9 }, frost: { x: 4, y: 9 } },
    doors: { flare: { x: 24, y: 8 }, frost: { x: 25, y: 8 } },
    gems: [{ hero: 'flare', x: 0, y: 8 }, { hero: 'flare', x: 21, y: 7 }, { hero: 'frost', x: 5, y: 6 }, { hero: 'frost', x: 20, y: 6 }],
    objects: [
      { id: 'plateL', type: 'pressurePlate', x: 0, y: 9, width: 2 },
      { id: 'ferry1', type: 'movingPlatform', width: 2, from: { x: 7, y: 9 }, to: { x: 17, y: 9 }, speed: 2.5, activeWhile: ['plateL'] },
      { id: 'plateR', type: 'pressurePlate', x: 22, y: 9, width: 2 },
      { id: 'ferry2', type: 'movingPlatform', width: 2, from: { x: 7, y: 7 }, to: { x: 17, y: 7 }, speed: 2.5, activeWhile: ['plateR'] },
    ],
    hints: ['Frost holds the left plate. Flare rides the low ferry across.', 'Before Flare steps on the right plate, put Frost on the high ferry (jump from the pillar).', 'Flare on the right plate carries Frost over.'],
  }),
  base('2-1', 2, W2, 'Thin Ice', 60, [
    ...rep('...............#..........', 4),
    ...rep('...............I..........', 6),
    '####WWWWWWWW######WWWW####', '####WWWWWWWW######WWWW####',
  ], {
    spawns: { flare: { x: 1, y: 9 }, frost: { x: 2, y: 9 } },
    doors: { flare: { x: 23, y: 8 }, frost: { x: 24, y: 8 } },
    gems: [{ hero: 'frost', x: 7, y: 8 }, { hero: 'frost', x: 19, y: 8 }, { hero: 'flare', x: 13, y: 7 }, { hero: 'flare', x: 22, y: 6 }],
    objects: [],
    hints: ['Frost freezes the first lake for Flare.', 'Flare melts the tall ice wall.', 'Freeze the second lake too.'],
  }),
  base('2-2', 2, W2, 'Melt Down', 90, [
    ...rep('......................#...', 3),
    ...rep(D, 3),
    '##########III###WWWWW#####',
    '#########.....############',
    '#########.....############',
    '#########.#...############',
    '###########LL#############', '###########LL#############',
  ], {
    spawns: { flare: { x: 1, y: 5 }, frost: { x: 3, y: 5 } },
    doors: { flare: { x: 23, y: 4 }, frost: { x: 25, y: 4 } },
    gems: [{ hero: 'flare', x: 12, y: 8 }, { hero: 'flare', x: 18, y: 3 }, { hero: 'frost', x: 18, y: 4 }, { hero: 'frost', x: 5, y: 3 }],
    objects: [
      { id: 'lever1', type: 'lever', x: 13, y: 9 },
      { id: 'gate1', type: 'gate', x: 22, y: 3, height: 3, openWhen: ['lever1'] },
    ],
    hints: ['Flare melts the ice floor and drops into the cellar.', 'Wade through the lava to the lever, then climb out from the stone step.', 'Frost freezes the pool so Flare can reach the doors.'],
  }),
  base('2-3', 2, W2, 'Bridge Builder', 75, [
    ...rep('....................#..#..', 7),
    ...rep('.......................I..', 3),
    '########WWWWWW############', '########WWWWWW############',
  ], {
    spawns: { flare: { x: 1, y: 9 }, frost: { x: 2, y: 9 } },
    doors: { flare: { x: 21, y: 8 }, frost: { x: 24, y: 8 } },
    gems: [{ hero: 'flare', x: 11, y: 7 }, { hero: 'flare', x: 22, y: 6 }, { hero: 'frost', x: 10, y: 8 }, { hero: 'frost', x: 16, y: 6 }],
    objects: [
      { id: 'block1', type: 'pushBlock', x: 5, y: 9 },
      { id: 'plate1', type: 'pressurePlate', x: 15, y: 9, width: 2 },
      { id: 'gate1', type: 'gate', x: 20, y: 7, height: 3, openWhen: ['plate1'] },
    ],
    hints: ['Push the block to the edge of the water first.', 'Freeze the water, then push the block across onto the plate before the ice melts.', "Flare melts the ice in front of Frost's door."],
  }),
];
for (const l of levels) writeFileSync(`app/FlareFrost/Resources/Levels/${l.id}.json`, JSON.stringify(l, null, 1) + '\n');
console.log('wrote', levels.map((l) => l.id).join(' '));
