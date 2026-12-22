// JavaScript copy of app/FlareFrost/Game/GameWorld.swift (single-player parts), for designing and checking
// levels on a PC. Keep it in step with the Swift file: CI replays the same levels in Swift (CompanionTests).
// World coordinates: origin bottom-left, y up, 32 pt tiles. Level tiles: y from the top.

export const Physics = {
  fixedStep: 1 / 60, runSpeed: 190, groundAcceleration: 1800, airAcceleration: 1100, gravity: 1900, maxFallSpeed: 700,
  jumpVelocity: 650, jumpCutMultiplier: 0.45, coyoteTime: 0.1, jumpBuffer: 0.1,
};
export const Powers = { freezeDuration: 6, freezeRadiusTiles: 3, freezeSpreadTiles: 12, freezeCooldown: 1, heatPulseRadiusTiles: 2, heatPulseCooldown: 1 };
export const Fan = { lift: 3000, maxRise: 260 };
export const HERO_W = 22, HERO_H = 28;
export const HEROES = ['flare', 'frost'];
export const other = (h) => (h === 'flare' ? 'frost' : 'flare');

export const R = (x, y, w, h) => ({ x, y, w, h });
export const maxX = (r) => r.x + r.w, maxY = (r) => r.y + r.h, midX = (r) => r.x + r.w / 2, midY = (r) => r.y + r.h / 2;
export const inset = (r, dx, dy) => R(r.x + dx, r.y + dy, r.w - 2 * dx, r.h - 2 * dy);
export const off = (r, dx, dy) => R(r.x + dx, r.y + dy, r.w, r.h);
// CoreGraphics: edges that only touch do not intersect; empty rects never do.
export const hits = (a, b) => a.w > 0 && a.h > 0 && b.w > 0 && b.h > 0 && a.x < b.x + b.w && b.x < a.x + a.w && a.y < b.y + b.h && b.y < a.y + a.h;
export const containsPt = (r, x, y) => x >= r.x && x < r.x + r.w && y >= r.y && y < r.y + r.h;

export const isSolidTile = (t) => t === '#' || t === 'I';
export const kills = (t, hero) => (t === 'W' ? hero === 'flare' : t === 'L' ? hero === 'frost' : t === 'O');

export class Body {
  constructor(hero, x, y) {
    Object.assign(this, { hero, pos: { x, y }, vel: { dx: 0, dy: 0 }, onGround: false, facingRight: true, coyote: 0, buffer: 0,
      cutAllowed: false, cooldown: 0, alive: true, atDoor: false, pushing: false, airTime: 0 });
  }
  get rect() { return R(this.pos.x - HERO_W / 2, this.pos.y, HERO_W, HERO_H); }
}

export class World {
  constructor(level) {
    this.level = level;
    this.ts = level.tileSize; this.cols = level.width; this.rows = level.height;
    this.tiles = level.tiles.map((r) => r.split(''));
    this.frozen = new Map(); this.melted = new Set();
    this.plates = []; this.levers = []; this.gates = []; this.platforms = []; this.blocks = []; this.elementGates = []; this.fans = []; this.gems = [];
    this.time = 0; this.completed = false; this.events = [];
    this.doors = {};
    for (const h of HEROES) { const p = level.doors[h]; if (p) this.doors[h] = R(p.x * this.ts, (level.height - 2 - p.y) * this.ts, this.ts, this.ts * 2); }
    this.heroes = {};
    for (const h of HEROES) { const s = level.spawns[h] ?? { x: 1, y: level.height - 3 }; this.heroes[h] = new Body(h, (s.x + 0.5) * this.ts, (level.height - 1 - s.y) * this.ts); }
    for (const g of level.gems) { const c = this.tileRect(g.x, g.y); this.gems.push({ hero: g.hero, rect: R(midX(c) - 8, midY(c) - 8, 16, 16), collected: false }); }
    for (const o of level.objects) this.addObject(o);
    this.updateSwitches(true);
  }

