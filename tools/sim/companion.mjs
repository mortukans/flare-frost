// JavaScript copy of app/FlareFrost/Game/Companion.swift (nav graph + brain, no lines). Keep in step with Swift.
import { Physics, Fan, HERO_W, HERO_H, R, maxX, maxY, midX, inset, off, hits, isSolidTile, kills, other } from './world.mjs';

export const Tuning = {
  followMinTiles: 2, followMaxTiles: 3, reactionDelay: [0.25, 0.45], replanInterval: 0.25, catchUpDistanceTiles: 9, noPathSeconds: 3,
  frozenWaterMinSecondsLeft: 2.5, stuckSeconds: 60, stuckDeaths: 3, hintLevel2Delay: 45, maxNudgesPerAttempt: 3, usePowerRetry: 1.5, maxGemDetour: 12,
};

// SplitMix64, as CompanionRNG in Swift.
export class RNG {
  constructor(seed) { this.s = BigInt.asUintN(64, BigInt(seed)); }
  next() {
    this.s = BigInt.asUintN(64, this.s + 0x9E3779B97F4A7C15n);
    let z = this.s;
    z = BigInt.asUintN(64, (z ^ (z >> 30n)) * 0xBF58476D1CE4E5B9n);
    z = BigInt.asUintN(64, (z ^ (z >> 27n)) * 0x94D049BB133111EBn);
    return z ^ (z >> 31n);
  }
  double(lo, hi) { return lo + (hi - lo) * (Number(this.next() >> 11n) * 2 ** -53); }
}

export function navSnapshot(w, hero) {
  // Tall levels: only the rows around the buddy are planned (re-made when it has climbed on).
  const tall = w.rows > 14, base = tall ? Math.floor(w.heroTile(hero).y / 4) * 4 : 0;
  const lo = tall ? base - 10 : 0, hi = tall ? base + 11 : w.rows - 1;
  const top = (w.rows - (lo - 4)) * w.ts, bottom = (w.rows - 1 - (hi + 4)) * w.ts;
  const near = (q) => !tall || (q.y < top && q.y + q.h > bottom);
  const ice = new Set();
  for (let r = 0; r < w.rows; r++) for (let c = 0; c < w.cols; c++) if (w.tile(c, r) === 'W' && w.frozenTimeLeft(c, r) >= Tuning.frozenWaterMinSecondsLeft) ice.add(w.key(c, r));
  const solids = [];
  for (const g of w.gates) if (g.amount < 0.9 && near(g.rect)) solids.push(g.rect);
  for (const e of w.elementGates) if (e.allows !== hero && near(e.rect)) solids.push(e.rect);
  for (const b of w.blocks) if (near(w.blockRect(b))) solids.push(w.blockRect(b));
  for (const p of w.platforms) if (near(w.platRect(p))) solids.push(w.platRect(p));
  const fans = w.fans.filter((f) => w.fanOn(f)).map((f) => f.rect);
  const avoid = new Set();
  for (const l of w.levers) if (l.on) avoid.add(w.key(w.col(midX(l.rect)), w.row(l.rect.y + l.rect.h / 2)));
  const grid = w.tiles.map((r) => r.slice());
  let sig = `${[...ice].sort((a, b) => a - b)}|${w.gates.map((g) => g.amount < 0.9)}|${w.melted.size}|${[...avoid].sort((a, b) => a - b)}|`;
  // A moving lift is planned for once it stops (the buddy rides it meanwhile).
  sig += w.platforms.map((p) => (p.delta.dx !== 0 || p.delta.dy !== 0 ? 'm' : `${Math.trunc(p.origin.x / 2)},${Math.trunc(p.origin.y / 2)}`)).join(';');
  sig += '|' + w.blocks.map((b) => `${Math.trunc(b.origin.x / 16)},${Math.trunc(b.origin.y / 16)}`).join(';');
  sig += '|' + w.fans.map((f) => (w.fanOn(f) ? 1 : 0)).join('');
  if (tall) sig += `|r${base}`;
  return new Snap({ rowLo: lo, rowHi: hi, tall, hero, cols: w.cols, rows: w.rows, ts: w.ts, tiles: grid, solidIce: ice, objectSolids: solids, fans, avoid, signature: sig });
}

