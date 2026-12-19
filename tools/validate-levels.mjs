// Structural checks for every level file (run locally and in CI). Solvability is checked by playing.
import { readdirSync, readFileSync } from 'node:fs';
const dir = 'app/FlareFrost/Resources/Levels';
let bad = 0;
const err = (id, m) => { bad++; console.log(`✗ ${id}: ${m}`); };
for (const f of readdirSync(dir).filter((f) => f.endsWith('.json')).sort()) {
  const l = JSON.parse(readFileSync(`${dir}/${f}`, 'utf8'));
  const id = l.id;
  if (l.tiles.length !== l.height) err(id, `rows ${l.tiles.length} != height ${l.height}`);
  l.tiles.forEach((r, y) => { if (r.length !== l.width) err(id, `row ${y} length ${r.length}`); if (/[^.#WLOI]/.test(r)) err(id, `row ${y} bad char`); });
  const t = (x, y) => (y < 0 || y >= l.height || x < 0 || x >= l.width ? '#' : l.tiles[y][x]);
  const solid = (c) => c === '#' || c === 'I';
  for (const h of ['flare', 'frost']) {
    const s = l.spawns[h]; if (!s) { err(id, `no spawn ${h}`); continue; }
    if (t(s.x, s.y) !== '.') err(id, `${h} spawn on ${t(s.x, s.y)}`);
    if (!solid(t(s.x, s.y + 1))) err(id, `${h} spawn not on solid ground`);
    const d = l.doors[h]; if (!d) { err(id, `no door ${h}`); continue; }
    if (t(d.x, d.y) !== '.' || t(d.x, d.y + 1) !== '.') err(id, `${h} door not on empty tiles`);
    if (!solid(t(d.x, d.y + 2))) err(id, `${h} door not standing on solid ground`);
  }
  for (const g of l.gems) if (!['.', 'W', 'L'].includes(t(g.x, g.y))) err(id, `gem at ${g.x},${g.y} inside ${t(g.x, g.y)}`);
  const ids = new Set();
  for (const o of l.objects) { if (ids.has(o.id)) err(id, `duplicate id ${o.id}`); ids.add(o.id); }
  for (const o of l.objects) for (const k of ['openWhen', 'activeWhile', 'opens']) for (const ref of o[k] ?? []) if (!ids.has(ref)) err(id, `${o.id}.${k} -> missing ${ref}`);
  if (!l.gems.some((g) => g.hero === 'flare') || !l.gems.some((g) => g.hero === 'frost')) err(id, 'needs gems for both heroes');
  console.log(`✓ ${id} ${l.name} (${l.objects.length} objects, ${l.gems.length} gems)`);
}
if (bad) { console.log(`${bad} problem(s)`); process.exit(1); }
