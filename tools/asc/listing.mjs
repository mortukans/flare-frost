// App Store listing for Flare & Frost 1.0.0 (idempotent: PATCHes whatever exists).
//   node tools/asc/listing.mjs   → text, categories, age rating, content rights, review details
// URLs are set only when the site answers, so a dead link never goes to review.
import { asc } from './client.mjs';

const APP = '6849672814';
const VERSION = '1.0.0';
const SITE = 'https://mortukans.github.io/flare-frost';
const LOCALE = 'en-US';

const SUBTITLE = 'Fire & ice co-op puzzle quest';
const PROMO = 'Two heroes, one temple. Melt ice, freeze water and pull levers together in 54 hand-made levels. Play online with a friend or solo with a buddy.';
const KEYWORDS = 'co-op,coop,two player,fire,ice,water,platformer,puzzle,temple,multiplayer,friends,buddy,levels,lava';
const DESCRIPTION = `Fire can't touch water. Ice can't touch lava. Together they can get through anything.

Flare walks through lava and melts ice. Frost freezes water into ice bridges and can't stand the heat. Each temple level needs both of them: one holds a plate while the other crosses, one freezes a lake into a bridge, the other melts the wall at the end. Get both heroes to their doors.

PLAY TOGETHER
• Online co-op with a friend: invite them, share a room code or quick-match through Game Center
• Send emotes while you play. No chat, no strangers' messages
• Or play solo: pick your hero and a buddy plays the other one, holds plates, waits for you and tells you what it's doing

54 HAND-MADE LEVELS
Four worlds that keep adding new ideas: Ember Ruins, Glacier Halls, Steam Works and Neon Depths. Plates, levers, gates, lifts, push blocks, updraft fans and timed freezes, each level a little trickier than the last.

STARS, GEMS AND SKINS
Earn up to three stars per level for finishing, collecting every gem and beating par time. Stars open new worlds; coins buy new looks for Flare and Frost.

A NEW LEVEL EVERY DAY
The daily challenge gives you one level to beat, solo or as a duo.

The game is free with ads: a full-screen ad after some finished levels, and optional short videos for a hint, a level skip or double coins. Online games never show ads. Optional purchases: coin packs, the Knight & Queen skin pack, and Flare & Frost Pro (no ads, free hints and skips, two Legendary skins). Pro renews automatically, monthly or yearly (with a 7-day free trial), until you cancel in your Apple Account settings at least 24 hours before renewal.

Terms of Use: https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
Privacy Policy: ${SITE}/privacy.html`;

const REVIEW_NOTES = `Flare & Frost is a co-op puzzle platformer. No account or sign-in is needed for solo play.

Main flow: first launch plays a short tutorial level (move with the left side of the screen, Jump and Power buttons on the right). Then Home > Play opens the world map > pick a level. Solo play: you control one hero and a computer buddy plays the other; "You play" in Settings switches heroes.

Online co-op uses Game Center (Home > Play online: invite a friend, room code or quick match). It needs two devices signed in to Game Center. Players can only exchange emotes, no free text. After an online game the results screen has "Block" for the partner (block + optional email report).

Ads: Google AdMob. A full-screen ad can show when leaving results after every 3rd finished level (at most once every 4 minutes); optional rewarded videos give a hint, a skip or double coins. The app asks for App Tracking Transparency permission after the consent step; in the EEA/UK/CH Google's consent form appears first. Settings > Ad privacy choices changes it.

Purchases: Home > Shop (coins: lv.flarefrost.coins.small/medium/large; Knight & Queen skins: lv.flarefrost.skins.knightqueen). Pro subscription (lv.flarefrost.pro.yearly with a 7-day free trial, lv.flarefrost.pro.monthly): tap PRO on Home, or Shop > Packs & coins > See Pro. Restore is on the Pro screen.`;

const app = (await asc('GET', `/apps/${APP}`)).data;
const siteUp = await fetch(`${SITE}/privacy.html`).then(r => r.ok).catch(() => false) && await fetch(`${SITE}/`).then(r => r.ok).catch(() => false);
console.log('site reachable:', siteUp);

let ver = (await asc('GET', `/apps/${APP}/appStoreVersions?filter[platform]=IOS&limit=5`)).data.find(v => v.attributes.appStoreState === 'PREPARE_FOR_SUBMISSION');
if (ver.attributes.versionString !== VERSION) {
  ver = (await asc('PATCH', `/appStoreVersions/${ver.id}`, { data: { type: 'appStoreVersions', id: ver.id, attributes: { versionString: VERSION } } })).data;
  console.log('version renamed to', VERSION);
}
await asc('PATCH', `/appStoreVersions/${ver.id}`, { data: { type: 'appStoreVersions', id: ver.id,
  attributes: { copyright: '2026 Mārtiņš Mortukāns', releaseType: 'MANUAL' } } });

