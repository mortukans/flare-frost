// Stage library for tall levels (Storm Peaks). A tall level is a stack of stages, bottom to top; heroes climb from one to
// the next at alternating sides. Every stage is written with its entry on the LEFT and its exit on the RIGHT and is
// mirrored when needed. `climb()` stacks them and joins the buddy scripts.
//
// Stage rows (h = 8): 0-2 upper lane, 3 upper floor, 4-6 lower lane, 7 lower floor. Heroes stand on row 2 or 6.
// Both arrive on the lower floor (x 3). Frame: a step at x 5 leads up to the upper lane, colour bars at x 7 keep each hero
// in its own lane, a step at x 22 leads the lower hero up to the exit area (upper lane, x 21-24).
// Scripts are lists in the order things happen: every job waits for the one before (`strict`: `until` only counts
// once the job has started).
const W = 26;
const other = (h) => (h === 'flare' ? 'frost' : 'flare');
const nameOf = (h) => (h === 'flare' ? 'Flare' : 'Frost');
const line = { flare: { plate: 'flare.plateMine', lever: 'flare.lever', power: 'flare.offerMelt', hp: 'flare.hint.plate', hl: 'flare.hint.lever', hw: 'flare.hint.generic', wait: 'flare.hint.generic' },
  frost: { plate: 'frost.waitLift', lever: 'frost.lever', power: 'frost.offerFreeze', hp: 'frost.hint.plate', hl: 'frost.hint.lever', hw: 'frost.hint.freeze', wait: 'frost.hint.generic' } };

// ---- job helpers (x, y are stage-local) ----
export const inside = (x0, x1, y0, y1) => ({ playerIn: { x0, x1, y0, y1 } });
const hold = (h, target, x, y, until) => ({ do: 'holdPlate', target, at: { x, y }, until, say: line[h].plate, hint: line[h].hp, hintPoint: { x, y } });
const wait = (h, x, y, until) => ({ do: 'waitAt', at: { x, y }, face: 'right', until, hint: line[h].wait, hintPoint: { x, y } });
const pull = (h, target, x, y, face = 'right') => ({ do: 'pullLever', target, at: { x, y }, face, until: { objectOn: target }, say: line[h].lever, hint: line[h].hl, hintPoint: { x, y } });
const power = (h, x, y, until, face = 'right') => ({ do: 'usePower', at: { x, y }, face, until, say: line[h].power, hint: line[h].hw, hintPoint: { x, y } });
const gem = (i) => ({ do: 'collectGem', gem: i, until: { gemCollected: i }, optional: true });

// ---- frame ----
const LOW = [4, 6], UP = [0, 2];
function frame(h = 8) {
  const g = Array.from({ length: h }, () => Array(W).fill('.'));
  const floor = (y) => { for (let x = 0; x < W; x++) g[y][x] = '#'; };
  floor(3); floor(7);
  for (const r of g) { r[0] = '#'; r[W - 1] = '#'; }
  g[6][5] = '#'; g[3][5] = '.'; g[6][22] = '#'; g[3][22] = '.';
  return g;
}
const bars = (hero, x, y, height = 3) => ({ id: `bars_${hero}_${y}`, type: hero === 'flare' ? 'fireGate' : 'iceGate', x, y, height });
const plate = (id, x, y) => ({ id, type: 'pressurePlate', x, y, width: 1 });
const lever = (id, x, y) => ({ id, type: 'lever', x, y });
const gate = (id, x, y, openWhen, height = 3) => ({ id, type: 'gate', x, y, height, openWhen });
const upDone = inside(21, 24, 0, 2);     // the other hero is in the exit area
const pastLow = (x) => inside(x, 24, 0, 6), pastUp = (x) => inside(x, 24, 0, 2);

/// One hero runs between plates in the lower lane; each opens the next gate for the other hero above. The plates are out of order.
/// gates: [{ x, plate: x, lever?: x }] in the order the upper hero meets them. A lever must be on as well: walking through it again turns it off.
export function runner({ low, gates, gems = [] }) {
  const up = other(low), objects = [bars(low, 7, 4), bars(up, 7, 0)], jl = [], ju = [];
  let lev = null;
  gates.forEach((g, i) => {
    const ids = [`p${i}`];
    objects.push(plate(`p${i}`, g.plate, 6));
    if (g.lever != null) { lev = `l${i}`; objects.push(lever(lev, g.lever, 6)); ids.push(lev); jl.push(pull(low, lev, g.lever - 1, 6)); }
    objects.push(gate(`g${i}`, g.x, 0, ids));
    jl.push(hold(low, `p${i}`, g.plate, 6, pastUp(g.x + 1)));
    ju.push(wait(up, g.x - 1, 2, { objectOn: `g${i}` }));
    for (const m of gems.filter((q) => q.after === i && q.hero === low)) jl.push(gem(m.index));
    for (const m of gems.filter((q) => q.after === i && q.hero === up)) ju.push(gem(m.index));
  });
  return { hint: `${nameOf(low)} runs between the plates below, one for each of ${nameOf(up)}'s gates. Match the stripe colours: the order is mixed up.${gates.some((g) => g.lever != null) ? ' One gate needs a lever too. Touch it once, then jump over it.' : ''}`, tiles: frame(), objects, gems: gems.map((m) => ({ index: m.index, hero: m.hero, x: m.x, y: m.hero === low ? 5 : 1 })), [low]: jl, [up]: ju };
}