export class Snap {
  constructor(o) {
    Object.assign(this, o);
    // Flat lookups: the jump simulation asks these millions of times.
    const n = this.cols * this.rows; this.solidGrid = new Uint8Array(n); this.lethalGrid = new Uint8Array(n);
    for (let r = 0; r < this.rows; r++) for (let c = 0; c < this.cols; c++) {
      const k = this.key(c, r), t = this.tiles[r][c], iced = t === 'W' && this.solidIce.has(k);
      this.solidGrid[k] = isSolidTile(t) || iced ? 1 : 0; this.lethalGrid[k] = kills(t, this.hero) && !iced ? 1 : 0;
    }
    const e = this.tile(-1, 0); this.outSolid = isSolidTile(e); this.outLethal = kills(e, this.hero);
  }
  inside(c, r) { return r >= 0 && r < this.rows && c >= 0 && c < this.cols; }
  /** Areas (level points) where something the graph depends on differs from another snapshot of the same level. */
  changes(o) {
    const out = [], same = (a, b) => a.x === b.x && a.y === b.y && a.w === b.w && a.h === b.h;
    for (let r = 0; r < this.rows; r++) for (let c = 0; c < this.cols; c++) {
      const k = this.key(c, r);
      if (this.tiles[r][c] !== o.tiles[r][c] || this.solidIce.has(k) !== o.solidIce.has(k) || this.avoid.has(k) !== o.avoid.has(k)) out.push(this.tileRect(c, r));
    }
    for (const [a, b] of [[this.objectSolids, o.objectSolids], [o.objectSolids, this.objectSolids]]) for (const q of a) if (!b.some((z) => same(q, z))) out.push(q);
    // A fan matters to every tile within 3 columns of it, at any height (long waits before steering).
    for (const [a, b] of [[this.fans, o.fans], [o.fans, this.fans]]) for (const q of a) if (!b.some((z) => same(q, z))) out.push(R(q.x - 3 * this.ts, -1e6, q.w + 6 * this.ts, 2e6));
    return out;
  }
  key(c, r) { return r * this.cols + c; }
  tile(c, r) { return r < 0 || r >= this.rows || c < 0 || c >= this.cols ? '#' : this.tiles[r][c]; }
  tileRect(c, r) { return R(c * this.ts, (this.rows - 1 - r) * this.ts, this.ts, this.ts); }
  col(x) { return Math.floor(x / this.ts); }
  row(y) { return this.rows - 1 - Math.floor(y / this.ts); }
  tileSolid(c, r) { return this.inside(c, r) ? this.solidGrid[this.key(c, r)] === 1 : this.outSolid; }
  lethal(c, r) { return this.inside(c, r) ? this.lethalGrid[this.key(c, r)] === 1 : this.outLethal; }
  safeLiquid(c, r) { const t = this.tile(c, r); return (t === 'W' && this.hero === 'frost' && !this.solidIce.has(this.key(c, r))) || (t === 'L' && this.hero === 'flare'); }
  solid(rect) {
    const c0 = this.col(rect.x), c1 = this.col(maxX(rect) - 0.001), r0 = this.row(maxY(rect) - 0.001), r1 = this.row(rect.y);
    if (r0 <= r1 && c0 <= c1) for (let r = r0; r <= r1; r++) for (let c = c0; c <= c1; c++) if (this.tileSolid(c, r)) return true;
    return this.objectSolids.some((s) => hits(s, rect));
  }
  touchesLethal(rect) {
    const r = inset(rect, 2, 2);
    const c0 = this.col(r.x), c1 = this.col(maxX(r)), r0 = this.row(maxY(r)), r1 = this.row(r.y);
    if (r0 > r1 || c0 > c1) return false;
    for (let rr = r0; rr <= r1; rr++) for (let c = c0; c <= c1; c++) if (this.lethal(c, rr)) return true;
    return false;
  }
  inFan(body) { return this.fans.some((f) => hits(f, inset(body, 3, 0))); }
  standPoint(c, r) { return { x: (c + 0.5) * this.ts, y: (this.rows - 1 - r) * this.ts }; }
  heroRect(p) { return R(p.x - HERO_W / 2, p.y, HERO_W, HERO_H); }
  standable(c, r) {
    if (c < 0 || c >= this.cols || r < Math.max(0, this.rowLo) || r > Math.min(this.rows - 1, this.rowHi)) return false;
    const body = this.heroRect(this.standPoint(c, r));
    if (this.solid(inset(body, 1, 1)) || this.touchesLethal(body)) return false;
    return this.solid(R(body.x + 2, body.y - 3, body.w - 4, 3));
  }
}

const moveId = (m) => `${m.from}>${m.to}${m.jump ? 'j' : 'f'}`;
const steer = (x, targetX, t, delay) => { if (t < delay) return 0; const dx = targetX - x; if (Math.abs(dx) < 3) return 0; return Math.max(-1, Math.min(1, dx / 20)); };