  addObject(o) {
    const ts = this.ts, x = o.x ?? 0, y = o.y ?? 0;
    switch (o.type) {
      case 'pressurePlate': { const w = (o.width ?? 1) * ts, b = this.tileRect(x, y); this.plates.push({ id: o.id, rect: R(b.x + 2, b.y, w - 4, 6), pressed: false }); break; }
      case 'lever': this.levers.push({ id: o.id, rect: inset(this.tileRect(x, y), 6, 0), on: false, touching: new Set() }); break;
      case 'gate': { const h = (o.height ?? 2) * ts, bottom = this.tileRect(x, y + (o.height ?? 2) - 1).y;
        this.gates.push({ id: o.id, rect: R(x * ts + 4, bottom, (o.width ?? 1) * ts - 8, h), openWhen: o.openWhen ?? [], open: false, amount: 0 }); break; }
      case 'movingPlatform': { const w = (o.width ?? 2) * ts;
        const from = o.from ? this.tileRect(o.from.x, o.from.y) : this.tileRect(x, y); const to = o.to ? this.tileRect(o.to.x, o.to.y) : from;
        this.platforms.push({ id: o.id, from: { x: from.x, y: from.y }, to: { x: to.x, y: to.y }, size: { w, h: 14 }, speed: (o.speed ?? 2) * ts,
          activeWhile: o.activeWhile ?? [], origin: { x: from.x, y: from.y + ts - 14 }, delta: { dx: 0, dy: 0 } }); break; }
      case 'pushBlock': { const r = this.tileRect(x, y); this.blocks.push({ id: o.id, origin: { x: r.x, y: r.y }, start: { x: r.x, y: r.y }, sinks: !!o.sinks, vy: 0 }); break; }
      case 'fireGate': case 'iceGate': { const h = (o.height ?? 2) * ts, bottom = this.tileRect(x, y + (o.height ?? 2) - 1).y;
        this.elementGates.push({ id: o.id, rect: R(x * ts, bottom, ts, h), allows: o.type === 'fireGate' ? 'flare' : 'frost' }); break; }
      case 'fan': { // (x, y) = bottom-left tile of the updraft (where a hero stands); it reaches `height` tiles up.
        const w = (o.width ?? 1) * ts, h = (o.height ?? 4) * ts, bottom = this.tileRect(x, y).y;
        this.fans.push({ id: o.id, rect: R(x * ts, bottom, w, h), activeWhile: o.activeWhile ?? [], liftsBlocks: !!o.liftsBlocks }); break; }
      default: break;
    }
  }

  tileRect(c, r) { return R(c * this.ts, (this.rows - 1 - r) * this.ts, this.ts, this.ts); }
  col(x) { return Math.floor(x / this.ts); }
  row(y) { return this.rows - 1 - Math.floor(y / this.ts); }
  key(c, r) { return r * this.cols + c; }
  tile(c, r) { return r < 0 || r >= this.rows || c < 0 || c >= this.cols ? '#' : this.tiles[r][c]; }
  isFrozen(c, r) { return this.frozen.has(this.key(c, r)); }
  frozenTimeLeft(c, r) { return this.frozen.get(this.key(c, r)) ?? 0; }
  tileSolid(c, r) { const t = this.tile(c, r); return isSolidTile(t) || (t === 'W' && this.isFrozen(c, r)); }
  blockRect(b) { return R(b.origin.x, b.origin.y, 32, 32); }
  platRect(p) { return R(p.origin.x, p.origin.y, p.size.w, p.size.h); }
  isActive(id) {
    const p = this.plates.find((q) => q.id === id); if (p) return p.pressed;
    const l = this.levers.find((q) => q.id === id); if (l) return l.on;
    return false;
  }
  fanOn(f) { return f.activeWhile.length === 0 || f.activeWhile.every((id) => this.isActive(id)); }

  solids(area, hero, excludingBlock = -1) {
    const out = [];
    const c0 = this.col(area.x), c1 = this.col(maxX(area) - 0.001), r0 = this.row(maxY(area) - 0.001), r1 = this.row(area.y);
    if (r0 <= r1 && c0 <= c1) for (let r = r0; r <= r1; r++) for (let c = c0; c <= c1; c++) if (this.tileSolid(c, r)) out.push({ rect: this.tileRect(c, r), kind: 'tile' });
    for (const g of this.gates) if (g.amount < 0.9 && hits(g.rect, area)) out.push({ rect: g.rect, kind: 'gate' });
    this.platforms.forEach((p, i) => { const pr = this.platRect(p); if (hits(pr, area)) out.push({ rect: pr, kind: 'platform' }); });
    this.blocks.forEach((b, i) => { const br = this.blockRect(b); if (i !== excludingBlock && hits(br, area)) out.push({ rect: br, kind: 'block' }); });
    for (const e of this.elementGates) if (e.allows !== hero && hits(e.rect, area)) out.push({ rect: e.rect, kind: 'elementGate' });
    return out;
  }