/// The same the other way up: the runner is in the upper lane, the gated hero below. The lower hero's last plate opens the way out for the runner.
export function overseer({ low, gates, gems = [] }) {
  const up = other(low), objects = [bars(low, 7, 4), bars(up, 7, 0)], jl = [], ju = [];
  gates.forEach((g, i) => {
    const ids = [`p${i}`];
    objects.push(plate(`p${i}`, g.plate, 2));
    if (g.lever != null) { objects.push(lever(`l${i}`, g.lever, 2)); ids.push(`l${i}`); ju.push(pull(up, `l${i}`, g.lever - 1, 2)); }
    objects.push(gate(`g${i}`, g.x, 4, ids));
    ju.push(hold(up, `p${i}`, g.plate, 2, pastLow(g.x + 1)));
    jl.push(wait(low, g.x - 1, 6, { objectOn: `g${i}` }));
    for (const m of gems.filter((q) => q.after === i && q.hero === low)) jl.push(gem(m.index));
    for (const m of gems.filter((q) => q.after === i && q.hero === up)) ju.push(gem(m.index));
  });
  objects.push(plate('out', 20, 6), gate('gout', 20, 0, ['out']));
  jl.push(hold(low, 'out', 20, 6, upDone));
  ju.push(wait(up, 19, 2, { objectOn: 'gout' }));
  return { hint: `${nameOf(up)} opens the gates from above. The plates are out of order, so match the stripe colours and stay on each plate until ${nameOf(low)} is through.${gates.some((g) => g.lever != null) ? ' One gate needs a lever too. Touch it once, then jump over it.' : ''}`, tiles: frame(), objects, gems: gems.map((m) => ({ index: m.index, hero: m.hero, x: m.x, y: m.hero === low ? 5 : 1 })), [low]: jl, [up]: ju };
}

/// Flare crosses pools below; Frost freezes them from above while standing on the plate that opens the next gate. Flare's plates let Frost move on.
export function frozenRoad({ gems = [] } = {}) {
  const t = frame(9);                                                 // row 8 = basin under the pools
  for (let x = 1; x < W - 1; x++) t[8][x] = '.';
  for (const [a, b] of [[9, 11], [15, 17]]) { for (let x = a; x <= b; x++) t[7][x] = 'W'; for (let x = a - 1; x <= b + 1; x++) t[8][x] = '#'; }
  const objects = [bars('flare', 7, 4), bars('frost', 7, 0),
    plate('a1', 11, 2), gate('g1', 12, 4, ['a1']), plate('b1', 14, 6), gate('u1', 13, 0, ['b1']),
    plate('a2', 17, 2), gate('g2', 18, 4, ['a2']), plate('b2', 20, 6), gate('u2', 19, 0, ['b2'])];
  const flare = [wait('flare', 8, 6, { objectOn: 'g1' }), hold('flare', 'b1', 14, 6, { objectOn: 'a2' }), wait('flare', 14, 6, { event: 'waterFrozen' }), hold('flare', 'b2', 20, 6, upDone)];
  const frost = [power('frost', 11, 2, pastLow(13)), power('frost', 17, 2, pastLow(19)), wait('frost', 18, 2, { objectOn: 'u2' })];
  frost.splice(1, 0, wait('frost', 12, 2, { objectOn: 'u1' }));
  for (const m of gems) (m.hero === 'flare' ? flare : frost).splice(m.at, 0, gem(m.index));
  return { hint: 'Frost freezes each pool from the plate above it, which also opens the gate behind the pool. Flare crosses, then stands on the next plate to let Frost move on.', tiles: t, basin: true, objects, gems: gems.map((m) => ({ index: m.index, hero: m.hero, x: m.x, y: m.hero === 'flare' ? 5 : 1 })), flare, frost };
}