export class Nav {
  static holds = [0.05, 0.14, 0.26, 1.0];
  static stats = { maps: 0, tiles: 0, rebuilt: 0 };
  static history = 6;
  /** `previous`: the last few maps of the same level; tiles whose surroundings look the same as in one of them keep its moves. */
  constructor(snap, previous = []) {
    this.snap = snap; this.nodes = new Set(); this.edges = new Map();
    this.areas = new Map(); this.rebuilt = 0;                     // per tile: everything its simulated moves touched
    this.build(previous);
  }
  /** Is the old result for this tile exactly what a rebuild would give? */
  static canReuse(area, changes, a, b) {
    const top = Math.max(0, a.row(maxY(area))), bottom = Math.min(a.rows - 1, a.row(area.y));
    if (top < Math.max(a.rowLo, b.rowLo) || bottom > Math.min(a.rowHi, b.rowHi)) return false;   // near the edge of the planned rows
    return !changes.some((q) => hits(q, area));
  }
  build(previous) {
    const s = this.snap;
    for (let r = 0; r < s.rows; r++) for (let c = 0; c < s.cols; c++) if (s.standable(c, r)) this.nodes.add(s.key(c, r));
    const past = previous.map((n) => ({ n, changes: s.changes(n.snap) }));
    for (const k of this.nodes) {
      const old = past.find(({ n, changes }) => { const a = n.areas.get(k); return a && Nav.canReuse(a, changes, n.snap, s); });
      if (old) { this.edges.set(k, old.n.edges.get(k)); this.areas.set(k, old.n.areas.get(k)); continue; }
      this.rebuilt++;
      const c = k % s.cols, r = Math.floor(k / s.cols);
      const p0 = s.standPoint(c, r); this.x0 = p0.x - s.ts; this.x1 = p0.x + s.ts; this.y0 = p0.y; this.y1 = p0.y;
      const out = [], reached = new Set([k]);
      for (const dc of [-1, 1]) if (this.nodes.has(s.key(c + dc, r))) {
        out.push({ kind: 'walk', from: k, to: s.key(c + dc, r), jump: false, hold: 0, moveDelay: 0, cost: 1 + this.avoidCost(c + dc, r) });
        reached.add(s.key(c + dc, r));
      }
      for (const dc of [-1, 1]) {
        const land = this.simulate(c, r, c + dc, false, 0, 0);
        if (land != null && !reached.has(land)) { reached.add(land); out.push({ kind: 'air', from: k, to: land, jump: false, hold: 0, moveDelay: 0, cost: this.cost(k, land) + 0.5 }); }
      }
      // Long waits (ride an updraft up first) only from tiles near a fan.
      const x = (c + 0.5) * s.ts;
      const nearFan = s.fans.some((f) => x > f.x - 3 * s.ts && x < f.x + f.w + 3 * s.ts);
      const delays = nearFan ? [0, 0.22, 0.6, 1.0, 1.5] : [0, 0.22];
      for (let dc = -5; dc <= 5; dc++) for (const delay of delays) {
        if (delay > 0 && dc === 0) continue;
        for (const hold of Nav.holds) {
          const land = this.simulate(c, r, c + dc, true, hold, delay);
          if (land == null || reached.has(land)) continue;
          // Tall levels: the jump must also work from a little left and right of the middle.
          if (s.tall && (this.simulate(c, r, c + dc, true, hold, delay, -3) !== land || this.simulate(c, r, c + dc, true, hold, delay, 3) !== land)) continue;
          reached.add(land);
          out.push({ kind: 'air', from: k, to: land, jump: true, hold, moveDelay: delay, cost: this.cost(k, land) + 1.5 });
        }
      }
      this.edges.set(k, out);
      // Margin: half the body + 3 for lethal tiles, and the step tried before a wall, floor or ceiling stopped it.
      const mx = 24, below = 24, above = HERO_H + 16;
      this.areas.set(k, R(this.x0 - mx, this.y0 - below, this.x1 - this.x0 + 2 * mx, this.y1 - this.y0 + below + above));
    }
  }
  avoidCost(c, r) { return this.snap.avoid.has(this.snap.key(c, r)) ? 30 : 0; }
  cost(a, b) {
    const s = this.snap, ca = a % s.cols, ra = Math.floor(a / s.cols), cb = b % s.cols, rb = Math.floor(b / s.cols);
    return Math.abs(ca - cb) + Math.abs(ra - rb) * 0.7 + this.avoidCost(cb, rb);
  }
  simulate(c, r, tc, jump, hold, delay, offset = 0) {
    const s = this.snap;
    if (tc < 0 || tc >= s.cols) return null;
    let p = s.standPoint(c, r); p.x += offset; const v = { dx: 0, dy: 0 };
    let onGround = true, cut = jump;
    const targetX = (tc + 0.5) * s.ts, dt = Physics.fixedStep;
    if (jump) { v.dy = Physics.jumpVelocity; onGround = false; }
    let t = 0, left = false, settled = 0, blocked = 0, airFrames = jump ? 2 : 0;
    const horizon = delay > 0.22 ? 3.2 : 2.4;
    while (t < horizon) {
      const body = s.heroRect(p);
      const liquid = s.safeLiquid(s.col(midX(body)), s.row(body.y + body.h / 2));
      const mx = steer(p.x, targetX, t, delay);
      const accel = onGround ? Physics.groundAcceleration : Physics.airAcceleration;
      const target = mx * Physics.runSpeed * (liquid ? 0.75 : 1), dv = accel * dt;
      if (v.dx < target) v.dx = Math.min(target, v.dx + dv); else if (v.dx > target) v.dx = Math.max(target, v.dx - dv);
      if (cut && t >= hold && v.dy > 0) { v.dy *= Physics.jumpCutMultiplier; cut = false; }
      if (v.dy <= 0) cut = false;
      v.dy = Math.max(-Physics.maxFallSpeed, v.dy - Physics.gravity * (liquid ? 0.8 : 1) * dt);
      if (!onGround && airFrames >= 2 && s.inFan(body)) { v.dy = Math.min(Fan.maxRise, v.dy + Fan.lift * dt); cut = false; }
      let nb = off(body, v.dx * dt, 0);
      if (s.solid(inset(nb, 0, 0.5))) { nb = body; v.dx = 0; }
      let vb = off(nb, 0, v.dy * dt);
      onGround = false;
      if (s.solid(inset(vb, 0.5, 0))) {
        if (v.dy < 0) {
          let y = vb.y;
          for (let i = 0; i < 40 && s.solid(R(vb.x + 0.5, y, vb.w - 1, vb.h)); i++) y += 1;
          vb = R(vb.x, y, vb.w, vb.h); onGround = true;
        } else vb = nb;
        v.dy = 0;
      }
      p = { x: midX(vb), y: vb.y };
      if (p.x < this.x0) this.x0 = p.x; else if (p.x > this.x1) this.x1 = p.x;
      if (p.y < this.y0) this.y0 = p.y; else if (p.y > this.y1) this.y1 = p.y;
      if (s.touchesLethal(off(inset(vb, -3, 0), 0, -3)) || p.y < 0) return null;
      if (!onGround) { left = true; airFrames++; } else airFrames = 0;
      t += dt;
      if (onGround && Math.abs(v.dx) < 1 && steer(p.x, targetX, t, delay) !== 0) {
        blocked += dt;
        if (blocked > 0.15 && (left || !jump)) return null;
      } else blocked = 0;
      if (onGround && (left || !jump)) {
        const home = s.col(p.x) === c && s.row(p.y + 1) === r;
        if (Math.abs(v.dx) < 8 && steer(p.x, targetX, t, delay) === 0) {
          settled += dt;
          if (settled > 0.05) { const k = s.key(s.col(p.x), s.row(p.y + 1)); return home || !this.nodes.has(k) ? null : k; }
        }
      }
    }
    return null;
  }
  path(start, goal, banned = new Set()) {
    if (!this.nodes.has(start) || !this.nodes.has(goal)) return null;
    if (start === goal) return [];
    const dist = new Map([[start, 0]]), prev = new Map(), open = new Set([start]), closed = new Set();
    const d0 = (k) => dist.get(k) ?? Infinity;
    while (open.size) {
      let u = null;
      for (const k of open) if (u === null || d0(k) < d0(u) || (d0(k) === d0(u) && k < u)) u = k;
      open.delete(u);
      if (u === goal) break;
      closed.add(u);
      for (const e of this.edges.get(u) ?? []) {
        if (closed.has(e.to) || banned.has(moveId(e))) continue;
        const d = d0(u) + e.cost;
        if (d < d0(e.to)) { dist.set(e.to, d); prev.set(e.to, e); open.add(e.to); }
      }
    }
    if (!prev.has(goal)) return null;
    const out = []; let n = goal;
    while (n !== start && prev.has(n)) { const e = prev.get(n); out.push(e); n = e.from; }
    return out.reverse();
  }
  nearestNode(c, r, within = 4) {
    let best = null;
    for (const k of this.nodes) {
      const d = Math.abs((k % this.snap.cols) - c) * 2 + Math.abs(Math.floor(k / this.snap.cols) - r);
      if (d <= within * 2 && (best === null || d < best[1] || (d === best[1] && k < best[0]))) best = [k, d];
    }
    return best ? best[0] : null;
  }
}