const vl = (await asc('GET', `/appStoreVersions/${ver.id}/appStoreVersionLocalizations`)).data.find(l => l.attributes.locale === LOCALE);
const vAttrs = { description: DESCRIPTION, keywords: KEYWORDS, promotionalText: PROMO };
if (siteUp) { vAttrs.supportUrl = `${SITE}/`; vAttrs.marketingUrl = `${SITE}/`; }
await asc('PATCH', `/appStoreVersionLocalizations/${vl.id}`, { data: { type: 'appStoreVersionLocalizations', id: vl.id, attributes: vAttrs } });
console.log('version text set:', KEYWORDS.length, 'keyword chars,', DESCRIPTION.length, 'description chars');

const info = (await asc('GET', `/apps/${APP}/appInfos`)).data.find(i => (i.attributes.appStoreState ?? i.attributes.state) !== 'READY_FOR_DISTRIBUTION');
const il = (await asc('GET', `/appInfos/${info.id}/appInfoLocalizations`)).data.find(l => l.attributes.locale === LOCALE);
const iAttrs = { name: 'Flare & Frost', subtitle: SUBTITLE };
if (siteUp) iAttrs.privacyPolicyUrl = `${SITE}/privacy.html`;
await asc('PATCH', `/appInfoLocalizations/${il.id}`, { data: { type: 'appInfoLocalizations', id: il.id, attributes: iAttrs } });
await asc('PATCH', `/appInfos/${info.id}`, { data: { type: 'appInfos', id: info.id, relationships: {
  primaryCategory: { data: { type: 'appCategories', id: 'GAMES' } },
  primarySubcategoryOne: { data: { type: 'appCategories', id: 'GAMES_PUZZLE' } },
  primarySubcategoryTwo: { data: { type: 'appCategories', id: 'GAMES_ADVENTURE' } } } } });
console.log('subtitle + categories set (Games › Puzzle, Adventure)');

// Age rating: cartoon sled game, nothing objectionable → 4+. AdMob ads → advertising = true (Apple rejects a mismatch).
{
  const decl = (await asc('GET', `/appInfos/${info.id}/ageRatingDeclaration`)).data;
  const skip = ['kidsAgeBand', 'ageRatingOverride', 'ageRatingOverrideV2', 'koreaAgeRatingOverride', 'developerAgeRatingInfoUrl', 'gracRatingClassificationNumber'];
  const attrs = Object.fromEntries(Object.keys(decl.attributes).filter(k => !skip.includes(k)).map(k => [k, typeof decl.attributes[k] === 'boolean' ? (k === 'advertising') : 'NONE']));
  for (let t = 0; t < 40; t++) {
    try { await asc('PATCH', `/ageRatingDeclarations/${decl.id}`, { data: { type: 'ageRatingDeclarations', id: decl.id, attributes: attrs } }); console.log('age rating answered (4+, advertising yes)'); break; }
    catch (e) {
      const bools = [...e.message.matchAll(/attribute '(\w+)'\. Expected a BOOLEAN/g)].map(m => m[1]);
      if (!bools.length) { console.log('age rating:', e.message.slice(0, 300)); break; }
      for (const k of bools) attrs[k] = k === 'advertising';
    }
  }
}

try { await asc('PATCH', `/apps/${APP}`, { data: { type: 'apps', id: APP, attributes: { contentRightsDeclaration: 'DOES_NOT_USE_THIRD_PARTY_CONTENT' } } }); console.log('content rights set'); }
catch (e) { console.log('content rights:', e.message.slice(0, 200)); }

const uz = (await asc('GET', '/apps/6816056345/appStoreVersions?limit=1')).data[0];
const contact = (await asc('GET', `/appStoreVersions/${uz.id}/appStoreReviewDetail`)).data.attributes;
const rAttrs = { contactFirstName: contact.contactFirstName, contactLastName: contact.contactLastName, contactPhone: contact.contactPhone,
  contactEmail: contact.contactEmail, demoAccountRequired: false, notes: REVIEW_NOTES };
let rd = null;
try { rd = (await asc('GET', `/appStoreVersions/${ver.id}/appStoreReviewDetail`)).data; } catch { /* none yet */ }
if (rd) await asc('PATCH', `/appStoreReviewDetails/${rd.id}`, { data: { type: 'appStoreReviewDetails', id: rd.id, attributes: rAttrs } });
else await asc('POST', '/appStoreReviewDetails', { data: { type: 'appStoreReviewDetails', attributes: rAttrs, relationships: { appStoreVersion: { data: { type: 'appStoreVersions', id: ver.id } } } } });
console.log('review details + notes set');
