// Prints where both heroes are every half second: node tools/sim/trace.mjs 5-1 <from s> <to s>
import { readFileSync } from 'node:fs';
import { World, HEROES } from './world.mjs';
import { Brain } from './companion.mjs';
const [id, from, to] = process.argv.slice(2);
const l = JSON.parse(readFileSync(`app/FlareFrost/Resources/Levels/${id}.json`, 'utf8'));
const w = new World(l), bs = HEROES.map((h, i) => new Brain(h, l.companion, 7 + i)); let next = 0;
bs.forEach((b) => b.levelStarted(0));
while (w.time < Number(to ?? 30) && !w.completed) {
  const inp = {}; for (const b of bs) inp[b.buddy] = b.tick(w); w.step(1 / 60, inp);
  const on = w.time >= Number(from ?? 0);
  for (const e of w.events) { for (const b of bs) b.note(e, w.time); if (on && ['lever', 'plate', 'gate', 'died'].includes(e.type)) console.log(w.time.toFixed(2), JSON.stringify(e)); if (e.type === 'died') bs.find((b) => b.buddy === e.hero).revive(w, w.time); }
  if (w.time >= next) { next += 0.5; if (on) console.log(w.time.toFixed(1), ...bs.map((b) => { const t = w.heroTile(b.buddy); return `${b.buddy}(${t.x},${t.y}) ${b.state.id ?? b.state.k} ${b.mode}`; })); }
}