export class Brain {
  constructor(buddy, script, seed = 1) {
    this.buddy = buddy; this.player = other(buddy);
    this.jobs = (script?.[buddy]) ?? [];
    this.strict = this.jobs.some((j) => j.strict); this.lastSafe = null;
    this.state = { k: 'follow' };
    this.done = new Set(); this.startedAt = new Map(); this.lastPower = new Map(); this.pendingJob = null; this.events = [];
    this.lastProgress = 0; this.deaths = []; this.nudges = 0; this.hintSince = 0; this.noPathSince = null;
    this.dirSince = { dir: 0, time: 0 }; this.playerIdleSince = 0; this.lastPlayerTile = { x: -1, y: -1 };
    this.nav = null; this.navPast = []; this.navSignature = ''; this.lastNavCheck = -1;
    this.move = null; this.moveAirborne = false; this.banned = new Set(); this.failed = new Map(); this.deathNotes = []; this.log = [];
    this.rng = new RNG(seed); this.arrived = new Set(); this.lastLiftMove = -1; this.navBuiltAt = 0; this.hopping = null; this.flying = false; this.mode = 'idle'; this.trail = []; this.lastTrail = -1; this.teleports = 0; this.navBuilds = 0;
  }
  // A jump or fall in progress is finished even when the job changes (a ride up an updraft, a hop over lava).
  clearMove() { if (!this.flying) this.move = null; }
  currentJobId() { return this.state.k === 'job' || this.state.k === 'hint' ? this.state.id : null; }
  note(e, time) {
    const add = (name) => this.events.push({ name, time });
    if (e.type === 'power' && e.hit) { add(e.hero === 'frost' ? 'waterFrozen' : 'iceMelted'); this.progress(time); }
    else if (e.type === 'lever' && e.on) { add('leverPulled'); this.progress(time); }
    else if (e.type === 'plate' && e.on) add('platePressed');
    else if (e.type === 'gem') { add('gem'); this.progress(time); }
    else if (e.type === 'atDoor' && e.at) this.progress(time);
  }
  levelStarted(t) { this.lastProgress = t; this.playerIdleSince = t; }
  progress(t) { this.lastProgress = t; if (this.state.k === 'hint') this.state = { k: 'follow' }; }