  step(dt, inputs) {
    if (this.completed) return;
    this.events = [];
    this.time += dt;
    this.movePlatforms(dt);
    this.carryRiders();
    for (const h of HEROES) { const b = this.heroes[h]; if (b.alive) this.stepHero(b, inputs[h] ?? {}, dt); }
    this.stepBlocks(dt);
    for (const h of HEROES) this.depenetrate(this.heroes[h]);
    this.tickFrozen(dt);
    this.checkHazards();
    this.collectGems();
    this.updateSwitches(false);
    this.animateGates(dt);
    this.checkDoors();
  }

  inFan(b) { const r = b.rect; return this.fans.some((f) => this.fanOn(f) && hits(f.rect, inset(r, 3, 0))); }

  stepHero(b, input, dt) {
    const moveX = input.moveX ?? 0;
    b.cooldown = Math.max(0, b.cooldown - dt);
    const accel = b.onGround ? Physics.groundAcceleration : Physics.airAcceleration;
    let speed = Physics.runSpeed;
    if (b.pushing) speed *= 0.65;
    if (this.inSafeLiquid(b)) speed *= 0.75;
    const target = Math.max(-1, Math.min(1, moveX)) * speed;
    const dv = accel * dt;
    if (b.vel.dx < target) b.vel.dx = Math.min(target, b.vel.dx + dv); else if (b.vel.dx > target) b.vel.dx = Math.max(target, b.vel.dx - dv);
    if (moveX > 0.1) b.facingRight = true; else if (moveX < -0.1) b.facingRight = false;
    if (input.jumpPressed) b.buffer = Physics.jumpBuffer;
    if (b.onGround) b.coyote = Physics.coyoteTime; else b.coyote -= dt;
    if (b.buffer > 0 && b.coyote > 0) {
      b.vel.dy = Physics.jumpVelocity; b.buffer = 0; b.coyote = 0; b.onGround = false; b.cutAllowed = true;
      this.events.push({ type: 'jumped', hero: b.hero });
    }
    b.buffer = Math.max(0, b.buffer - dt);
    if (b.cutAllowed && !input.jumpHeld && b.vel.dy > 0) { b.vel.dy *= Physics.jumpCutMultiplier; b.cutAllowed = false; }
    if (b.vel.dy <= 0) b.cutAllowed = false;
    const gravity = Physics.gravity * (this.inSafeLiquid(b) ? 0.8 : 1);
    b.vel.dy = Math.max(-Physics.maxFallSpeed, b.vel.dy - gravity * dt);
    // Updrafts lift a hero who is off the ground (standing in one does nothing; jump into it).
    if (!b.onGround && this.inFan(b)) { b.vel.dy = Math.min(Fan.maxRise, b.vel.dy + Fan.lift * dt); b.cutAllowed = false; }
    if (input.powerPressed && b.cooldown <= 0) this.usePower(b.hero);
    const wasGround = b.onGround;
    this.moveHorizontal(b, b.vel.dx * dt);
    this.moveVertical(b, b.vel.dy * dt);
    if (b.onGround && !wasGround && b.airTime > 0.12) this.events.push({ type: 'landed', hero: b.hero });
    b.airTime = b.onGround ? 0 : b.airTime + dt;
  }

