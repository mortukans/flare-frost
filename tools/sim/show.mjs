// Prints a level with spawns (f/r), doors (F/R), gems (*), objects (P plate, V lever, G gate, B block, = lift path ends, E/C fire/ice gate, ^ fan).
import { readFileSync } from 'node:fs';
for (const id of process.argv.slice(2)) {
  const l = JSON.parse(readFileSync(`app/FlareFrost/Resources/Levels/${id}.json`, 'utf8'));
  const g = l.tiles.map((r) => r.split(''));
  const put = (x, y, ch) => { if (g[y] && g[y][x] !== undefined) g[y][x] = ch; };
  for (const o of l.objects) {
    if (o.type === 'pressurePlate') for (let i = 0; i < (o.width ?? 1); i++) put(o.x + i, o.y, 'P');
    if (o.type === 'lever') put(o.x, o.y, 'V');
    if (o.type === 'pushBlock') put(o.x, o.y, 'B');
    if (o.type === 'gate' || o.type === 'fireGate' || o.type === 'iceGate') for (let i = 0; i < (o.height ?? 2); i++) put(o.x, o.y + i, o.type === 'gate' ? 'G' : o.type === 'fireGate' ? 'E' : 'C');
    if (o.type === 'movingPlatform') { for (let i = 0; i < (o.width ?? 2); i++) { put(o.from.x + i, o.from.y, '='); put(o.to.x + i, o.to.y, '-'); } }
    if (o.type === 'fan') for (let j = 0; j < (o.height ?? 4); j++) for (let i = 0; i < (o.width ?? 1); i++) put(o.x + i, o.y - j, '^');
  }
  for (const gm of l.gems) put(gm.x, gm.y, '*');
  put(l.spawns.flare.x, l.spawns.flare.y, 'f'); put(l.spawns.frost.x, l.spawns.frost.y, 'r');
  put(l.doors.flare.x, l.doors.flare.y, 'F'); put(l.doors.frost.x, l.doors.frost.y, 'R');
  console.log(`${l.id} ${l.name}  (${l.objects.map((o) => o.id + ':' + o.type).join(', ')})`);
  console.log('    ' + Array.from({ length: l.width }, (_, i) => i % 10).join(''));
  g.forEach((r, y) => console.log(String(y).padStart(3) + ' ' + r.join('')));
}