  tick(w) {
    const t = w.time, me = w.heroes[this.buddy], pb = w.heroes[this.player];
    if (!me.alive || !pb) return {};
    const pTile = w.heroTile(this.player);
    if (w.platforms.some((p) => p.delta.dx !== 0 || p.delta.dy !== 0)) this.lastLiftMove = t;
    if (this.strict && me.onGround) { const m = w.heroTile(this.buddy); if (w.tile(m.x, m.y + 1) === '#' && w.tile(m.x, m.y) === '.') this.lastSafe = m; }
    this.refreshNav(w, t);
    this.trackPlayer(pb, pTile, t);
    this.flying = false;
    if (this.move && this.move.m.kind === 'air') {
      if (!me.onGround) this.moveAirborne = true;
      const landed = me.onGround && this.moveAirborne && t - this.move.start > 0.1;
      if (!landed && t - this.move.start < 3.4) this.flying = true; else { this.noteLanding(me); this.move = null; }
    }
    this.markDone(w, pTile, t);
    if (this.flying) { this.chooseJob(w, pTile, t); return this.drive(this.move.m, this.move.start, me, t); }
    // Pick the next job before the catch-up check, so finishing a job far from the player is not a 'far' teleport.
    this.chooseJob(w, pTile, t);
    const cu = this.catchUpIfNeeded(w, me, pTile, t); if (cu) return cu;
    if (t - this.lastTrail >= 0.25) { this.lastTrail = t; this.trail.push(`${t.toFixed(2)} (${me.pos.x.toFixed(0)},${me.pos.y.toFixed(0)}) ${this.mode}`); if (this.trail.length > 10) this.trail.shift(); }
    const esc = this.escapeThinIce(w, me, t); if (esc) return esc;
    this.chooseJob(w, pTile, t);
    this.checkStuck(t);
    // Between jobs (the short reaction pause): stand still rather than wander off following.
    if (this.state.k === 'follow' && this.pendingJob) { this.noPathSince = null; return {}; }
    const st = this.state;
    if (st.k === 'job') { const job = this.jobs.find((j) => j.id === st.id); if (job) return this.perform(job, w, me, t); this.state = { k: 'follow' }; }
    else if (st.k === 'hint') {
      const job = this.jobs.find((j) => j.id === st.id);
      if (job) { const spot = job.hintAt ?? job.at ?? pTile; const i = this.go(spot, w, me, t); if (i) return i; return this.perform(job, w, me, t); }
      this.state = { k: 'follow' };
    } else if (st.k === 'door') {
      const d = w.level.doors[this.buddy]; if (d) return this.go({ x: d.x, y: d.y + 1 }, w, me, t) ?? {};
    }
    return this.follow(w, me, pTile, pb, t);
  }

  refreshNav(w, t) {
    if (!(t - this.lastNavCheck >= Tuning.replanInterval || !this.nav)) return;
    this.lastNavCheck = t;
    const snap = navSnapshot(w, this.buddy);
    if (snap.signature === this.navSignature) return;
    this.navSignature = snap.signature;
    this.nav = new Nav(snap, this.navPast); this.navPast = [this.nav, ...this.navPast].slice(0, Nav.history); this.navBuilds++;
    if (process.env.NAV_CHECK) {                                  // proves that reuse changes nothing
      const full = new Nav(snap), a = JSON.stringify([...this.nav.edges]), b = JSON.stringify([...full.edges]);
      if (a !== b) throw new Error(`reused map differs from a full rebuild at ${t.toFixed(2)} s`);
      Nav.stats.tiles += full.nodes.size; Nav.stats.rebuilt += this.nav.rebuilt; Nav.stats.maps++;
    }
    this.navBuiltAt = t;
  }
  trackPlayer(pb, tile, t) {
    const dir = pb.vel.dx > 20 ? 1 : pb.vel.dx < -20 ? -1 : 0;
    if (dir !== this.dirSince.dir) this.dirSince = { dir, time: t };
    if (tile.x !== this.lastPlayerTile.x || tile.y !== this.lastPlayerTile.y) { this.lastPlayerTile = tile; this.playerIdleSince = t; }
  }
  markDone(w, p, t) {
    for (const job of this.jobs) {
      if (this.done.has(job.id)) continue;
      const started = this.startedAt.get(job.id);
      if ((job.until.event != null || job.do === 'goToDoor' || job.strict) && started == null) continue;
      if (job.strict && job.do === 'waitAt' && !this.arrived.has(job.id)) continue;   // it has to get there first
      if (this.evaluate(job.until, w, p, started ?? 0, t)) {
        this.done.add(job.id); this.progress(t);
        if (this.currentJobId() === job.id) { this.state = { k: 'follow' }; this.clearMove(); }
      }
    }
    if (this.state.k !== 'door' && this.jobs.some((j) => j.do === 'goToDoor' && this.done.has(j.id))) { this.state = { k: 'door' }; this.clearMove(); }
  }
  chooseJob(w, p, t) {
    if (this.state.k === 'hint' || this.state.k === 'door') return;
    const job = this.jobs.find((j) => !this.done.has(j.id) && (j.when?.after ?? []).every((a) => this.done.has(a)) && this.evaluate(j.when, w, p, 0, t));
    if (!job) { this.pendingJob = null; return; }
    if (this.currentJobId() === job.id) return;
    if (this.pendingJob?.id !== job.id) this.pendingJob = { id: job.id, at: t + this.rng.double(...Tuning.reactionDelay) };
    if (t < this.pendingJob.at) return;
    this.pendingJob = null;
    if (job.do === 'collectGem') {
      const spot = this.gemSpot(job, w); const n = spot ? this.pathLength(w.heroTile(this.buddy), spot) : null;
      if (!spot || (n == null && !this.strict) || n > Tuning.maxGemDetour) { this.done.add(job.id); return; }
    }
    this.startedAt.set(job.id, t);
    this.state = { k: 'job', id: job.id };
    this.clearMove();
    this.log.push(job.id);
  }
  perform(job, w, me, t) {
    if (job.optional && t - (this.startedAt.get(job.id) ?? t) > 6) { this.done.add(job.id); this.state = { k: 'follow' }; this.clearMove(); return {}; }
    let spot = job.at;
    if (job.do === 'collectGem') spot = this.gemSpot(job, w);
    if (job.do === 'goToDoor') { const d = w.level.doors[this.buddy]; if (d) spot = { x: d.x, y: d.y + 1 }; }
    if (job.do === 'holdPlate' && !spot) { const o = w.level.objects.find((q) => q.id === job.target); if (o) spot = { x: o.x, y: o.y }; }
    if (job.do === 'collectGem' && !me.onGround && this.hopping === job.id) return { jumpHeld: true };
    // Pushing and pulling move the buddy off its spot: once there, keep leaning in.
    const leaning = (job.do === 'pushBlock' || job.do === 'pullLever') && this.arrived.has(job.id);
    if (spot && !leaning) { const i = this.go(spot, w, me, t); if (i) return i; this.arrived.add(job.id); }
    const face = job.face === 'left' ? -0.05 : job.face === 'right' ? 0.05 : 0;
    switch (job.do) {
      case 'usePower': {
        const i = { moveX: face };
        if (t - (this.lastPower.get(job.id) ?? -Infinity) >= Tuning.usePowerRetry && me.cooldown <= 0) { i.powerPressed = true; this.lastPower.set(job.id, t); }
        return i;
      }
      case 'pullLever': if (job.target && w.isActive(job.target)) return {}; return { moveX: job.face === 'left' ? -1 : 1 };
      case 'pushBlock': return { moveX: job.face === 'left' ? -1 : 1 };
      case 'collectGem': if (me.onGround && job.gem != null && job.gem < w.gems.length && !w.gems[job.gem].collected) { this.hopping = job.id; return { jumpPressed: true, jumpHeld: true }; } return {};
      default: return { moveX: face };
    }
  }