  moveHorizontal(b, dx) {
    if (dx === 0) { b.pushing = false; return; }
    let r = off(b.rect, dx, 0);
    b.pushing = false;
    this.blocks.forEach((blk, i) => {
      if (hits(this.blockRect(blk), inset(r, 0, 2))) {
        const br = this.blockRect(blk);
        const want = dx > 0 ? maxX(r) - br.x : r.x - maxX(br);
        if (b.onGround || this.inFan(b)) { this.moveBlock(i, want); b.pushing = true; }   // held up by an updraft counts as standing
      }
    });
    const probe = inset(r, 0, 0.5);
    for (const s of this.solids(probe, b.hero)) {
      if (!hits(s.rect, inset(r, 0, 0.5))) continue;
      if (dx > 0) r.x = Math.min(r.x, s.rect.x - r.w); else r.x = Math.max(r.x, maxX(s.rect));
      if (s.kind === 'block') b.pushing = true;
      b.vel.dx = 0;
    }
    b.pos.x = midX(r);
  }

  moveVertical(b, dy) {
    let r = off(b.rect, 0, dy);
    b.onGround = false;
    for (const s of this.solids(inset(r, 0.5, 0), b.hero)) {
      if (!hits(s.rect, inset(r, 0.5, 0))) continue;
      if (dy < 0) { r.y = Math.max(r.y, maxY(s.rect)); b.onGround = true; } else if (dy > 0) { r.y = Math.min(r.y, s.rect.y - r.h); }
      b.vel.dy = 0;
    }
    b.pos.y = r.y;
  }

  moveBlock(i, dx) {
    const blk = this.blocks[i];
    let r = off(this.blockRect(blk), dx, 0);
    for (const s of this.solids(inset(r, 0, 1), null, i)) {
      if (!hits(s.rect, inset(r, 0, 1))) continue;
      if (dx > 0) r.x = Math.min(r.x, s.rect.x - r.w); else r.x = Math.max(r.x, maxX(s.rect));
    }
    const moved = r.x - blk.origin.x;
    blk.origin.x = r.x;
    return moved;
  }

  stepBlocks(dt) {
    this.blocks.forEach((blk, i) => {
      blk.vy = Math.max(-Physics.maxFallSpeed, blk.vy - Physics.gravity * dt);
      // World 3 (designer R5): a fan marked liftsBlocks carries push blocks up its column, slower than heroes.
      const br = this.blockRect(blk);
      const lifter = this.fans.find((f) => f.liftsBlocks && this.fanOn(f) && hits(f.rect, inset(br, 3, 0)));
      if (lifter) {
        blk.vy = Math.min(Fan.maxRise * 0.6, blk.vy + Fan.lift * dt);
        // Drift to the middle of the column (120 pt/s) so the block rises cleanly through a 1-tile gap.
        const cx = lifter.rect.x + (lifter.rect.w - br.w) / 2;
        if (blk.vy > 20) blk.origin.x += Math.max(-2, Math.min(2, cx - blk.origin.x));   // only while rising: a hero can push it out at the top
      }
      let r = off(br, 0, blk.vy * dt);
      for (const s of this.solids(inset(r, 1, 0), null, i)) {
        if (!hits(s.rect, inset(r, 1, 0))) continue;
        if (blk.vy < 0) r.y = Math.max(r.y, maxY(s.rect)); else r.y = Math.min(r.y, s.rect.y - r.h);
        blk.vy = 0;
      }
      blk.origin.y = r.y;
      // A box that sinks into water, lava or ooze pops back to where it started, so a
      // misplaced push can never soft-lock the level.
      const c = this.col(blk.origin.x + 16);
      const rr = this.row(blk.origin.y + 16);
      const t = this.tile(c, rr);
      if (!blk.sinks && ((t === 'W' && !this.isFrozen(c, rr)) || t === 'L' || t === 'O')) {
        blk.origin = { x: blk.start.x, y: blk.start.y }; blk.vy = 0; this.blockResets = (this.blockResets || 0) + 1;
      }
    });
  }

  movePlatforms(dt) {
    for (const p of this.platforms) {
      const active = p.activeWhile.length === 0 ? true : p.activeWhile.every((id) => this.isActive(id));
      const t0 = active ? p.to : p.from;
      const tx = t0.x, ty = t0.y + this.ts - p.size.h;
      const dx = tx - p.origin.x, dy = ty - p.origin.y;
      const dist = Math.hypot(dx, dy), stepLen = p.speed * dt;
      const mv = dist <= stepLen ? { dx, dy } : { dx: (dx / dist) * stepLen, dy: (dy / dist) * stepLen };
      p.origin.x += mv.dx; p.origin.y += mv.dy; p.delta = mv;
    }
  }