/// Frost rides a lift over lava while Flare stands on its plate. On the far side Frost's lever opens Flare's lane, but Frost walks over
/// it again on the way out, so the order matters.
export function lavaFerry({ gems = [], speed = 2 } = {}) {
  const t = frame(9);
  for (let x = 1; x < W - 1; x++) t[8][x] = '.';
  for (let x = 9; x <= 17; x++) t[7][x] = 'L';
  for (let x = 8; x <= 18; x++) t[8][x] = '#';
  const objects = [bars('frost', 7, 4), bars('flare', 7, 0),
    plate('go', 9, 2), { id: 'ferry', type: 'movingPlatform', width: 2, from: { x: 9, y: 7 }, to: { x: 16, y: 7 }, speed, activeWhile: ['go'] },
    lever('open', 20, 6), gate('u1', 12, 0, ['open']), plate('out', 18, 6), gate('u2', 19, 0, ['out', 'open'])];
  const flare = [wait('flare', 8, 2, inside(9, 10, 6, 6)), hold('flare', 'go', 9, 2, pastLow(18)), wait('flare', 11, 2, { objectOn: 'u1' }), wait('flare', 18, 2, { objectOn: 'u2' })];
  const frost = [wait('frost', 9, 6, { objectAt: { id: 'ferry', end: 'to' } }), pull('frost', 'open', 19, 6), hold('frost', 'out', 18, 6, upDone)];
  for (const m of gems) (m.hero === 'flare' ? flare : frost).splice(m.at, 0, gem(m.index));
  return { hint: 'Frost steps on the lift first, then Flare stands on the plate that moves it. Across the lava, Frost pulls the lever once and goes back to the plate so Flare can pass.', tiles: t, basin: true, objects, gems: gems.map((m) => ({ index: m.index, hero: m.hero, x: m.x, y: m.hero === 'frost' ? 5 : 1 })), flare, frost };
}

/// Flare pushes a block over the ice onto a plate; it opens Frost's lane for good. Frost has to keep the pool frozen from above.
export function cargo({ gems = [] } = {}) {
  const t = frame(9);
  for (let x = 1; x < W - 1; x++) t[8][x] = '.';
  for (let x = 10; x <= 13; x++) t[7][x] = 'W';
  for (let x = 9; x <= 14; x++) t[8][x] = '#';
  const objects = [bars('flare', 7, 4), bars('frost', 7, 0), { id: 'block', type: 'pushBlock', x: 8, y: 6 },
    plate('slab', 16, 6), gate('u1', 14, 0, ['slab']), plate('a', 18, 2), gate('g1', 17, 4, ['a']), plate('out', 20, 6), gate('u2', 20, 0, ['out'])];
  const flare = [wait('flare', 6, 6, { event: 'waterFrozen' }), { do: 'pushBlock', at: { x: 7, y: 6 }, face: 'right', until: { objectOn: 'slab' }, say: 'flare.pushBlock', hint: 'flare.hint.plate', hintPoint: { x: 16, y: 6 } },
    wait('flare', 15, 6, { objectOn: 'g1' }), hold('flare', 'out', 20, 6, upDone)];
  const frost = [power('frost', 11, 2, { objectOn: 'slab' }), wait('frost', 13, 2, { objectOn: 'u1' }), hold('frost', 'a', 18, 2, pastLow(18)), wait('frost', 19, 2, { objectOn: 'u2' })];
  for (const m of gems) (m.hero === 'flare' ? flare : frost).splice(m.at, 0, gem(m.index));
  return { hint: 'Frost keeps the pool frozen from above while Flare pushes the block over it, onto the plate. Then they open the last gates for each other.', tiles: t, basin: true, objects, gems: gems.map((m) => ({ index: m.index, hero: m.hero, x: m.x, y: m.hero === 'flare' ? 5 : 1 })), flare, frost };
}

