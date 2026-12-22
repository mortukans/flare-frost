#!/usr/bin/env node
/**
 * Replace the App Store screenshots for a version with the PNGs in a folder.
 *   node tools/asc/screenshots.mjs 1.0.0 <dir> APP_IPHONE_67|APP_IPAD_PRO_3GEN_129
 * Uploads every *.png in <dir>, sorted by name. iPhone: 2868x1320 (6.9"), iPad: 2752x2064 (13").
 */
import { readFileSync, writeFileSync, readdirSync } from 'node:fs';
import { execFileSync } from 'node:child_process';
import os from 'node:os';
import path from 'node:path';
import { createHash } from 'node:crypto';
import { asc } from './client.mjs';
const APP_ID = '6849672814';
const ver = process.argv[2];
const dir = process.argv[3];
const DISPLAY = process.argv[4] ?? 'APP_IPHONE_67';
if (!ver || !dir) throw new Error('usage: screenshots.mjs <ver> <dir> [display]');
const FILES = readdirSync(dir).filter(f => f.endsWith('.png')).sort();

const v = await asc('GET', `/apps/${APP_ID}/appStoreVersions?filter[versionString]=${ver}&filter[platform]=IOS&limit=1`);
if (!v.data[0]) throw new Error(`no version ${ver}`);
const locs = await asc('GET', `/appStoreVersions/${v.data[0].id}/appStoreVersionLocalizations`);
const loc = locs.data.find((l) => l.attributes.locale === 'en-US') ?? locs.data[0];

const sets = await asc('GET', `/appStoreVersionLocalizations/${loc.id}/appScreenshotSets`);
let set = sets.data.find((s) => s.attributes.screenshotDisplayType === DISPLAY);
if (!set) {
  set = (await asc('POST', '/appScreenshotSets', { data: { type: 'appScreenshotSets', attributes: { screenshotDisplayType: DISPLAY }, relationships: { appStoreVersionLocalization: { data: { type: 'appStoreVersionLocalizations', id: loc.id } } } } })).data;
  console.log('created', DISPLAY, 'set');
}

const old = await asc('GET', `/appScreenshotSets/${set.id}/appScreenshots`);
for (const s of old.data) { await asc('DELETE', `/appScreenshots/${s.id}`); console.log('deleted old', s.attributes.fileName ?? s.id); }

const ids = [];
for (const name of FILES) {
  const bytes = readFileSync(path.resolve(dir, name));
  const create = await asc('POST', '/appScreenshots', { data: { type: 'appScreenshots', attributes: { fileName: name, fileSize: bytes.length }, relationships: { appScreenshotSet: { data: { type: 'appScreenshotSets', id: set.id } } } } });
  const sid = create.data.id;
  for (const op of create.data.attributes.uploadOperations) {
    const headers = Object.fromEntries((op.requestHeaders ?? []).map((h) => [h.name, h.value]));
    const chunk = bytes.subarray(op.offset, op.offset + op.length);
    // Node's fetch stalls on Apple's object storage; curl does not.
    const tmp = path.join(os.tmpdir(), `asc-shot-${process.pid}.bin`);
    writeFileSync(tmp, chunk);
    const hdrs = Object.entries(headers).flatMap(([k, v]) => ['-H', `${k}: ${v}`]);
    const code = execFileSync('curl', ['-s', '-m', '300', '--retry', '3', '-o', os.devNull, '-w', '%{http_code}', '-X', op.method, ...hdrs, '--data-binary', '@' + tmp, op.url]).toString();
    if (code !== '200') throw new Error(`upload ${name} chunk → ${code}`);
  }
  const md5 = createHash('md5').update(bytes).digest('hex');
  await asc('PATCH', `/appScreenshots/${sid}`, { data: { type: 'appScreenshots', id: sid, attributes: { uploaded: true, sourceFileChecksum: md5 } } });
  console.log('uploaded', name, `(${bytes.length} B)`);
  ids.push(sid);
}

await asc('PATCH', `/appScreenshotSets/${set.id}/relationships/appScreenshots`, { data: ids.map((id) => ({ type: 'appScreenshots', id })) });
console.log(`ordered ${ids.length} screenshots in ${DISPLAY}`);