  carryRiders() {
    for (const p of this.platforms) {
      if (p.delta.dx === 0 && p.delta.dy === 0) continue;
      const before = off(this.platRect(p), -p.delta.dx, -p.delta.dy);
      for (const h of HEROES) {
        const b = this.heroes[h]; if (!b.alive) continue;
        const r = b.rect;
        if (Math.abs(r.y - maxY(before)) < 2 && maxX(r) > before.x + 1 && r.x < maxX(before) - 1) { b.pos.x += p.delta.dx; b.pos.y += p.delta.dy; }
      }
      for (const blk of this.blocks) {
        const r = this.blockRect(blk);
        if (Math.abs(r.y - maxY(before)) < 2 && maxX(r) > before.x + 1 && r.x < maxX(before) - 1) { blk.origin.x += p.delta.dx; blk.origin.y += p.delta.dy; }
      }
    }
  }

  depenetrate(b) {
    for (let k = 0; k < 3; k++) {
      const r = b.rect, ri = inset(r, 1, 1);
      const s = this.solids(ri, b.hero).find((q) => hits(q.rect, ri));
      if (!s) return;
      const up = maxY(s.rect) - r.y, down = maxY(r) - s.rect.y, left = maxX(r) - s.rect.x, right = maxX(s.rect) - r.x;
      const m = Math.min(up, down, left, right);
      if (m === up) { b.pos.y += up; b.vel.dy = Math.max(0, b.vel.dy); b.onGround = true; }
      else if (m === right) b.pos.x += right;
      else if (m === left) b.pos.x -= left;
      else { b.pos.y -= down; b.vel.dy = Math.min(0, b.vel.dy); }
    }
  }

  inSafeLiquid(b) {
    const r = inset(b.rect, 4, 4); const c = this.col(midX(r)), rr = this.row(midY(r)); const t = this.tile(c, rr);
    return (t === 'W' && b.hero === 'frost' && !this.isFrozen(c, rr)) || (t === 'L' && b.hero === 'flare');
  }

  usePower(hero) {
    const b = this.heroes[hero]; if (!b || !b.alive) return false;
    b.cooldown = hero === 'frost' ? Powers.freezeCooldown : Powers.heatPulseCooldown;
    const hit = hero === 'frost' ? this.freeze(b.pos) : this.heat({ x: b.pos.x, y: b.pos.y + HERO_H / 2 });
    this.events.push({ type: 'power', hero, hit });
    return hit;
  }

  isSurface(c, r) { return this.tile(c, r) === 'W' && this.tile(c, r - 1) !== 'W'; }

  freeze(p) {
    const hc = this.col(p.x), hr = this.row(p.y + 1);
    const seeds = [];
    for (let dc = -Powers.freezeRadiusTiles; dc <= Powers.freezeRadiusTiles; dc++) for (let dr = -1; dr <= 5; dr++) if (this.isSurface(hc + dc, hr + dr)) seeds.push([hc + dc, hr + dr]);
    if (!seeds.length) return false;
    const done = new Set();
    for (const [sc, sr] of seeds) for (const dir of [-1, 1]) {
      let c = sc, n = 0;
      while (this.isSurface(c, sr) && n <= Powers.freezeSpreadTiles) {
        const k = this.key(c, sr);
        if (!done.has(k)) {
          done.add(k);
          const rect = this.tileRect(c, sr);
          const occupied = HEROES.some((h) => this.heroes[h].alive && hits(inset(this.heroes[h].rect, 2, 2), rect));
          if (!occupied) this.frozen.set(k, Powers.freezeDuration);
        }
        c += dir; n++;
      }
    }
    return true;
  }