/// Both heroes open the way for each other in turn: neither can take two steps alone.
export function relay({ low, gems = [] }) {
  const up = other(low);
  const objects = [bars(low, 7, 4), bars(up, 7, 0),
    plate('a0', 11, 2), gate('g0', 9, 4, ['a0']), plate('b0', 10, 6), gate('u0', 12, 0, ['b0']),
    plate('a1', 13, 2), gate('g1', 14, 4, ['a1']), plate('b1', 15, 6), gate('u1', 17, 0, ['b1']),
    plate('a2', 18, 2), gate('g2', 19, 4, ['a2'])];
  const jl = [wait(low, 8, 6, { objectOn: 'g0' }), hold(low, 'b0', 10, 6, pastUp(13)), wait(low, 13, 6, { objectOn: 'g1' }), hold(low, 'b1', 15, 6, pastUp(18)), wait(low, 18, 6, { objectOn: 'g2' }), wait(low, 21, 6, { seconds: 0 })];
  const ju = [hold(up, 'a0', 11, 2, pastLow(10)), wait(up, 11, 2, { objectOn: 'u0' }), hold(up, 'a1', 13, 2, pastLow(15)), wait(up, 16, 2, { objectOn: 'u1' }), hold(up, 'a2', 18, 2, pastLow(20))];
  for (const m of gems) (m.hero === low ? jl : ju).splice(m.at, 0, gem(m.index));
  return { hint: `${nameOf(low)} and ${nameOf(up)} open the way for each other, one gate at a time. Stay on your plate until the other is through.`, tiles: frame(), objects, gems: gems.map((m) => ({ index: m.index, hero: m.hero, x: m.x, y: m.hero === low ? 5 : 1 })), [low]: jl, [up]: ju };
}

/// Ice walls block Frost below; Flare melts them from above, but Frost's plates open the way to each wall.
export function meltdown({ walls = [11, 17], gems = [] } = {}) {
  const t = frame();
  for (const x of walls) for (const y of [4, 5, 6]) t[y][x] = 'I';
  const objects = [bars('frost', 7, 4), bars('flare', 7, 0)], flare = [], frost = [];
  walls.forEach((x, i) => {
    const px = i === 0 ? 9 : walls[i - 1] + 2;
    objects.push(plate(`p${i}`, px, 6), gate(`u${i}`, x - 2, 0, [`p${i}`]));
    frost.push(hold('frost', `p${i}`, px, 6, pastUp(x - 1)));
    flare.push(wait('flare', x - 3, 2, { objectOn: `u${i}` }));
    flare.push(power('flare', x, 2, { event: 'iceMelted' }));
  });
  objects.push(plate('out', 20, 6), gate('gout', 20, 0, ['out']));
  frost.push(hold('frost', 'out', 20, 6, upDone));
  flare.push(wait('flare', 19, 2, { objectOn: 'gout' }));
  for (const m of gems) (m.hero === 'flare' ? flare : frost).splice(m.at, 0, gem(m.index));
  return { hint: 'Frost stands on the plate below to let Flare walk up to the ice wall. Flare melts it through the floor, and Frost moves on to the next plate.', tiles: t, objects, gems: gems.map((m) => ({ index: m.index, hero: m.hero, x: m.x, y: m.hero === 'frost' ? 5 : 1 })), flare, frost };
}

/// Updrafts: `first` rides up on the far side while the other holds the plate; then runs all the way back above to start the
/// other hero's updraft. The last gate needs one hero to wait for the other.
export function windTower({ first, gems = [] }) {
  const second = other(first), t = frame();
  t[6][5] = '.'; t[3][5] = '#'; t[6][22] = '.'; t[3][22] = '#';     // no steps here: updrafts only
  t[3][20] = '.'; t[3][13] = '.';
  const objects = [plate('p1', 7, 6), { id: 'fan1', type: 'fan', x: 20, y: 6, width: 1, height: 5, activeWhile: ['p1'] }, bars(first, 17, 4),
    plate('p2', 5, 2), { id: 'fan2', type: 'fan', x: 13, y: 6, width: 1, height: 5, activeWhile: ['p2'] }];
  const j1 = [wait(first, 19, 6, { objectOn: 'p1' }), hold(first, 'p2', 5, 2, inside(1, 24, 0, 2))];
  const j2 = [hold(second, 'p1', 7, 6, inside(1, 24, 0, 2)), wait(second, 12, 6, { objectOn: 'p2' })];
  for (const m of gems) (m.hero === first ? j1 : j2).splice(m.at, 0, gem(m.index));
  return { hint: `${nameOf(second)} holds the plate at the far end while ${nameOf(first)} jumps into the updraft. Then ${nameOf(first)} runs back above to start the other updraft.`, tiles: t, objects, gems: gems.map((m) => ({ index: m.index, hero: m.hero, x: m.x, y: m.y })), [first]: j1, [second]: j2 };
}

