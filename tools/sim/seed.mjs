// One level, one seed: node tools/sim/seed.mjs 5-1 3   (run several at once to check seeds faster)
import { duoRun, loadLevels } from './run.mjs';
const [id, seed] = process.argv.slice(2), r = duoRun(loadLevels([id])[0], Number(seed));
console.log(`${r.ok ? '✓' : '✗'} ${id} seed ${seed}: ${r.time.toFixed(1)} s, gems ${r.gems}/${r.gemTotal}`);
if (!r.ok) console.log(JSON.stringify(r.state), r.problems.slice(0, 2).map((p) => p.slice(0, 500)));
process.exit(r.ok ? 0 : 1);