  escapeThinIce(w, me, t) {
    if (!me.onGround || !this.nav) return null;
    if (this.move && this.move.m.kind === 'air') return null;
    const feetRow = w.row(me.pos.y - 1);
    const c0 = w.col(me.pos.x - HERO_W / 2 + 1), c1 = w.col(me.pos.x + HERO_W / 2 - 1);
    let thin = false;
    for (let c = c0; c <= c1; c++) { const left = w.frozenTimeLeft(c, feetRow); if (w.tile(c, feetRow) === 'W' && left > 0 && left < Tuning.frozenWaterMinSecondsLeft && kills('W', this.buddy)) thin = true; }
    if (!thin) return null;
    const s = this.nav.snap, r = feetRow - 1, here = w.col(me.pos.x);
    const toward = w.heroes[this.player].pos.x >= me.pos.x ? 1 : -1;
    let best = null;
    for (let dc = 1; dc <= 10 && !best; dc++) for (const c of [here + dc * toward, here - dc * toward]) if (!best && this.nav.nodes.has(s.key(c, r)) && s.tile(c, r + 1) !== 'W') best = c;
    if (best == null) return null;
    this.mode = `escape-ice ->${best}`; this.move = null;
    return { moveX: s.standPoint(best, r).x > me.pos.x ? 1 : -1 };
  }

