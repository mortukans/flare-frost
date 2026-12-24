// Plays levels with both heroes driven by their buddy scripts ("duo run"). A level passes when both heroes
// reach their doors with no death and no teleport. Usage:
//   node tools/sim/run.mjs                 all levels, seeds 1-3
//   node tools/sim/run.mjs 3-4 3-5 -v      some levels, print trails on failure
//   node tools/sim/run.mjs --seeds 6       more seeds
import { readdirSync, readFileSync } from 'node:fs';
import { World, Physics, HEROES } from './world.mjs';
import { Brain } from './companion.mjs';

const dir = 'app/FlareFrost/Resources/Levels';
const order = (id) => { const [a, b] = id.split('-').map(Number); return a * 100 + b; };

export function duoRun(level, seed = 1, maxSeconds = null) {
  const w = new World(level);
  const brains = HEROES.map((h, i) => new Brain(h, level.companion, seed * 7 + i));
  brains.forEach((b) => b.levelStarted(0));
  const limit = maxSeconds ?? Math.max(90, level.parSeconds * 3);
  const problems = [];
  let started = 0, lastJob = 0;                                    // no new job for 40 s: stuck, stop early
  while (w.time < limit && !w.completed && w.time - lastJob < 40) {
    const n = brains[0].log.length + brains[1].log.length; if (n !== started) { started = n; lastJob = w.time; }
    const inputs = {};
    for (const b of brains) inputs[b.buddy] = b.tick(w);
    w.step(Physics.fixedStep, inputs);
    for (const e of w.events) {
      for (const b of brains) b.note(e, w.time);
      if (e.type === 'died') { const b = brains.find((q) => q.buddy === e.hero); b.revive(w, w.time); }
    }
  }
  for (const b of brains) {
    if (b.deathNotes.length) problems.push(...b.deathNotes.map((n) => `${b.buddy}: ${n}`));
  }
  const gems = w.gems.filter((g) => g.collected).length;
  return { missed: w.gems.map((g, i) => (g.collected ? null : i)).filter((i) => i != null), ok: w.completed && problems.length === 0, completed: w.completed, time: w.time, problems, gems, gemTotal: w.gems.length,
    jobs: Object.fromEntries(brains.map((b) => [b.buddy, b.log])), state: Object.fromEntries(brains.map((b) => [b.buddy, `${JSON.stringify(b.state)} ${b.mode} at ${JSON.stringify(w.heroTile(b.buddy))}`])) };
}

export function loadLevels(ids) {
  return readdirSync(dir).filter((f) => f.endsWith('.json')).map((f) => JSON.parse(readFileSync(`${dir}/${f}`, 'utf8')))
    .filter((l) => !ids.length || ids.includes(l.id)).sort((a, b) => order(a.id) - order(b.id));
}

if (import.meta.url === `file:///${process.argv[1].replace(/\\/g, '/')}` || process.argv[1]?.endsWith('run.mjs')) {
  const args = process.argv.slice(2);
  const verbose = args.includes('-v');
  const si = args.indexOf('--seeds'); const seeds = si >= 0 ? Number(args[si + 1]) : 3;
  const ids = args.filter((a, i) => !a.startsWith('-') && !(si >= 0 && i === si + 1));
  let bad = 0;
  for (const l of loadLevels(ids)) {
    if (!l.companion) { console.log(`- ${l.id} ${l.name}: no companion scripts`); bad++; continue; }
    const res = [];
    for (let s = 1; s <= seeds; s++) res.push(duoRun(l, s));
    const ok = res.every((r) => r.ok);
    if (!ok) bad++;
    const times = res.map((r) => (r.completed ? r.time.toFixed(1) : 'X')).join('/');
    console.log(`${ok ? '✓' : '✗'} ${l.id} ${l.name.padEnd(18)} par ${String(l.parSeconds).padStart(3)}  time ${times}  gems ${res[0].gems}/${res[0].gemTotal}${res[0].missed.length ? ` (missed ${res[0].missed})` : ''}`);
    if (!ok) {
      const r = res.find((q) => !q.ok);
      console.log(`    seed ${res.indexOf(r) + 1}: completed=${r.completed} jobs=${JSON.stringify(r.jobs)}`);
      console.log(`    end: ${JSON.stringify(r.state)}`);
      for (const p of r.problems.slice(0, verbose ? 20 : 3)) console.log(`    ${verbose ? p : p.slice(0, 300)}`);
    }
  }
  console.log(bad ? `${bad} level(s) failing` : 'all levels pass');
  process.exit(bad ? 1 : 0);
}