// ---- stacking ----
const mx = (x, w = 1) => W - x - w;
const flipDir = (d) => (d === 'left' ? 'right' : d === 'right' ? 'left' : d);
function mirrorCond(c) {
  if (!c) return c; const o = { ...c };
  if (o.playerIn) o.playerIn = { ...o.playerIn, x0: mx(c.playerIn.x1), x1: mx(c.playerIn.x0) };
  return o;
}
export function climb({ id, name, parSeconds, stages }) {
  // Bottom: a flat start, exit right. Top: the summit with both doors.
  const base = { tiles: Array.from({ length: 4 }, (_, y) => (y === 3 ? '#'.repeat(W) : `#${'.'.repeat(W - 2)}#`)).map((r) => r.split('')), objects: [], gems: [], flare: [], frost: [], flat: true };
  const topRows = ['..........................', '..........................', '..........................', '..........................', '..........................', '##########################'];
  const top = { tiles: topRows.map((r) => r.split('')), objects: [], gems: [], flare: [], frost: [], top: true };
  const all = [base, ...stages, top];
  const total = all.reduce((n, s) => n + s.tiles.length, 0);
  const tiles = Array.from({ length: total }, () => null), objects = [], gems = [], jobs = { flare: [], frost: [] }, checkpoints = [], hints = [];
  let bottom = total, flip = false, prevExitCol = null, spawns, doors;
  all.forEach((s, n) => {
    const h = s.tiles.length, y0 = bottom - h, X = (x, w = 1) => (flip ? mx(x, w) : x), pre = n === 0 || s.top ? `s${n}` : `s${n}`;
    const g = s.tiles.map((r) => r.slice());
    if (n > 0) for (const y of s.basin ? [7, 8] : [h - 1]) { g[y][1] = '.'; g[y][2] = '.'; }        // way in from below
    if (!s.top) {                                                                                      // way out: steps under the next hole
      g[2][24] = '#';
      if (all[n + 1].basin) { g[1][24] = '#'; g[2][23] = '#'; }
    }
    g.forEach((r, y) => { tiles[y0 + y] = (flip ? r.slice().reverse() : r).join(''); });
    const P = (p, w = 1) => ({ x: X(p.x, w), y: p.y + y0 });
    const nm = (q) => (q == null ? q : `${pre}_${q}`);
    for (const o of s.objects) {
      const w = o.width ?? 1, q = { ...o, id: nm(o.id) };
      if (o.x != null) Object.assign(q, P(o, w));
      if (o.from) { q.from = P(o.from, w); q.to = P(o.to, w); }
      for (const k of ['openWhen', 'activeWhile']) if (o[k]) q[k] = o[k].map(nm);
      objects.push(q);
    }
    for (const m of s.gems) gems[m.index] = { hero: m.hero, x: X(m.x), y: m.y + y0 };
    const cond = (c0) => { const c = flip ? mirrorCond(c0) : { ...c0 };
      if (c.playerIn) c.playerIn = { ...c.playerIn, y0: c.playerIn.y0 + y0, y1: c.playerIn.y1 + y0 };
      if (c.objectOn) c.objectOn = nm(c.objectOn);
      if (c.objectAt) c.objectAt = { ...c.objectAt, id: nm(c.objectAt.id) };
      return c; };
    const floorY = s.top ? 4 : s.flat ? 2 : 6;
    for (const hero of ['flare', 'frost']) {
      const list = [];
      if (n > 0 && !s.top) list.push(wait(hero, hero === 'flare' ? 4 : 3, floorY, inside(0, 25, 0, floorY)));    // both are here
      list.push(...s[hero]);
      list.forEach((j, i) => {
        const o = { ...j, id: `${pre}_${hero === 'flare' ? 'fl' : 'fr'}${i}`, strict: true };
        if (o.target) o.target = nm(o.target);
        if (o.at) o.at = P(o.at); if (o.hintPoint) o.hintPoint = P(o.hintPoint);
        if (o.face && flip) o.face = flipDir(o.face);
        o.until = cond(o.until);
        const prev = jobs[hero].at(-1);
        if (prev) o.when = { after: [prev.id] };
        jobs[hero].push(o);
      });
    }
    if (s.hint) hints.push(s.hint);
    if (n > 0 && !s.top) checkpoints.push({ row: y0 + floorY, flare: P({ x: 4, y: floorY }), frost: P({ x: 3, y: floorY }) });
    if (s.flat) spawns = { flare: P({ x: 8, y: 2 }), frost: P({ x: 6, y: 2 }) };
    if (s.top) doors = { flare: P({ x: 12, y: 3 }), frost: P({ x: 15, y: 3 }) };
    bottom = y0; flip = !flip;
  });
  for (const hero of ['flare', 'frost']) jobs[hero].push({ id: hero === 'flare' ? 'flDoor' : 'frDoor', do: 'goToDoor', ...(jobs[hero].length ? { when: { after: [jobs[hero].at(-1).id] } } : {}), until: { atDoor: true } });
  // The buddy takes the first job in the list that is ready: newest first.
  return { id, name, parSeconds, tiles, spawns, doors, gems, objects, hints, checkpoints, companion: { flare: jobs.flare.reverse(), frost: jobs.frost.reverse() } };
}
