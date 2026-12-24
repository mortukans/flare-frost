// JS copy of ControlGeometry + LevelFrame (app/FlareFrost/Core/ControlGeometry.swift) and of the unit test
// testControlsNeverCoverAnythingInteractiveOnAnyDevice, so level layouts can be checked without a Mac.
// Usage: node tools/control-check.mjs [level ids...]   (exit code 1 if anything is covered)
// Covers: spawns, doors (+ half a tile around them, R4-8), gems, plates, levers, blocks, pools in the bottom
// rows (+1 tile each side, R3-11), and fans: housing and the whole air column (R5-5).
import { readdirSync, readFileSync } from 'node:fs';

const dir = 'app/FlareFrost/Resources/Levels';
const devices = [
  ['iPhone SE', 667, 375, [0, 0, 0, 0], 1],
  ['iPhone 17 Pro', 874, 402, [0, 62, 20, 62], 1],
  ['iPhone 17 Pro Max', 956, 440, [0, 62, 20, 62], 1],
  ['iPad 11-inch', 1180, 820, [0, 0, 20, 0], 1.3],
  ['iPad Pro 13-inch', 1376, 1032, [0, 0, 20, 0], 1.3],
];

function frame(sw, sh, safe, k, cols, rows, ts = 32) {
  const [st, sl, sb, sr] = safe;
  const fit = { top: 62 * k + st, left: Math.max(sl, 8), bottom: Math.max(sb, 4), right: Math.max(sr, 8) };
  const worldW = cols * ts, worldH = rows * ts;
  const w = Math.max(1, sw - fit.left - fit.right), h = Math.max(1, sh - fit.top - fit.bottom);
  const scale = Math.min(w / worldW, h / worldH);
  const x = fit.left + (w - worldW * scale) / 2;
  let yb = fit.bottom + (h - worldH * scale) / 2;
  const centred = (sh - worldH * scale) / 2;
  if (centred > yb && centred + worldH * scale <= sh - fit.top) yb = centred;
  const y = sh - yb - worldH * scale;
  return { x, y, tile: ts * scale, cols, rows };
}

function controls(sw, sh, f, leftHanded, uiScale) {
  const zoneTop = f.y + (f.rows - 4) * f.tile;
  const rightX = f.x + (f.cols - 6) * f.tile;
  const leftW = f.x + 5 * f.tile;
  const zoneW = leftHanded ? leftW : sw - rightX, zoneH = sh - zoneTop;
  const padX = 16, padY = 8, j = 96, p = 76;
  const gap = (j + p) / 2 + 6;
  const jc = { x: -j / 2, y: -j / 2 }, pc = { x: jc.x - gap * 0.92, y: jc.y - gap * 0.36 };
  const needW = -(pc.x - p / 2), needH = Math.max(-(jc.y - j / 2), -(pc.y - p / 2));
  const u = Math.max(0.5, Math.min(uiScale, (zoneW - padX) / needW, (zoneH - padY) / needH));
  const cx = sw - padX, cy = sh - padY;
  const m = (pt) => (leftHanded ? { x: sw - pt.x, y: pt.y } : pt);
  return [
    { c: m({ x: cx + jc.x * u, y: cy + jc.y * u }), d: j * u, name: 'Jump' },
    { c: m({ x: cx + pc.x * u, y: cy + pc.y * u }), d: p * u, name: 'Power' },
  ];
}

const hits = (ctl, r) => {
  const cx = Math.min(Math.max(ctl.c.x, r.x), r.x + r.w), cy = Math.min(Math.max(ctl.c.y, r.y), r.y + r.h);
  const dx = ctl.c.x - cx, dy = ctl.c.y - cy;
  return dx * dx + dy * dy < (ctl.d / 2) ** 2;
};

export function things(l, f) {
  const tr = (x, y, w = 1, h = 1) => ({ x: f.x + x * f.tile, y: f.y + y * f.tile, w: w * f.tile, h: h * f.tile });
  const out = [];
  for (const h of ['flare', 'frost']) {
    const s = l.spawns[h], d = l.doors[h];
    out.push([`${h} spawn`, tr(s.x, s.y)]);
    out.push([`${h} door`, tr(d.x - 0.5, d.y - 0.5, 2, 3)]);
  }
  for (const g of l.gems) out.push([`gem ${g.x},${g.y}`, tr(g.x, g.y)]);
  for (const o of l.objects) {
    if (['pressurePlate', 'lever', 'pushBlock'].includes(o.type)) out.push([o.id, tr(o.x, o.y, o.width ?? 1)]);
    if (o.type === 'fan') {
      const w = o.width ?? 1, h = o.height ?? 4;
      out.push([`${o.id} (fan)`, tr(o.x, o.y - h + 1, w, h)]);
    }
  }
  l.tiles.forEach((row, y) => { if (y >= l.height - 4) [...row].forEach((c, x) => { if ('WLO'.includes(c)) out.push([`${c} at ${x},${y}`, tr(x - 1, y, 3)]); }); });
  return out;
}

const want = process.argv.slice(2);
let bad = 0;
const files = readdirSync(dir).filter((f) => f.endsWith('.json')).sort();
for (const file of files) {
  const l = JSON.parse(readFileSync(`${dir}/${file}`, 'utf8'));
  if (want.length && !want.includes(l.id)) continue;
  if (l.height > 14) continue;   // tall levels scroll: the camera keeps the player above the buttons
  const problems = new Set();
  for (const [name, sw, sh, safe, k] of devices) for (const lh of [false, true]) {
    const f = frame(sw, sh, safe, k, l.width, l.height);
    const ctl = controls(sw, sh, f, lh, k);
    for (const [what, r] of things(l, f)) for (const c of ctl) if (hits(c, r)) problems.add(`${name}${lh ? ' LH' : ''}: ${c.name} covers ${what}`);
  }
  if (problems.size) { bad++; console.log(`✗ ${l.id}\n   ` + [...problems].join('\n   ')); }
}
console.log(bad ? `${bad} level(s) with something under a control` : 'controls clear on every device');
process.exit(bad ? 1 : 0);
