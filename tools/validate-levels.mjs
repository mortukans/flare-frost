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
  // R5-3: every plate and lever gets its own link colour (6 in the palette), so at most 6 per level.
  const switches = l.objects.filter((o) => o.type === 'pressurePlate' || o.type === 'lever');
  // Tall levels (Storm Peaks): colours repeat further up, so the limit counts for any 8 rows.
  const most = l.height <= 14 ? switches.length : Math.max(...switches.map((a) => switches.filter((b) => b.y >= a.y && b.y < a.y + 8).length));
  const colours = l.height <= 14 ? 6 : 8;
  if (most > colours) err(id, `${most} plates/levers: at most ${colours} (one link colour each)`);
  const known = ['pressurePlate', 'lever', 'gate', 'movingPlatform', 'pushBlock', 'fireGate', 'iceGate', 'fan'];
  for (const o of l.objects) {
    if (!known.includes(o.type)) err(id, `${o.id}: type ${o.type} is not built`);
    for (const k of ['openWhen', 'activeWhile']) for (const ref of o[k] ?? []) {
      const r = l.objects.find((q) => q.id === ref);
      if (r && !['pressurePlate', 'lever'].includes(r.type)) err(id, `${o.id}.${k} -> ${ref} is a ${r.type} (only plates and levers switch things)`);
    }
    if (o.type === 'fan') {
      // (x, y) = bottom-left tile of the updraft, standing on solid ground; it reaches `height` tiles up.
      const w = o.width ?? 1, h = o.height ?? 4;
      for (let i = 0; i < w; i++) {
        if (!solid(t(o.x + i, o.y + 1))) err(id, `${o.id}: no solid fan base under ${o.x + i},${o.y}`);
        for (let j = 0; j < h; j++) if (t(o.x + i, o.y - j) !== '.') err(id, `${o.id}: updraft runs into ${t(o.x + i, o.y - j)} at ${o.x + i},${o.y - j}`);
      }
      if (o.y - h + 1 < 0) err(id, `${o.id}: updraft leaves the top of the level`);
    }
    if (o.type === 'movingPlatform') {
      for (const end of [o.from, o.to]) if (!end || end.x < 0 || end.y < 0 || end.x + (o.width ?? 2) > l.width || end.y >= l.height) err(id, `${o.id}: lift end outside the level`);
    }
  }
  // Designer review round 1 (G1, G3, G8): keep interactive things out of the control zones, the HUD rows
  // and the outer columns.
  const blocked = (x, y) =>
    (y >= l.height - 4 && x <= 4) || (y >= l.height - 4 && x >= l.width - 6) || y <= 1 || x === 0 || x === l.width - 1;
  const check = (what, x, y) => { if (blocked(x, y)) err(id, `${what} at ${x},${y} is under a control, the HUD or the screen edge`); };
  for (const h of ['flare', 'frost']) {
    const s = l.spawns[h], d = l.doors[h];
    if (s) check(`${h} spawn`, s.x, s.y);
    if (d) { check(`${h} door`, d.x, d.y); check(`${h} door`, d.x, d.y + 1); }
  }
  for (const g of l.gems) check(`${g.hero} gem`, g.x, g.y);
  for (const o of l.objects) {
    if (['pressurePlate', 'lever', 'pushBlock'].includes(o.type)) for (let i = 0; i < (o.width ?? 1); i++) check(o.id, o.x + i, o.y);
  }
  // Designer review round 3 (R3-11): no water, lava or ooze under or next to the button zones in the
  // bottom 4 rows, so Jump and Power never hide the edge a hero has to clear (left zone = left-handed).
  for (let y = l.height - 4; y < l.height; y++) for (let x = 0; x < l.width; x++) {
    if ('WLO'.includes(t(x, y)) && (x <= 5 || x >= l.width - 7)) err(id, `${t(x, y)} at ${x},${y} is under or next to a control zone`);
  }
  // Designer review round 2 (R2-6): heroes start apart and with room around them. Spawns on one row are
  // at least 2 tiles apart; no push block or gate in the tiles next to a spawn; no hazard that kills that
  // hero in the tiles next to it or under its neighbours (water and ooze for Flare, lava and ooze for Frost).
  {
    const sf = l.spawns.flare, sr = l.spawns.frost;
    if (sf && sr && Math.abs(sf.y - sr.y) < 2 && Math.abs(sf.x - sr.x) < 2) err(id, 'spawns are less than 2 tiles apart');
    const solidObj = l.objects.filter((o) => ['pushBlock', 'gate', 'elementGate'].includes(o.type));
    const objAt = (x, y) => solidObj.some((o) => x >= o.x && x < o.x + (o.width ?? 1) && y >= o.y && y < o.y + (o.height ?? 1));
    const deadly = { flare: ['W', 'O'], frost: ['L', 'O'] };
    for (const h of ['flare', 'frost']) {
      const s = l.spawns[h]; if (!s) continue;
      for (let dx = -1; dx <= 1; dx++) {
        for (const dy of [-1, 0]) if (objAt(s.x + dx, s.y + dy)) err(id, `${h} spawn touches a block or gate at ${s.x + dx},${s.y + dy}`);
        for (const dy of [0, 1]) if (deadly[h].includes(t(s.x + dx, s.y + dy))) err(id, `${h} spawn is next to ${t(s.x + dx, s.y + dy)} at ${s.x + dx},${s.y + dy}`);
      }
    }
  }
  // Solo companion (LEVEL-FORMAT-companion.md): targets, gems and line keys exist; scripts end at the door.
  if (l.companion) {
    const book = JSON.parse(readFileSync('app/FlareFrost/Resources/companion-lines.json', 'utf8'));
    const hasLine = (k) => { const [h, ...m] = k.split('.'); return Array.isArray(book[h]?.[m.join('.')]); };
    for (const hero of ['flare', 'frost']) {
      const jobs = l.companion[hero] ?? [];
      if (!jobs.length) { err(id, `companion: no script for ${hero}`); continue; }
      const jids = new Set(jobs.map((j) => j.id));
      if (!jobs.some((j) => j.do === 'goToDoor')) err(id, `companion ${hero}: no goToDoor job`);
      for (const j of jobs) {
        if (j.target && !ids.has(j.target)) err(id, `companion ${hero} ${j.id}: no object ${j.target}`);
        if (j.gem != null && !l.gems[j.gem]) err(id, `companion ${hero} ${j.id}: no gem ${j.gem}`);
        if (j.gem != null && l.gems[j.gem].hero !== hero) err(id, `companion ${hero} ${j.id}: gem ${j.gem} is not ${hero}'s`);
        for (const k of [j.say, j.hint]) if (k && !hasLine(k)) err(id, `companion ${hero} ${j.id}: no line ${k}`);
        for (const a of j.when?.after ?? []) if (!jids.has(a)) err(id, `companion ${hero} ${j.id}: after unknown ${a}`);
        if (j.at && (j.at.x < 0 || j.at.x >= l.width || j.at.y < 0 || j.at.y >= l.height)) err(id, `companion ${hero} ${j.id}: at outside the level`);
        if (j.at && t(j.at.x, j.at.y) === '#') err(id, `companion ${hero} ${j.id}: at ${j.at.x},${j.at.y} is inside stone`);
      }
    }
  }
  for (const [i, c] of (l.checkpoints ?? []).entries()) {
    for (const h of ['flare', 'frost']) if (t(c[h].x, c[h].y) !== '.' || !solid(t(c[h].x, c[h].y + 1))) err(id, `checkpoint ${i} ${h} is not on solid ground`);
    if (i && c.row >= l.checkpoints[i - 1].row) err(id, `checkpoint ${i} is not above the one before`);
  }
  if (l.height > 14 && !l.checkpoints?.length) err(id, 'a tall level needs checkpoints');
  if (!l.gems.some((g) => g.hero === 'flare') || !l.gems.some((g) => g.hero === 'frost')) err(id, 'needs gems for both heroes');
  console.log(`✓ ${id} ${l.name} (${l.objects.length} objects, ${l.gems.length} gems)`);
}
if (bad) { console.log(`${bad} problem(s)`); process.exit(1); }
