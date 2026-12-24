// Writes app/FlareFrost/Resources/Levels/<id>.json from the per-world sources in tools/levels/w<n>.mjs.
// Run: node tools/make-levels.mjs [world numbers...] && node tools/validate-levels.mjs && node tools/sim/run.mjs
// With world numbers, only those worlds are written (several designers can work at once).
import { writeFileSync, readdirSync, unlinkSync } from 'node:fs';
import w1 from './levels/w1.mjs';
import w2 from './levels/w2.mjs';
import w3 from './levels/w3.mjs';
import w4 from './levels/w4.mjs';
import w5 from './levels/w5.mjs';

const dir = 'app/FlareFrost/Resources/Levels';
const worlds = [[1, 'Ember Ruins', w1], [2, 'Glacier Halls', w2], [3, 'Steam Works', w3], [4, 'Neon Depths', w4], [5, 'Storm Peaks', w5]];
const only = process.argv.slice(2).map(Number);
const written = new Set();
for (const [world, worldName, levels] of worlds) {
  if (only.length && !only.includes(world)) continue;
  for (const src of levels) {
    const { id, name, parSeconds, tiles, spawns, doors, gems, objects, hints, companion, checkpoints } = src;
    if (!id.startsWith(`${world}-`)) throw new Error(`${id} is in the world ${world} file`);
    const l = { format: 'flare-frost-level', version: companion ? 2 : 1, id, world, worldName, name, parSeconds, tileSize: 32,
      width: tiles[0].length, height: tiles.length, tiles, spawns, doors, gems, objects: objects ?? [], hints: hints ?? [] };
    if (checkpoints) l.checkpoints = checkpoints;
    if (companion) l.companion = { version: 1, ...companion };
    writeFileSync(`${dir}/${id}.json`, JSON.stringify(l, null, 1) + '\n');
    written.add(`${id}.json`);
  }
}
for (const f of readdirSync(dir)) if (f.endsWith('.json') && !written.has(f) && (!only.length || only.includes(Number(f.split('-')[0])))) { unlinkSync(`${dir}/${f}`); console.log('removed', f); }
console.log(`wrote ${written.size} levels`);
