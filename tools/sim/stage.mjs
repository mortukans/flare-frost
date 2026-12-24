// Times single stages of the tall-level library: node tools/sim/stage.mjs
import { climb } from '../levels/stages.mjs';
import * as S from '../levels/stages.mjs';
import { duoRun } from './run.mjs';
export function tryStages(name, stages, show = false) {
  const l = { ...climb({ id: '5-0', name, parSeconds: 60, hints: [], stages }), tileSize: 32 };
  l.width = 26; l.height = l.tiles.length;
  if (show) console.log(l.tiles.join('\n'));
  const t0 = Date.now(), r = duoRun(l, 1, 200);
  console.log(`${r.ok ? '✓' : '✗'} ${name}: ${r.time.toFixed(1)} s, gems ${r.gems}/${r.gemTotal} (${Date.now() - t0} ms)`);
  if (!r.ok) { console.log(r.jobs, r.state); r.problems.slice(0, 2).forEach((p) => console.log(p.slice(0, 700))); }
  return r;
}
if (process.argv[1]?.endsWith('stage.mjs')) {
  const G = [{ x: 10, plate: 19 }, { x: 13, plate: 9 }, { x: 16, plate: 20, lever: 14 }, { x: 20, plate: 11 }];
  const all = { runner: () => S.runner({ low: 'flare', gates: G }), overseer: () => S.overseer({ low: 'frost', gates: [{ x: 9, plate: 18 }, { x: 12, plate: 9 }, { x: 15, plate: 17 }, { x: 18, plate: 11 }] }),
    frozenRoad: () => S.frozenRoad(), meltdown: () => S.meltdown(), lavaFerry: () => S.lavaFerry(), cargo: () => S.cargo(),
    relay: () => S.relay({ low: 'flare' }), relay2: () => S.relay({ low: 'frost' }), wind: () => S.windTower({ first: 'flare' }), wind2: () => S.windTower({ first: 'frost' }) };
  for (const n of process.argv.slice(2).length ? process.argv.slice(2) : Object.keys(all)) tryStages(n, [all[n]()]);
}