  go(tile, w, me, t) {
    const nav = this.nav; if (!nav) return {};
    const s = nav.snap;
    const goal = nav.nodes.has(s.key(tile.x, tile.y)) ? s.key(tile.x, tile.y) : nav.nearestNode(tile.x, tile.y);
    if (this.move && this.move.m.kind === 'air') {
      if (!me.onGround) this.moveAirborne = true;
      const landed = me.onGround && this.moveAirborne && t - this.move.start > 0.1;
      if (!landed && t - this.move.start < 3.4) return this.drive(this.move.m, this.move.start, me, t);
      this.move = null;
    }
    if (!me.onGround) return {};
    // On a lift that is moving: ride it; the map is rebuilt when it stops.
    if (this.onMovingLift(w, me)) { this.mode = 'riding'; this.noPathSince = null; return {}; }
    const here = s.key(s.col(me.pos.x), s.row(me.pos.y + 1));
    if (goal == null) { this.noPath(t); return {}; }
    if (here === goal) {
      this.noPathSince = null;
      const cx = s.standPoint(goal % s.cols, Math.floor(goal / s.cols)).x;
      if (Math.abs(cx - me.pos.x) > 4) return { moveX: Math.max(-1, Math.min(1, (cx - me.pos.x) / 20)) };
      return null;
    }
    const path = nav.path(here, goal, this.banned);
    if (!path || !path.length) {
      this.noPath(t);
      if (nav.nodes.has(here)) { this.mode = 'nopath-wait'; return {}; }
      // On a lift that stopped after the map was made: it is rebuilt within a moment, so wait rather than walk off.
      if (this.lastLiftMove >= this.navBuiltAt && this.onLift(w, me, false)) { this.mode = 'lift-wait'; return {}; }
      this.mode = 'offgraph';
      const gx = s.standPoint(goal % s.cols, Math.floor(goal / s.cols)).x;
      const dir = gx > me.pos.x ? 1 : -1;
      const ahead = w.col(me.pos.x + dir * (HERO_W / 2 + 6)), feetRow = w.row(me.pos.y - 1);
      if (kills(w.tile(ahead, feetRow), this.buddy) && w.frozenTimeLeft(ahead, feetRow) < 1) return {};
      return { moveX: Math.max(-1, Math.min(1, (gx - me.pos.x) / 20)) * 0.6 };
    }
    this.noPathSince = null;
    const first = path[0];
    this.mode = `path ${first.kind} ->(${goal % s.cols},${Math.floor(goal / s.cols)})`;
    if (first.kind === 'walk') {
      let last = first.to;
      for (const m of path.slice(1)) { if (m.kind === 'walk') last = m.to; else break; }
      const tx = s.standPoint(last % s.cols, Math.floor(last / s.cols)).x;
      let mx = Math.max(-1, Math.min(1, (tx - me.pos.x) / 20)); if (Math.abs(tx - me.pos.x) < 3) mx = 0;
      return { moveX: mx };
    }
    const cx = s.standPoint(here % s.cols, Math.floor(here / s.cols)).x;
    // Line up on the tile before a jump, unless already airborne (e.g. held up by an updraft under a ceiling).
    if (me.onGround && (Math.abs(cx - me.pos.x) > 3 || Math.abs(me.vel.dx) > 25)) return { moveX: Math.abs(cx - me.pos.x) > 3 ? Math.max(-1, Math.min(1, (cx - me.pos.x) / 20)) : 0 };
    this.move = { m: first, start: t }; this.moveAirborne = false;
    return this.drive(first, t, me, t);
  }
  onMovingLift(w, me) { return this.onLift(w, me, true); }
  onLift(w, me, moving) {
    const r = me.rect;
    return w.platforms.some((p) => (!moving || p.delta.dx !== 0 || p.delta.dy !== 0) && Math.abs(r.y - (p.origin.y + p.size.h)) < 2 && r.x + r.w > p.origin.x + 1 && r.x < p.origin.x + p.size.w - 1);
  }
  drive(m, start, me, t) {
    const s = this.nav.snap, tx = s.standPoint(m.to % s.cols, Math.floor(m.to / s.cols)).x, e = t - start;
    const i = { moveX: steer(me.pos.x, tx, e, m.moveDelay) };
    if (m.jump) { i.jumpPressed = e < Physics.fixedStep * 0.5; i.jumpHeld = e < m.hold; }
    if (e > 3.4) this.move = null;
    return i;
  }
  gemSpot(job, w) {
    if (job.gem == null || job.gem >= w.level.gems.length || !this.nav) return null;
    const g = w.level.gems[job.gem];
    for (let dy = 0; dy <= 2; dy++) if (this.nav.nodes.has(this.nav.snap.key(g.x, g.y + dy))) { if (this.nav.snap.tile(g.x, g.y + dy + 1) === 'W') return null; return { x: g.x, y: g.y + dy }; }
    return null;
  }
  noPath(t) { if (this.noPathSince == null) this.noPathSince = t; }
  pathLength(a, b) {
    const nav = this.nav; if (!nav || !a) return null;
    const s = nav.snap;
    const goal = nav.nodes.has(s.key(b.x, b.y)) ? s.key(b.x, b.y) : nav.nearestNode(b.x, b.y, 1);
    if (goal == null) return null;
    return nav.path(s.key(a.x, a.y), goal, this.banned)?.length ?? null;
  }
  follow(w, me, p, pb, t) {
    const my = w.heroTile(this.buddy); const dx = p.x - my.x; const same = Math.abs(p.y - my.y) <= 1;
    if (same && Math.abs(dx) >= Tuning.followMinTiles && Math.abs(dx) <= Tuning.followMaxTiles && !this.move) { this.noPathSince = null; return { moveX: dx > 0 ? 0.05 : -0.05 }; }
    if (same && Math.abs(dx) < Tuning.followMinTiles && !this.move) { this.noPathSince = null; return {}; }
    const behind = pb.facingRight ? -Tuning.followMinTiles : Tuning.followMinTiles;
    return this.go({ x: Math.max(0, Math.min(w.cols - 1, p.x + behind)), y: p.y }, w, me, t) ?? {};
  }
  catchUpIfNeeded(w, me, pTile, t) {
    const my = w.heroTile(this.buddy);
    const far = this.state.k === 'follow' && !this.pendingJob && Math.abs(pTile.x - my.x) + Math.abs(pTile.y - my.y) > Tuning.catchUpDistanceTiles;
    const stuck = this.noPathSince != null && t - this.noPathSince > Tuning.noPathSeconds;
    if (!(far || stuck)) return null;
    if (this.strict) return null;   // tall levels: wait in its own lane, never jump past a gate
    const target = this.teleportTile(w, pTile); if (!target) return null;
    this.teleport(w, me, target, t, far ? 'far' : 'stuck');
    return {};
  }
  teleportTile(w, p) {
    const nav = this.nav; if (!nav) return null;
    const s = nav.snap, facingRight = w.heroes[this.player].facingRight;
    const prefer = { x: p.x + (facingRight ? -2 : 2), y: p.y };
    let best = null, bd = 0;
    for (const k of nav.nodes) {
      if (k === s.key(p.x, p.y) || Math.abs(Math.floor(k / s.cols) - p.y) > 2 || Math.abs((k % s.cols) - p.x) > 4 || s.solidIce.has(k + s.cols)) continue;
      const d = Math.abs((k % s.cols) - prefer.x) * 2 + Math.abs(Math.floor(k / s.cols) - prefer.y);
      if (best === null || d < bd || (d === bd && k < best)) { best = k; bd = d; }
    }
    return best == null ? null : { x: best % s.cols, y: Math.floor(best / s.cols) };
  }
  teleport(w, me, tile, t, why) {
    this.teleports++; this.deathNotes.push(`teleport(${why}) t=${t.toFixed(2)} to ${tile.x},${tile.y} state=${JSON.stringify(this.state)}`);
    me.pos = { x: (tile.x + 0.5) * w.ts, y: (w.rows - 1 - tile.y) * w.ts }; me.vel = { dx: 0, dy: 0 }; me.alive = true; me.onGround = true;
    this.move = null; this.noPathSince = null;
  }
  // A jump that misses its landing tile three times is not used again (the plan and the real jump differ by a hair).
  noteLanding(me) {
    const m = this.move.m, s = this.nav?.snap; if (!s || !m.jump) return;
    if (s.key(s.col(me.pos.x), s.row(me.pos.y + 1)) === m.to) return;
    const id = moveId(m), n = (this.failed.get(id) ?? 0) + 1; this.failed.set(id, n);
    if (n >= 3) this.banned.add(id);
  }
  revive(w, t) {
    const me = w.heroes[this.buddy], p = w.heroTile(this.player);
    const c = w.col(me.pos.x), r = w.row(me.pos.y + 1);
    let note = `died t=${t.toFixed(2)} pos=(${me.pos.x.toFixed(0)},${me.pos.y.toFixed(0)}) tile=(${c},${r}) state=${JSON.stringify(this.state)} mode=${this.mode}`;
    if (this.move) { const m = this.move.m, s = this.nav.snap; note += ` move=${m.kind} (${m.from % s.cols},${Math.floor(m.from / s.cols)})->(${m.to % s.cols},${Math.floor(m.to / s.cols)}) hold=${m.hold} delay=${m.moveDelay}`; if (m.kind === 'air') this.banned.add(moveId(m)); }
    note += ` trail=[${this.trail.join(' | ')}]`;
    this.deathNotes.push(note);
    const tile = this.strict && this.lastSafe ? this.lastSafe : this.teleportTile(w, p); if (tile) this.teleport(w, me, tile, t, 'revive');
  }
  checkStuck(t) {
    if (this.state.k === 'hint') { if (t - this.hintSince > 5 + Tuning.hintLevel2Delay) this.state = { k: 'follow' }; return; }
    if (this.nudges >= Tuning.maxNudgesPerAttempt || this.state.k === 'door') return;
    const idle = t - this.lastProgress > (this.nudges === 0 ? Tuning.stuckSeconds : Tuning.hintLevel2Delay);
    const died = this.deaths.length >= Tuning.stuckDeaths;
    // The job it is on, else one whose turn it is, else any that is left.
    const open = this.jobs.filter((j) => !this.done.has(j.id) && !j.optional && j.do !== 'goToDoor');
    const job = open.find((j) => j.id === this.currentJobId()) ?? open.find((j) => (j.when?.after ?? []).every((a) => this.done.has(a))) ?? open[0];
    if (!(idle || died) || !job) return;
    this.nudges++; this.hintSince = t; this.lastProgress = t; this.deaths = [];
    this.state = { k: 'hint', id: job.id };
    if (!this.startedAt.has(job.id)) this.startedAt.set(job.id, t);
    this.clearMove();
  }
  evaluate(c, w, p, since, t) {
    if (!c) return true;
    if (c.playerNear && (Math.abs(p.x - c.playerNear.x) > c.playerNear.r || Math.abs(p.y - c.playerNear.y) > c.playerNear.r)) return false;
    if (c.playerIn && (p.x < c.playerIn.x0 || p.x > c.playerIn.x1 || p.y < c.playerIn.y0 || p.y > c.playerIn.y1)) return false;
    if (c.playerPast) { if (c.playerPast.dir === 'left' ? p.x > c.playerPast.x : p.x < c.playerPast.x) return false; }
    if (c.playerDirection) { const want = c.playerDirection === 'left' ? -1 : 1; if (this.dirSince.dir !== want || t - this.dirSince.time < 0.5) return false; }
    if (c.event && !this.events.some((e) => e.name === c.event && e.time >= since)) return false;
    if (c.objectOn) { const on = w.isActive(c.objectOn) || w.gates.some((g) => g.id === c.objectOn && g.open); if (!on) return false; }
    if (c.objectAt) {
      const pl = w.platforms.find((q) => q.id === c.objectAt.id); if (!pl) return false;
      const end = c.objectAt.end === 'from' ? pl.from : pl.to;
      if (Math.hypot(pl.origin.x - end.x, pl.origin.y - (end.y + w.ts - pl.size.h)) > 2) return false;
    }
    if (c.gemCollected != null && (c.gemCollected >= w.gems.length || !w.gems[c.gemCollected].collected)) return false;
    if (c.atDoor === true && !w.heroes[this.buddy].atDoor) return false;
    if (c.seconds != null && t - since < c.seconds) return false;
    return true;
  }
}