  heat(p) {
    const hc = this.col(p.x), hr = this.row(p.y), radius = Powers.heatPulseRadiusTiles;
    let hit = false; const stack = [];
    for (let dc = -radius; dc <= radius; dc++) for (let dr = -radius; dr <= radius; dr++) if (this.tile(hc + dc, hr + dr) === 'I') stack.push([hc + dc, hr + dr]);
    let count = 0;
    while (count < 40 && stack.length) {
      const [c, r] = stack.pop();
      if (this.tile(c, r) !== 'I') continue;
      this.tiles[r][c] = '.'; this.melted.add(this.key(c, r)); hit = true; count++;
      for (const [dc, dr] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) if (this.tile(c + dc, r + dr) === 'I') stack.push([c + dc, r + dr]);
    }
    for (const k of [...this.frozen.keys()]) {
      const c = k % this.cols, r = Math.floor(k / this.cols);
      if (Math.abs(c - hc) <= radius + 1 && Math.abs(r - hr) <= radius + 1) { this.frozen.delete(k); hit = true; }
    }
    return hit;
  }

  tickFrozen(dt) {
    for (const [k, v] of [...this.frozen]) { const left = v - dt; if (left > 0) this.frozen.set(k, left); else this.frozen.delete(k); }
  }

  checkHazards() {
    for (const h of HEROES) {
      const b = this.heroes[h]; if (!b.alive) continue;
      const r = inset(b.rect, 4, 3);
      const c0 = this.col(r.x), c1 = this.col(maxX(r)), r0 = this.row(maxY(r)), r1 = this.row(r.y);
      if (r0 > r1) continue;
      let dead = false;
      for (let rr = r0; rr <= r1; rr++) for (let c = c0; c <= c1; c++) {
        const t = this.tile(c, rr);
        if (kills(t, h) && !this.isFrozen(c, rr)) {
          const tr = this.tileRect(c, rr); const depth = t === 'O' ? 2 : 8;
          if (r.y < maxY(tr) - depth || !this.isSurface(c, rr)) dead = true;
        }
      }
      if (b.pos.y < -this.ts) dead = true;
      if (dead) { b.alive = false; this.events.push({ type: 'died', hero: h }); }
    }
  }

  collectGems() {
    this.gems.forEach((g, i) => {
      if (g.collected) return;
      const b = this.heroes[g.hero];
      if (b.alive && hits(b.rect, g.rect)) { g.collected = true; this.events.push({ type: 'gem', hero: g.hero, index: i }); }
    });
  }

  updateSwitches(initial) {
    const bodies = HEROES.map((h) => this.heroes[h]).filter((b) => b.alive);
    for (const p of this.plates) {
      const zone = inset(p.rect, 0, -3);
      const pressed = bodies.some((b) => hits(b.rect, zone)) || this.blocks.some((blk) => hits(inset(this.blockRect(blk), 2, 0), zone));
      if (pressed !== p.pressed) { p.pressed = pressed; if (!initial) this.events.push({ type: 'plate', id: p.id, on: pressed }); }
    }
    for (const l of this.levers) {
      const touching = new Set(bodies.filter((b) => hits(b.rect, l.rect)).map((b) => b.hero));
      if (!initial && [...touching].some((h) => !l.touching.has(h))) { l.on = !l.on; this.events.push({ type: 'lever', id: l.id, on: l.on }); }
      l.touching = touching;
    }
    for (const g of this.gates) {
      const open = g.openWhen.length === 0 ? false : g.openWhen.every((id) => this.isActive(id));
      if (open !== g.open) { g.open = open; if (!initial) this.events.push({ type: 'gate', id: g.id, open }); }
    }
  }

  animateGates(dt) {
    for (const g of this.gates) {
      const target = g.open ? 1 : 0, s = dt * 4;
      if (g.amount < target) g.amount = Math.min(target, g.amount + s); else if (g.amount > target) g.amount = Math.max(target, g.amount - s);
    }
  }

  checkDoors() {
    let all = true;
    for (const h of HEROES) {
      const b = this.heroes[h], door = this.doors[h];
      if (!door) { all = false; continue; }
      const at = b.alive && b.onGround && containsPt(inset(door, 2, 0), b.pos.x, b.pos.y + 4);
      if (at !== b.atDoor) { b.atDoor = at; this.events.push({ type: 'atDoor', hero: h, at }); }
      if (!at) all = false;
    }
    if (all && !this.completed) { this.completed = true; this.events.push({ type: 'completed' }); }
  }

  heroTile(h) { const b = this.heroes[h]; return { x: this.col(b.pos.x), y: this.row(b.pos.y + 1) }; }
}
