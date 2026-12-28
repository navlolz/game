// Draws the printed artwork for every packaged product into one picture (assets/labels.webp).
// Run: node tools/label_art/make_labels.js   (tile order must match TILES in scripts/world/item_art.gd)
const { chromium } = require('playwright');
const path = require('path'), fs = require('fs');
const font = (f, n) => `@font-face{font-family:${n};src:url(data:font/woff2;base64,${fs.readFileSync(path.join(__dirname, '../town_art/fonts', f + '.woff2')).toString('base64')})}`;
const T = 256, COLS = 10, ROWS = 8;

// ---------- little drawings (all fit a 200 x 120 box) ----------
let uid = 0;
const grad = (a, b, v = 1) => { const i = 'g' + (uid++); return [`<linearGradient id="${i}" x1="0" y1="0" x2="${v ? 0 : 1}" y2="${v ? 1 : 0}"><stop offset="0" stop-color="${a}"/><stop offset="1" stop-color="${b}"/></linearGradient>`, `url(#${i})`]; };
function fish(x, y, s, a, b, fin, o = {}) {
  const [d, f] = grad(a, b); const [d2, f2] = grad(fin, b);
  const h = o.h || 26;
  let st = '';
  for (const [sx, w] of o.stripes || []) st += `<path d="M${sx} ${-h} Q${sx + 7} 0 ${sx} ${h}" stroke="${o.sc}" stroke-width="${w}" fill="none"/>`;
  if (o.line) st += `<path d="M-44 -4 Q0 -14 40 -3" stroke="${o.line}" stroke-width="7" fill="none"/>`;
  const c = 'c' + (uid++);
  const body = `M-50 0 Q-30 ${-h} 5 ${-h} Q36 ${-h * .8} 48 -5 L48 5 Q36 ${h * .8} 5 ${h} Q-30 ${h} -50 0Z`;
  return `<g transform="translate(${x} ${y}) scale(${s})"><defs>${d}${d2}<clipPath id="${c}"><path d="${body}"/></clipPath></defs>
  <path d="M44 0 Q62 ${-(o.t || 30)} 88 ${-(o.t || 30)} Q74 0 88 ${o.t || 30} Q62 ${o.t || 30} 44 0Z" fill="${f2}"/>
  <path d="M-16 ${-h + 3} Q4 ${-h - (o.d || 18)} 34 ${-h - (o.d || 18) * .6} L32 ${-h * .6}Z" fill="${f2}"/><path d="M-6 ${h - 3} Q8 ${h + 16} 26 ${h + 12} L26 ${h * .6}Z" fill="${f2}"/>
  <path d="${body}" fill="${f}"/><g clip-path="url(#${c})">${st}<path d="M-50 -8 Q0 ${-h - 6} 48 -10 L48 -${h} L-50 -${h}Z" fill="#fff" opacity=".25"/><path d="M-28 -18 Q-19 0 -28 18" stroke="#0003" stroke-width="2.5" fill="none"/></g>
  <path d="M-14 6 Q4 4 8 18 Q-6 18 -14 6Z" fill="${fin}" opacity=".85"/><circle cx="-37" cy="-5" r="5.6" fill="#fff"/><circle cx="-38" cy="-5" r="3.6" fill="#111"/><circle cx="-39.4" cy="-6.6" r="1.2" fill="#fff"/></g>`;
}
const neon = (x, y, s) => fish(x, y, s, '#e9f3ff', '#d3301f', '#ff8a6a', { line: '#19c8ff', h: 18, t: 20, d: 12 });
const gold = (x, y, s) => fish(x, y, s, '#ffb52e', '#f2570f', '#ff8a2b', { h: 32, t: 38, d: 22 });
const clown = (x, y, s) => fish(x, y, s, '#ff9a2e', '#f0560c', '#ff7a14', { h: 28, t: 22, stripes: [[-24, 9], [6, 11], [36, 7]], sc: '#fff' });
const tang = (x, y, s) => fish(x, y, s, '#2f7dff', '#0d2fa8', '#ffd21a', { h: 38, t: 26, stripes: [[14, 6]], sc: '#0a1450' });
const cich = (x, y, s) => fish(x, y, s, '#ffd83d', '#3a7bff', '#5ab4ff', { h: 33, t: 24, stripes: [[-14, 7], [4, 7], [22, 7]], sc: '#1c2f7a' });
const betta = (x, y, s) => fish(x, y, s, '#b13cff', '#e0208c', '#ff5ab8', { h: 20, t: 52, d: 40 });
const pellets = (c, n = 26, r = 5) => { let o = ''; for (let i = 0; i < n; i++) { const x = 12 + (i * 53 % 178), y = 100 - (i * 29 % 34); o += `<circle cx="${x}" cy="${y}" r="${r}" fill="${c}"/><circle cx="${x - 1.5}" cy="${y - 1.5}" r="${r * .4}" fill="#fff8"/>`; } return o; };
const flakes = cs => { let o = ''; for (let i = 0; i < 26; i++) { const x = 8 + (i * 47 % 184), y = 82 + (i * 31 % 34); o += `<path d="M${x} ${y} l9 -5 l8 4 l-3 8 l-10 2z" fill="${cs[(i * 7 + (i >> 2) + (i >> 3)) % cs.length]}" stroke="#0002"/>`; } return o; };
const shrimp = (x, y, s, c = '#ff8f75') => `<g transform="translate(${x} ${y}) scale(${s})"><path d="M-34 -6 Q-30 -26 0 -24 Q32 -20 30 8 Q28 22 12 26 L4 20 Q18 14 14 2 Q6 -8 -14 2 Z" fill="${c}"/><g stroke="#0003" stroke-width="2" fill="none"><path d="M-8 -24 L-10 -1M4 -23 L4 -3M16 -17 L12 0M27 -7 L15 6M29 8 L16 12"/></g><path d="M12 26 l-10 8 l14 2 l6 -8z" fill="${c}"/><path d="M-32 -8 Q-60 -24 -66 -10M-32 -6 Q-54 -2 -62 10" stroke="${c}" stroke-width="2" fill="none"/><circle cx="-26" cy="-12" r="3" fill="#111"/><g stroke="${c}" stroke-width="2.5"><path d="M-14 0 l-6 12M-6 -2 l-4 13M2 -4 l0 13"/></g></g>`;
const worms = () => { let o = ''; for (let i = 0; i < 16; i++) { const x = 20 + (i * 37 % 150), y = 40 + (i * 23 % 60); o += `<path d="M${x} ${y} q8 -14 16 0 t16 2" stroke="${i % 2 ? '#c81f2c' : '#7e0d18'}" stroke-width="5" stroke-linecap="round" fill="none"/>`; } return o; };
const shark = `<g><path d="M8 66 Q50 34 120 48 L176 26 L166 58 L186 84 L150 70 Q90 92 30 80 Z" fill="#6d8396"/><path d="M8 66 Q40 74 80 78 Q120 80 150 70 Q90 92 30 80Z" fill="#eef3f6"/><path d="M84 46 L104 16 L116 48Z" fill="#5c7183"/><path d="M80 72 L74 104 L104 74Z" fill="#5c7183"/><circle cx="34" cy="60" r="3.5" fill="#111"/><path d="M56 54 l-2 14M63 53 l-2 15M70 52 l-2 16" stroke="#3b4c5a" stroke-width="2.5"/></g>`;
const box = (x, y, w, h, c1, c2, r = 4, ex = '') => { const [d, f] = grad(c1, c2); return `<defs>${d}</defs><rect x="${x}" y="${y}" width="${w}" height="${h}" rx="${r}" fill="${f}" ${ex}/>`; };
const bub = (l) => l.map(([x, y, r]) => `<circle cx="${x}" cy="${y}" r="${r}" fill="#fff5" stroke="#fff" stroke-width="1.4"/>`).join('');
const plant = (x, y, s, c = '#2faa4a') => `<g transform="translate(${x} ${y}) scale(${s})" fill="none" stroke-linecap="round">${[-28, -15, -4, 7, 18, 30].map((a, i) => `<path d="M0 0 Q${a * .4} ${-30 - i % 3 * 6} ${a * 1.5} ${-60 - (i * 17 % 22)}" stroke="${c}" stroke-width="8"/><path d="M0 0 Q${a * .4} ${-30 - i % 3 * 6} ${a * 1.5} ${-60 - (i * 17 % 22)}" stroke="#ffffff40" stroke-width="1.6"/>`).join('')}</g>`;
const coral = (x, y, s, c = '#ff6fa8') => `<g transform="translate(${x} ${y}) scale(${s})" stroke="${c}" stroke-linecap="round" fill="none"><path d="M0 0 V-26M0 -18 L-20 -42M0 -24 L16 -48M-20 -42 L-32 -58M-20 -42 L-14 -64M16 -48 L8 -70M16 -48 L32 -62" stroke-width="10"/></g>`;
const ledbar = (c, rgb) => `${box(14, 26, 172, 20, '#4a525c', '#14181d', 5)}${[...Array(12)].map((_, i) => `<circle cx="${26 + i * 13.5}" cy="44" r="4" fill="${rgb ? ['#ff4040', '#40ff60', '#4a7bff'][i % 3] : c}"/>`).join('')}<defs><linearGradient id="ray${uid}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${rgb ? '#c56bff' : c}" stop-opacity=".85"/><stop offset="1" stop-color="${c}" stop-opacity="0"/></linearGradient></defs><path d="M20 49 H180 L198 118 H2Z" fill="url(#ray${uid++})"/>`;
const heater = `<g transform="rotate(18 100 60)">${box(84, 0, 32, 28, '#333', '#0a0a0a', 6)}<circle cx="100" cy="12" r="5" fill="#ff5030"/><rect x="87" y="28" width="26" height="86" rx="12" fill="#ffffff70" stroke="#fff" stroke-width="2"/>${[...Array(9)].map((_, i) => `<path d="M91 ${50 + i * 6} l18 4" stroke="#ff7a2a" stroke-width="3.4"/>`).join('')}<rect x="91" y="32" width="4" height="74" rx="2" fill="#fff9"/></g>`;
const tubes = cs => cs.map((c, i) => `<rect x="${30 + i * 30}" y="14" width="20" height="86" rx="10" fill="#fff8" stroke="#fff" stroke-width="2"/><path d="M${32 + i * 30} ${48 + i % 2 * 6} h16 v42 a8 8 0 0 1 -16 0z" fill="${c}"/>${box(28 + i * 30, 6, 24, 12, '#fff', '#c9d2da', 3)}`).join('');
const D = {
  hob: box(50, 18, 104, 66, '#4b5563', '#11151b', 8) + box(60, 26, 84, 30, '#7fd0ff90', '#2a7fc050', 4) + '<path d="M50 70 Q36 74 34 116 H66 Q62 88 74 84Z" fill="#a8e2ffcc"/>' + box(134, 82, 12, 36, '#333', '#111', 3) + bub([[44, 108, 4], [54, 100, 3], [36, 92, 3]]),
  sponge: box(62, 58, 76, 46, '#4b5a66', '#1c262e', 10) + [...Array(24)].map((_, i) => `<circle cx="${68 + i * 29 % 66}" cy="${64 + i * 17 % 36}" r="2" fill="#0007"/>`).join('') + box(92, 20, 16, 42, '#e9eef2', '#9aa7b1', 4) + box(56, 104, 88, 10, '#333', '#111', 4) + bub([[100, 12, 6], [88, 4, 4], [112, 2, 4], [120, 18, 3]]),
  canister: box(66, 30, 68, 84, '#3b4754', '#0e141a', 10) + box(62, 18, 76, 22, '#1f8f5f', '#0f5a3a', 8) + '<path d="M84 20 Q80 -6 52 4M116 20 Q124 -8 150 4" stroke="#74d3a4" stroke-width="7" fill="none"/>' + box(74, 48, 52, 50, '#6a7c8c', '#2b3844', 5) + '<path d="M76 62h48M76 76h48" stroke="#0005" stroke-width="3"/>',
  media: [0, 1, 2].map(i => box(28 + i * 50, 34, 44, 60, ['#fdfdfd', '#5a6470', '#e8d9b8'][i], ['#cfd9e0', '#20262c', '#b89f6b'][i], 8)).join('') + [...Array(16)].map((_, i) => `<circle cx="${82 + i * 13 % 36}" cy="${40 + i * 11 % 48}" r="3.2" fill="#000a"/>`).join(''),
  skimmer: box(76, 4, 48, 34, '#ffffffc0', '#c9b07a', 6) + box(82, 38, 36, 72, '#e8fbffb0', '#8fd6f4b0', 6, 'stroke="#fff" stroke-width="2"') + box(66, 104, 70, 12, '#333', '#000', 4) + box(120, 78, 32, 26, '#444', '#111', 5) + bub([...Array(16)].map((_, i) => [88 + i * 7 % 26, 44 + i * 13 % 56, 2 + i % 3])),
  wave: '<circle cx="92" cy="62" r="42" fill="#1b232a"/><circle cx="92" cy="62" r="34" fill="#39454f"/>' + [...Array(8)].map((_, i) => `<path d="M92 62 L${92 + 38 * Math.cos(i * .785)} ${62 + 38 * Math.sin(i * .785)}" stroke="#11171c" stroke-width="5"/>`).join('') + '<circle cx="92" cy="62" r="10" fill="#0c1013"/>' + '<path d="M140 40 q14 -10 26 0 t26 0M144 62 q14 -10 26 0 t22 0M140 84 q14 -10 26 0 t26 0" stroke="#aef" stroke-width="5" fill="none"/>',
  air: box(48, 44, 104, 54, '#4aa3e0', '#174d7c', 16) + '<path d="M60 58 H140M60 68 H140" stroke="#0003" stroke-width="4"/>' + box(60, 96, 16, 10, '#222', '#000', 3) + box(124, 96, 16, 10, '#222', '#000', 3) + '<path d="M152 66 Q186 66 178 20" stroke="#dff6ff" stroke-width="6" fill="none"/>' + bub([[178, 12, 5], [168, 4, 3], [188, 2, 4]]),
  vac: '<g transform="rotate(-24 90 60)"><rect x="70" y="24" width="30" height="90" rx="4" fill="#dff4ff90" stroke="#fff" stroke-width="2"/>' + box(76, 12, 18, 14, '#2e86c1', '#154a70', 3) + '</g><path d="M66 10 Q140 -14 150 50 T190 110" stroke="#bfe9ff" stroke-width="8" fill="none"/>' + [...Array(18)].map((_, i) => `<circle cx="${80 + i * 23 % 70}" cy="${106 + i % 3 * 5}" r="4" fill="${['#a8845a', '#c9a878', '#7d6242'][i % 3]}"/>`).join(''),
  co2: box(60, 34, 40, 80, '#5dbb63', '#1f6b2c', 16) + box(70, 14, 20, 24, '#d6dde2', '#7c878f', 3) + '<circle cx="110" cy="24" r="15" fill="#fff" stroke="#8b979f" stroke-width="4"/><path d="M110 24 l8 -8" stroke="#d22" stroke-width="3"/>' + plant(154, 116, 1) + '<path d="M90 20 h8" stroke="#667" stroke-width="7"/>',
  refr: '<g transform="rotate(-14 100 60)">' + box(28, 46, 112, 28, '#4a5560', '#12171c', 8) + box(138, 40, 34, 40, '#2a3238', '#050708', 10) + box(16, 40, 34, 18, '#cfeeff', '#7fb8d8', 3) + box(64, 44, 50, 32, '#2e7bd0', '#154078', 4) + '</g>',
  jug: '', glue: '',
};
const tankPic = `<rect x="22" y="20" width="156" height="86" fill="#aee7ffb0" stroke="#111" stroke-width="5"/>${plant(52, 100, .8)}${plant(150, 100, .9, '#8bc34a')}${neon(100, 48, .45)}${neon(118, 72, .4)}<path d="M25 92 h150 v12 h-150z" fill="#b99a6a"/>`;

// ---------- tiles: [id, width:height of the real label, html] ----------
const pic = (inner, st = '') => `<svg viewBox="0 0 200 120" style="${st}">${inner}</svg>`;
function pack(o) {   // general retail artwork: brand strip, name, picture, claim, weight
  const dark = o.ink || '#fff';
  return `<div class="p" style="background:${o.bg};color:${dark}">
    <div class="wave" style="background:${o.wave || '#ffffff22'}"></div>
    <div class="brand" style="background:${o.bc || '#0b2a4a'};color:${o.bi || '#fff'}">${o.brand}</div>
    <div class="nm" style="font-size:${o.fs || 34}px">${o.name}</div>
    ${o.sub ? `<div class="sub" style="background:${o.sc || '#ffffffe0'};color:${o.si || '#123'}">${o.sub}</div>` : ''}
    <div class="art">${pic(o.art)}</div>
    <div class="ft"><span>${o.l || ''}</span><span>${o.r || ''}</span></div></div>`;
}
const bw = 1.38, pw = .62, sq = .9;
const food = (id, a, name, bg, art, o = {}) => [id, a, pack({ brand: 'OCEAN BITES', bc: '#0a2f6b', name, bg, art, l: o.l || 'NET WT 2.2 OZ', r: '62 g', ...o })];
const box2 = (id, a, name, art, o = {}) => [id, a, pack({ brand: 'AQUAFLOW', bc: '#111b26', name, art, ...o })];
const G = (a, b, c) => `linear-gradient(165deg,${a},${b}${c ? ',' + c : ''})`;
function bagT(id, name, cols, size, o = {}) {
  return [id, .88, `<canvas data-p='${JSON.stringify({ cols, size })}' width="440" height="500"></canvas><div class="gl" style="border-color:${o.c || '#12486b'}"><div class="gb" style="background:${o.c || '#12486b'}">${o.brand || 'RIVERBED'}</div><div class="gn">${name}</div><div class="gs">${o.sub || 'AQUARIUM SUBSTRATE'}</div><div class="gw" style="color:${o.c || '#12486b'}">${o.w || '5 LB'} <small>(${o.k || '2.27 kg'})</small></div></div>`, 440];
}
const tiles = [
  ['white', 1, '<div style="width:100%;height:100%;background:#fff"></div>'],
  food('flakes', bw, 'TROPICAL<br>FLAKES', G('#ffb347', '#f5761a', '#d8480a'), neon(66, 40, .62) + neon(138, 62, .5) + flakes(['#d8321f', '#f7c325', '#3f9a3c', '#8a4a1c']), { sub: 'VITAMIN RICH &middot; EVERYDAY FOOD' }),
  food('pellets', bw, 'SINKING<br>PELLETS', G('#a87340', '#6d4018'), fish(100, 44, .75, '#d8c39a', '#7a6242', '#a58a62', { h: 24, stripes: [[-10, 5], [14, 5]], sc: '#4a3a26' }) + pellets('#5b3212'), { sub: 'FOR BOTTOM FEEDERS' }),
  food('bloodworms', bw, 'FREEZE-DRIED<br>BLOODWORMS', G('#d8303a', '#7c0f1a'), worms(), { sub: '100% NATURAL TREAT', fs: 28 }),
  food('shark_food', pw, 'SQUID &amp;<br>SHRIMP', G('#1d3b57', '#0a1826'), shark, { sub: 'FROZEN &middot; SHARKS &amp; RAYS', brand: 'DEEP SEA', bc: '#c43b3b', fs: 40, l: 'KEEP FROZEN', r: '16 OZ' }),
  food('algae_wafers', pw, 'ALGAE<br>WAFERS', G('#86c95a', '#2f7a2a'), fish(100, 44, .8, '#8f7a55', '#4e3f2a', '#6d5a3c', { h: 22 }) + pellets('#2f5a1c', 14, 9), { sub: 'WITH SPIRULINA', fs: 42 }),
  food('goldfish_food', bw, 'GOLDFISH<br>FLAKES', G('#ffe667', '#f7b90f'), gold(70, 44, .68) + gold(146, 58, .48) + flakes(['#f0701a', '#ffd23a', '#c9421a']), { ink: '#7a2b00', sub: 'COLOUR ENHANCING', bi: '#ffe667' }),
  food('betta_food', bw, 'BETTA<br>PELLETS', G('#ff8fc6', '#c22b80', '#7a1a8c'), betta(88, 50, .85) + pellets('#7a1030', 14, 4), { sub: 'HIGH PROTEIN' }),
  food('cichlid_pellets', bw, 'CICHLID<br>PELLETS', G('#8d5ad8', '#3f1f86'), cich(96, 48, .85) + pellets('#d8541c', 20), { sub: 'COLOUR BOOST FORMULA' }),
  food('marine_food', bw, 'MARINE<br>PELLETS', G('#4a90f0', '#0d2f86'), clown(62, 44, .62) + tang(142, 58, .55) + pellets('#8a3a1c', 14, 4), { sub: 'WITH GARLIC &amp; KRILL' }),
  food('frozen_brine', pw, 'BRINE<br>SHRIMP', G('#bfe6f5', '#5ba6cc'), shrimp(110, 46, .9) + shrimp(70, 92, .55) + shrimp(150, 94, .5), { ink: '#0c3550', sub: 'FROZEN CUBES', brand: 'POLAR AQUA', fs: 42, l: 'KEEP FROZEN', r: '3.5 OZ' }),
  box2('filter_sponge', sq, 'SPONGE<br>FILTER', D.sponge, { bg: G('#dff3fb', '#6fb7d6'), ink: '#0f3a52', sub: 'GENTLE &middot; SAFE FOR FRY', l: 'UP TO 20 GAL', r: 'SF-20' }),
  box2('filter_hob', sq, 'POWER<br>FILTER', D.hob, { bg: G('#3f9be0', '#0f3f78'), sub: 'HANG-ON-BACK &middot; 3 STAGE', l: 'UP TO 40 GAL', r: '200 GPH' }),
  box2('filter_canister', 1.08, 'CANISTER PRO', D.canister, { bg: G('#33506a', '#0d1722'), sub: 'WHISPER QUIET &middot; 4 STAGE', sc: '#35d08a', l: 'UP TO 100 GAL', r: '370 GPH' }),
  box2('filter_media', pw, 'FILTER<br>MEDIA', D.media, { bg: G('#ffffff', '#b9d3e4'), ink: '#123a55', sub: 'CARBON &middot; FLOSS &middot; BIO', sc: '#123a55', si: '#fff', fs: 42, l: '3 PACK', r: '' }),
  box2('heater_50', .54, 'HEATER', heater, { bg: G('#ff8a4a', '#a8201a'), sub: 'SUBMERSIBLE', fs: 46, l: '50 W', r: '78&deg;F' }),
  box2('heater_150', sq, 'AQUARIUM<br>HEATER', heater, { bg: G('#e8553a', '#6d1414'), sub: 'SHATTERPROOF &middot; AUTO SHUT-OFF', l: '150 W', r: '40 GAL' }),
  box2('thermometer', .62, 'DIGITAL<br>THERMO', '', { bg: G('#e7f3fb', '#7fb3d5'), ink: '#0f3550', fs: 36, l: '', r: '' }),
  box2('thermometer_glass', .62, 'GLASS<br>THERMO', '', { bg: G('#fdfefe', '#a9d3ec'), ink: '#0f3550', fs: 36 }),
  box2('led_basic', sq, 'CLEAR LED', ledbar('#f4fbff'), { bg: G('#4a6076', '#101820'), sub: 'BRIGHT WHITE 6500K', l: '24 IN', r: '12 W' }),
  box2('led_full', 1.08, 'FULL SPECTRUM', ledbar('#ffe9a0') + plant(60, 118, .7) + plant(146, 118, .75), { bg: G('#f8d55a', '#c96f14', '#3a2408'), sub: 'GROW LUSH PLANTS', l: '36 IN', r: '30 W' }),
  box2('led_rgb', sq, 'COLOR LED', ledbar('#b05cff', 1), { bg: G('#7d2fd0', '#d02f8a', '#1a1040'), sub: '16 MILLION COLORS &middot; REMOTE', l: '24 IN', r: '18 W' }),
  box2('led_reef', 1.08, 'REEF PANEL', ledbar('#5a8aff') + coral(70, 118, .7) + coral(140, 118, .65, '#5affc0'), { bg: G('#2f55e0', '#0a1450'), sub: 'CORAL GROWTH SPECTRUM', brand: 'REEFLUX', l: '90 W', r: 'PAR 350' }),
  box2('led_actinic', sq, 'ACTINIC BLUE', ledbar('#3f5aff') + coral(100, 118, .6, '#7cff6a'), { bg: G('#2a2fe0', '#070830'), sub: 'MAKES CORALS GLOW', brand: 'REEFLUX', fs: 30, l: '420 nm', r: '24 W' }),
  box2('led_reef_pro', 1.08, 'REEF PRO', ledbar('#a9c4ff') + coral(60, 118, .7, '#ff5a9a') + coral(150, 118, .7, '#ffb03a'), { bg: G('#2b2f3a', '#05060a'), sub: 'APP CONTROL &middot; SUNRISE / SUNSET', sc: '#d9b25a', brand: 'REEFLUX', bc: '#d9b25a', bi: '#111', l: '180 W', r: '8 CHANNEL' }),
  bagT('gravel_natural', 'NATURAL GRAVEL', ['#a88b62', '#c7ad83', '#7d6545', '#d9c7a3', '#8f7a5e'], 9),
  bagT('gravel_black', 'BLACK SAND', ['#1c1c1e', '#2a2a2d', '#3a3a3f', '#111'], 2.2),
  bagT('gravel_white', 'WHITE SAND', ['#f4efe2', '#e4dcc8', '#fffdf6', '#d8cfb8'], 2.2),
  bagT('gravel_pink', 'PINK GRAVEL', ['#e98bb5', '#f5b0cf', '#d0649a', '#ffd0e4'], 9, { c: '#b02a72' }),
  bagT('gravel_blue', 'BLUE GRAVEL', ['#3f74d8', '#6a9af0', '#2250a8', '#9cc0ff'], 9, { c: '#1a3f94' }),
  bagT('aqua_soil', 'AQUA SOIL', ['#3b2a1d', '#54402e', '#291c12', '#463424'], 5, { c: '#2e6b2f', brand: 'GREENSCAPE', sub: 'FOR PLANTED TANKS', w: '8 LB', k: '3.6 kg' }),
  bagT('aragonite', 'ARAGONITE', ['#f3ecdf', '#e2d6c0', '#fffaf0', '#d6c6ab'], 3.4, { c: '#0e5f8a', brand: 'REEFLUX', sub: 'REEF SAND', w: '10 LB', k: '4.5 kg' }),
  bagT('live_sand', 'LIVE SAND', ['#e8dcc2', '#d3c4a2', '#f5eeda', '#bfae88'], 2.6, { c: '#0a7f86', brand: 'REEFLUX', sub: 'WITH LIVING BACTERIA', w: '10 LB', k: '4.5 kg' }),
  bagT('crushed_coral', 'CRUSHED CORAL', ['#f7efe6', '#e8d6c6', '#fffdf8', '#dcb8a8'], 7, { c: '#c0532e', brand: 'REEFLUX', sub: 'BUFFERS pH NATURALLY', w: '10 LB', k: '4.5 kg' }),
  ['conditioner', bw, pack({ brand: 'CLEARTIDE', name: 'WATER<br>CONDITIONER', bg: G('#d9f3ff', '#5dade2'), ink: '#0c3a5c', sub: 'REMOVES CHLORINE INSTANTLY', sc: '#0c3a5c', si: '#fff', art: '<path d="M100 8 Q136 58 136 78 a36 34 0 0 1 -72 0 Q64 58 100 8Z" fill="#2f8fd8"/><path d="M82 60 Q74 76 84 90" stroke="#fff" stroke-width="7" stroke-linecap="round" fill="none"/>', fs: 28, l: '8 FL OZ', r: '237 mL' })],
  ['medicine', bw, pack({ brand: 'FINCARE Rx', bc: '#b3202a', name: 'ICH CURE', bg: G('#ffffff', '#f3d3cf'), ink: '#a01420', sub: 'TREATS WHITE SPOT &amp; FUNGUS', sc: '#a01420', si: '#fff', art: fish(72, 62, .7, '#cfe3f0', '#7fa3bd', '#9dbdd2', { h: 24 }) + '<path d="M150 36 h22 v20 h20 v22 h-20 v20 h-22 v-20 h-20 v-22 h20z" fill="#d8202c"/>', fs: 42, l: '4 FL OZ', r: '118 mL' })],
  ['bacteria', bw, pack({ brand: 'CLEARTIDE', name: 'BACTERIA<br>STARTER', bg: G('#d5f7dc', '#3fb56b'), ink: '#0c4a26', sub: 'CYCLES NEW TANKS FAST', sc: '#0c4a26', si: '#fff', art: [[60, 50, 24], [110, 74, 28], [146, 40, 20], [90, 26, 12]].map(([x, y, r]) => `<circle cx="${x}" cy="${y}" r="${r}" fill="#fff9" stroke="#1f8a4a" stroke-width="4"/><rect x="${x - r * .5}" y="${y - 4}" width="${r}" height="8" rx="4" fill="#1f8a4a"/>`).join(''), l: '8 FL OZ', r: '237 mL' })],
  ['test_kit', sq, pack({ brand: 'CLEARTIDE', name: 'MASTER<br>TEST KIT', bg: G('#ffe36a', '#f0a81a'), ink: '#3a2a00', sub: 'pH &middot; AMMONIA &middot; NITRITE &middot; NITRATE', sc: '#3a2a00', si: '#ffe36a', art: tubes(['#f2d21c', '#5fc04a', '#3a8fe0', '#d8402a', '#a050d0']), l: '800 TESTS', r: 'FRESHWATER' })],
  ['plant_fert', bw, pack({ brand: 'GREENSCAPE', bc: '#0f3d1c', name: 'LIQUID<br>FERTILIZER', bg: G('#7bd06a', '#16702f'), sub: 'IRON &middot; POTASSIUM &middot; TRACE', art: plant(60, 116, 1.1) + plant(140, 116, 1.1, '#b6e04a'), l: '16 FL OZ', r: '473 mL' })],
  ['salt_mix', .88, pack({ brand: 'REEFLUX', name: 'REEF SALT', bg: G('#eaf6ff', '#4a9ede', '#0f4a96'), ink: '#0a2f66', sub: 'MAKES 50 GALLONS', art: tang(70, 40, .55) + clown(140, 56, .5) + coral(40, 118, .6) + coral(100, 118, .55, '#ffb03a') + coral(164, 118, .6, '#b45aff'), fs: 40, l: '15 LB', r: '6.8 kg' })],
  box2('skimmer', 1.08, 'PROTEIN SKIMMER', D.skimmer, { bg: G('#4a6a86', '#0f1b28'), brand: 'REEFLUX', sub: 'NEEDLE-WHEEL PUMP', l: '75 GAL', r: 'PS-75' }),
  box2('wavemaker', sq, 'WAVEMAKER', D.wave, { bg: G('#1c6a8a', '#0a2030'), brand: 'REEFLUX', sub: 'MAGNETIC MOUNT &middot; 3 MODES', l: '1300 GPH', r: '6 W' }),
  ['coral_food', bw, pack({ brand: 'REEFLUX', name: 'CORAL FOOD', bg: G('#ffc07a', '#e0602a', '#8a1f5a'), sub: 'REEF ROIDS POWDER', art: coral(50, 116, 1, '#ffe08a') + coral(110, 116, 1.1, '#ff7ab8') + coral(164, 116, .9, '#8affd0'), fs: 32, l: '2.1 OZ', r: '60 g' })],
  ['reef_supplement', bw, pack({ brand: 'REEFLUX', name: 'CALCIUM<br>+ ALK', bg: G('#e6faff', '#5fb8dc'), ink: '#0b4058', sub: 'FOR STONY CORAL GROWTH', sc: '#0b4058', si: '#fff', art: coral(66, 114, 1, '#fff') + coral(134, 114, 1, '#ff9ac0'), l: '16 FL OZ', r: '473 mL' })],
  box2('refractometer', .54, 'SALINITY<br>METER', D.refr, { bg: G('#8fa6b2', '#263640'), brand: 'REEFLUX', fs: 34, sub: 'WITH ATC', l: '0-100', r: 'ppt' }),
  ['reef_test_kit', sq, pack({ brand: 'REEFLUX', name: 'REEF<br>TEST KIT', bg: G('#2fc0ac', '#045a50'), sub: 'CALCIUM &middot; KH &middot; PHOSPHATE', art: tubes(['#ff7a9a', '#3a8fe0', '#50d0a0', '#f2a01c', '#a050d0']), l: '390 TESTS', r: 'SALTWATER' })],
  ['ro_water', bw, pack({ brand: 'CLEARTIDE', name: 'RO/DI WATER', bg: G('#ffffff', '#bfe4fa'), ink: '#0b4a7a', sub: '0 TDS &middot; ULTRA PURE', sc: '#0b4a7a', si: '#fff', art: '<path d="M100 8 Q136 58 136 78 a36 34 0 0 1 -72 0 Q64 58 100 8Z" fill="#57b6f0"/>', fs: 32, l: '5 GAL', r: '18.9 L' })],
  ['coral_glue', .62, pack({ brand: 'REEFLUX', name: 'FRAG<br>GLUE', bg: G('#f4f8fa', '#8fb0c0'), ink: '#123a4a', art: '', fs: 44 })],
  ['frag_rack', .62, pack({ brand: 'REEFLUX', name: 'FRAG<br>RACK', bg: G('#5a7c8c', '#1c2c34'), art: '', fs: 44 })],
  box2('net', .62, 'FISH NET', '', { bg: G('#35b89a', '#0a5a4a'), fs: 38 }),
  box2('air_pump', sq, 'AIR PUMP', D.air, { bg: G('#dbe6ee', '#7f95a6'), ink: '#1b2c3a', sub: 'ULTRA QUIET &middot; DUAL OUTLET', l: '60 GAL', r: 'AP-60' }),
  box2('air_stone', .62, 'AIR<br>STONE', '', { bg: G('#e4f4fb', '#7fb2c8'), ink: '#123a4a', fs: 44 }),
  box2('algae_scraper', .62, 'ALGAE<br>SCRAPER', '', { bg: G('#a6f0dc', '#1f9a80'), ink: '#04443a', fs: 36 }),
  box2('gravel_vac', sq, 'GRAVEL<br>VACUUM', D.vac, { bg: G('#4aa8e0', '#134a78'), sub: 'SELF-PRIMING BULB', l: '6 FT HOSE', r: 'EASY CLEAN' }),
  ['co2_kit', sq, pack({ brand: 'GREENSCAPE', bc: '#0f3d1c', name: 'CO2 KIT', bg: G('#52606c', '#141c22'), sub: 'REGULATOR &middot; DIFFUSER &middot; TIMER', sc: '#8bd450', art: D.co2, l: 'PLANTED', r: 'PRO' })],
  ...[['betta_bowl', 'BETTA BOWL', '1 GAL', '#c22b80'], ['kit_10', '10 GAL KIT', 'LIGHT + FILTER INCLUDED', '#0f6fb8'], ['kit_29', '29 GAL KIT', 'LIGHT + FILTER INCLUDED', '#0f6fb8'], ['kit_75', '75 GALLON', '48 x 18 x 21 IN', '#1b3a5a'], ['kit_nano_reef', 'NANO REEF', 'ALL-IN-ONE KIT', '#2a3fd0'], ['kit_reef_40', 'REEF-READY 40', 'DRILLED + OVERFLOW', '#2a3fd0']]
    .map(([id, n, s, c]) => [id, 2, `<div class="tk" style="border-color:${c}"><div class="tb" style="background:${c}">CORAL COVE</div><div class="tn" style="color:${c}">${n}</div><div class="ts">${s}</div></div>`]),
  ['barcode', 1, `<div class="bk"><b>DIRECTIONS</b><i></i><i></i><i style="width:80%"></i><b>INGREDIENTS / SPECS</b><i></i><i style="width:90%"></i><i></i><i style="width:60%"></i><div class="bc">${[...Array(34)].map((_, i) => `<u style="width:${1.5 + (i * 7 % 5) * 1.1}px"></u>`).join('')}</div></div>`],
  // snacks for the vending machine
  ...(() => {
    const rays = (a, b) => `repeating-conic-gradient(from 0deg at 50% 58%,${a} 0 9deg,${b} 9deg 18deg)`;
    const sn = (id, a, o) => [id, a, `<div class="p" style="background:${o.bg};padding:0"><div style="position:absolute;inset:0;background:linear-gradient(90deg,#0004,#fff3 18%,#fff0 34%,#fff0 66%,#fff3 84%,#0005)"></div>
      <div style="position:relative;margin-top:${o.top || 7}%;font:${o.bz || 17}px Bungee;letter-spacing:2px;color:${o.bc || '#fff'}">${o.brand || 'TIDE POOL'}</div>
      <div style="position:relative;font:${o.fs || 46}px/.86 ${o.f || 'Shrik'};color:${o.k || '#fff'};-webkit-text-stroke:${o.sw || 1.5}px ${o.s || '#7a1a08'};text-shadow:3px 4px 0 ${o.s || '#7a1a08'};transform:rotate(${o.rot === undefined ? -5 : o.rot}deg);margin-top:8px;white-space:nowrap">${o.name}</div>
      <div class="art" style="flex:1">${pic(o.art)}</div>
      <div style="position:relative;font:12px Righteous;color:${o.fk || '#fff'};background:${o.fb || '#0005'};align-self:stretch;padding:5px 0 6px">${o.foot}</div></div>`];
    const chip = (x, y, r, q, c = '#f7cf5a') => `<g transform="translate(${x} ${y}) rotate(${r}) scale(${q})"><ellipse rx="34" ry="24" fill="${c}" stroke="#c98a1c" stroke-width="2.5"/><path d="M-28 -6 Q-14 -14 0 -6 T28 -6M-30 4 Q-14 -4 0 4 T30 4M-24 13 Q-12 6 0 13 T24 13" stroke="#d9a02c" stroke-width="2.6" fill="none"/></g>`;
    const nacho = (x, y, r, q) => `<g transform="translate(${x} ${y}) rotate(${r}) scale(${q})"><path d="M0 -32 L32 24 Q0 34 -32 24Z" fill="#f29a1c" stroke="#b3560a" stroke-width="3" stroke-linejoin="round"/>${[[-6, 4], [8, 12], [2, -12], [-14, 18], [14, 0]].map(a => `<circle cx="${a[0]}" cy="${a[1]}" r="2.6" fill="#c0281c"/>`).join('')}</g>`;
    const pret = (x, y, q) => `<g transform="translate(${x} ${y}) scale(${q})" fill="none" stroke-linecap="round"><path d="M-10 26 Q-44 -2 -26 -20 Q-10 -32 0 -6 Q10 -32 26 -20 Q44 -2 10 26M-22 24 Q4 14 12 -8M22 24 Q-4 14 -12 -8" stroke="#7a3c10" stroke-width="13"/><path d="M-10 25 Q-44 -3 -26 -21 Q-10 -33 0 -7 Q10 -33 26 -21 Q44 -3 10 25M-22 23 Q4 13 12 -9M22 23 Q-4 13 -12 -9" stroke="#c0702c" stroke-width="8"/>${[[-30, -6], [-20, -20], [20, -20], [30, -6], [-14, 14], [14, 14]].map(a => `<circle cx="${a[0]}" cy="${a[1]}" r="1.8" fill="#fff" stroke="none"/>`).join('')}</g>`;
    const fishy = (x, y, q, c, r = 0) => `<g transform="translate(${x} ${y}) rotate(${r}) scale(${q})"><path d="M-30 0 Q-6 -24 18 -4 L34 -16 V16 L18 4 Q-6 24 -30 0Z" fill="${c}" stroke="#0003" stroke-width="2"/><circle cx="-16" cy="-4" r="2.6" fill="#0009"/><path d="M-12 -10 Q0 -14 8 -8" stroke="#fff8" stroke-width="3" fill="none"/></g>`;
    const cookie = (x, y, q) => `<g transform="translate(${x} ${y}) scale(${q})"><circle r="32" fill="#a86428"/><circle r="29" fill="#d8964a"/>${[[-12, -10], [8, -16], [16, 6], [-4, 8], [-18, 12], [4, 20]].map((a, i) => `<circle cx="${a[0]}" cy="${a[1]}" r="${5 - i % 2}" fill="#4a2410"/>`).join('')}</g>`;
    const wave = (c) => `<path d="M0 120 V80 Q30 50 60 80 T120 80 Q150 40 178 62 Q160 62 164 82 Q176 96 200 88 V120Z" fill="${c}"/>`;
    const drops = c => [...Array(26)].map((_, i) => `<circle cx="${i * 47 % 200}" cy="${i * 29 % 120}" r="${1.5 + i % 3}" fill="${c}"/>`).join('');
    const cit = (x, y, r, a, b) => `<circle cx="${x}" cy="${y}" r="${r}" fill="${a}"/><circle cx="${x}" cy="${y}" r="${r * .88}" fill="#fff8"/>${[...Array(8)].map((_, i) => `<path d="M${x} ${y} L${x + r * .8 * Math.cos(i * .785 + .08)} ${y + r * .8 * Math.sin(i * .785 + .08)} A${r * .8} ${r * .8} 0 0 1 ${x + r * .8 * Math.cos(i * .785 + .7)} ${y + r * .8 * Math.sin(i * .785 + .7)}Z" fill="${b}"/>`).join('')}`;
    return [
      sn('snack_chips', .75, { bg: rays('#ffd23a', '#f7b81c'), name: 'Wave<br>Riders', k: '#e8281c', s: '#fff', sw: 2, brand: 'TIDE POOL', bc: '#a81c10', art: wave('#1c7ad8') + chip(62, 48, -20, .9) + chip(130, 40, 14, 1) + chip(98, 78, 4, 1), foot: 'SEA SALT POTATO CHIPS', fb: '#c81e14' }),
      sn('snack_nacho', .75, { bg: rays('#e8281c', '#b3140c'), name: 'Volcano<br>Nachos', fs: 42, k: '#ffd21a', s: '#3a0604', art: nacho(60, 56, -16, .95) + nacho(134, 48, 18, 1) + nacho(100, 82, 4, .95), foot: 'EXTRA HOT CHEESE', fb: '#1a0503' }),
      sn('snack_pretzel', .75, { bg: 'linear-gradient(#2a5fc0,#12306e)', name: 'Anchor<br>Twists', k: '#fff', s: '#0a1c44', art: pret(60, 58, 1) + pret(138, 62, 1.05), foot: 'SALTED PRETZELS', fb: '#c8942c' }),
      sn('snack_crackers', .75, { bg: 'linear-gradient(#ff9a2a,#f26a0c)', name: 'Reef<br>Crackers', fs: 40, k: '#fffbe0', s: '#8a2c04', art: [[44, 34, 10], [104, 26, -14], [160, 40, 20], [70, 72, -8], [134, 78, 12], [36, 100, 24], [92, 106, -18], [168, 104, -6]].map(a => fishy(a[0], a[1], .85, '#ffc24a', a[2])).join(''), foot: 'BAKED CHEDDAR', fb: '#a83a04' }),
      sn('snack_gummies', .75, { bg: 'linear-gradient(#5affd0,#1cb8a0 60%,#0a7a8a)', name: 'Gummy<br>Guppies', fs: 41, k: '#ff3f9a', s: '#fff', sw: 2, bc: '#045a5a', art: [[48, 34, 10, '#ff3a3a'], [112, 30, -14, '#ffe21a'], [160, 58, 20, '#7a3af0'], [74, 76, -8, '#3adf4a'], [130, 98, 12, '#ff8a1c'], [40, 104, 24, '#ff5ab0']].map(a => fishy(a[0], a[1], .95, a[3], a[2])).join(''), foot: 'SOUR FRUIT CHEWS', fb: '#e8207a' }),
      sn('snack_cookies', .75, { bg: 'linear-gradient(#7a4ac8,#3a1a78)', name: 'Cookie<br>Cove', k: '#fff4d0', s: '#1c0a40', art: cookie(58, 52, 1) + cookie(142, 50, 1) + cookie(100, 86, 1.05), foot: 'CHOCOLATE CHUNK', fb: '#1c0a40' }),
      sn('snack_choco', .42, { bg: 'linear-gradient(#5a2a14,#2c1208)', name: 'Choco<br>Reef', fs: 50, k: '#ffd98a', s: '#1a0804', bz: 15, top: 10, art: `<g transform="translate(40 -20) scale(1.2 1.3)">${[0, 1, 2, 3, 4, 5].map(i => box(8 + i % 2 * 44, 4 + Math.floor(i / 2) * 38, 40, 34, '#8a4a22', '#4a2410', 4) + `<rect x="${14 + i % 2 * 44}" y="${10 + Math.floor(i / 2) * 38}" width="28" height="22" rx="3" fill="#6b3618" stroke="#a8683a" stroke-width="2"/>`).join('')}</g>`, foot: 'MILK CHOCOLATE', fb: '#c8942c' }),
      sn('snack_peanut', .42, { bg: 'linear-gradient(#ffe45a,#f7a81c)', name: 'Sand<br>Dollar', fs: 48, k: '#1c4ab0', s: '#fff', sw: 2, bc: '#7a3a08', bz: 15, top: 10, art: `<g transform="translate(20 -26) scale(1.6)"><circle cx="50" cy="54" r="38" fill="#e8c890" stroke="#a87a3a" stroke-width="3"/>${[0, 1, 2, 3, 4].map(i => `<ellipse cx="50" cy="34" rx="5" ry="13" fill="#a87a3a" transform="rotate(${i * 72} 50 54)"/>`).join('')}</g>`, foot: 'PEANUT &amp; CARAMEL', fb: '#1c4ab0' }),
      sn('snack_cola', 1.05, { bg: 'linear-gradient(100deg,#c81420,#8a0a14)', name: 'Coral Cola', fs: 47, f: 'Lobster', k: '#fff', s: '#5a040a', brand: 'ICE COLD', art: `<path d="M0 60 Q50 10 100 60 T200 60 V78 Q150 128 100 78 T0 78Z" fill="#fff"/>` + drops('#fff8'), foot: '12 FL OZ (355 mL)', fb: '#5a040a' }),
      sn('snack_orange', 1.05, { bg: 'linear-gradient(100deg,#ff8a1c,#e8540a)', name: 'Clown Pop', fs: 46, f: 'Lobster', k: '#fff', s: '#8a2a04', brand: 'ORANGE', art: cit(64, 58, 42, '#ff9a1c', '#ffb03a') + cit(142, 66, 36, '#ff9a1c', '#ffb03a') + drops('#fff9'), foot: '12 FL OZ (355 mL)', fb: '#8a2a04' }),
      sn('snack_lemon', 1.05, { bg: 'linear-gradient(100deg,#7adf3a,#1c9a3a)', name: 'Lagoon Lime', fs: 41, f: 'Lobster', k: '#fff', s: '#0a4a1c', brand: 'LEMON-LIME', art: cit(64, 58, 42, '#5ab81c', '#b8f05a') + cit(142, 66, 36, '#f2d21c', '#ffee7a') + drops('#fff9'), foot: '12 FL OZ (355 mL)', fb: '#0a4a1c' }),
      sn('snack_water', 1.3, { bg: 'linear-gradient(#e8f8ff,#5ab8f0 55%,#1c6ac0)', name: 'Deep Blue', fs: 50, f: 'Righteous', k: '#fff', s: '#0a3a7a', brand: 'SPRING WATER', bc: '#0a3a7a', rot: 0, top: 5, art: `<path d="M0 120 L46 40 L74 78 L112 18 L156 84 L176 62 L200 120Z" fill="#fff"/><path d="M0 120 L46 66 L74 98 L112 52 L156 104 L200 120Z" fill="#8ad0f8"/>`, foot: '16.9 FL OZ (500 mL)', fb: '#0a3a7a' }),
      ['vend_pad', .6, `<div style="width:100%;height:100%;display:grid;grid-template-columns:1fr 1fr 1fr;grid-template-rows:repeat(5,1fr);background:#d8dade">${['A','1','2','B','3','4','C','5','6','D','7','8','CLR','9','0'].map(k => `<div style="display:flex;align-items:center;justify-content:center;font:800 ${k.length > 1 ? 24 : 42}px Inter;color:${k === 'CLR' ? '#fff' : '#16181c'};background:${k === 'CLR' ? '#c4202a' : 'ABCD'.includes(k) ? '#f4c42a' : 'linear-gradient(#f6f7f9,#d2d5da)'}">${k}</div>`).join('')}</div>`],
      ['vend_pay', 1.5, `<div style="width:100%;height:100%;background:linear-gradient(#23262c,#0d0f12);color:#fff;text-align:center;font:800 19px Inter;padding-top:16px"><svg viewBox="0 0 200 90" style="width:74%"><g stroke="#fff" stroke-width="8" fill="none" stroke-linecap="round"><path d="M112 26 Q126 45 112 64M130 16 Q150 45 130 74M148 6 Q176 45 148 84"/></g><rect x="22" y="22" width="74" height="48" rx="7" fill="#e9ecef"/><rect x="22" y="33" width="74" height="10" fill="#30343a"/><rect x="30" y="52" width="20" height="10" rx="2" fill="#e0b040"/></svg><div style="margin-top:12px;letter-spacing:1px">TAP OR INSERT CARD</div></div>`],
      ['vend_info', .56, `<div style="width:100%;height:100%;position:relative;background:linear-gradient(100deg,#fff3cf,#f0dca8);color:#4a2210;text-align:center;font:800 17px Inter;border:4px solid #4a2210"><div style="background:#4a2210;color:#fff;padding:7px 0;letter-spacing:2px">BILLS</div><div style="position:absolute;top:43%;left:0;right:0;font-size:14px;color:#c43a12">$1 AND $5, FACE UP</div><div style="position:absolute;top:52%;left:0;right:0;background:#4a2210;color:#fff;padding:5px 0;letter-spacing:2px;font-size:14px">COINS&nbsp;&nbsp;&nbsp;RETURN</div><div style="position:absolute;bottom:3%;left:0;right:0;font-size:12px;line-height:1.2">1. PAY &nbsp;2. PICK A CODE<br>3. PUSH FLAP BELOW</div></div>`],
      ['vend_top', 3.2, `<div style="width:100%;height:100%;position:relative;background:radial-gradient(#fff3cf,#ffd98a);overflow:hidden"><svg viewBox="0 0 540 168" preserveAspectRatio="none" style="position:absolute;inset:0;width:100%;height:100%">${['#7a2e12', '#d8481a', '#f08a1c', '#f9bf2c'].map((c, i) => `<path d="M0 ${140 - i * 13} H150 Q190 ${140 - i * 13} 200 ${152 - i * 5} H340 Q350 ${140 - i * 13} 390 ${140 - i * 13} H540" stroke="${c}" stroke-width="13" fill="none"/>`).join('')}</svg><div style="position:absolute;left:0;right:0;top:10px;text-align:center;font:70px Shrik;white-space:nowrap;color:#d8391a;-webkit-text-stroke:3px #fff3cf;paint-order:stroke;text-shadow:5px 6px 0 #5a200c">Snack Attack</div></div>`],
      ['vend_side', .48, `<div style="width:100%;height:100%;position:relative;overflow:hidden"><svg viewBox="0 0 208 433" preserveAspectRatio="none" style="position:absolute;inset:0;width:100%;height:100%"><filter id="wd"><feTurbulence type="fractalNoise" baseFrequency=".09 .006" numOctaves="4" seed="4"/><feColorMatrix values="0 0 0 0 .1  0 0 0 0 .035  0 0 0 0 .01  1.9 0 0 0 -.55"/></filter><rect width="208" height="433" fill="#7a4420"/><rect width="208" height="433" filter="url(#wd)"/>${['#7a2e12', '#d8481a', '#f08a1c', '#f9bf2c', '#fff3cf'].map((c, i) => `<path d="M${30 + i * 15} 440 V270 Q${30 + i * 15} ${200 - i * 12} ${110 + i * 4} ${166 - i * 15} L230 ${100 - i * 15}" stroke="${c}" stroke-width="15" fill="none"/>`).join('')}</svg></div>`],
      ['repair_kit', .8, pack({ brand: 'AQUAFLOW', bc: '#111b26', name: 'REPAIR<br>KIT', bg: G('#f59a2e', '#c4500c'), art: '', fs: 46, l: 'FITS PUMPS, FILTERS', r: '& HEATERS' })],
    ];
  })(),
];

const css = [['bungee', 'Bungee'], ['lobster', 'Lobster'], ['shrikhand', 'Shrik'], ['righteous', 'Righteous']].map(a => font(...a)).join('') + `*{box-sizing:border-box;margin:0}body{font-family:'Inter Display','Inter',sans-serif}
.t{position:absolute;overflow:hidden;width:${T}px;height:${T}px}.i{transform-origin:0 0;position:relative;overflow:hidden}
.p{width:100%;height:100%;position:relative;display:flex;flex-direction:column;align-items:center;text-align:center;padding:0 5%}
.wave{position:absolute;left:-20%;right:-20%;top:46%;bottom:-20%;border-radius:50% 50% 0 0/22% 22% 0 0}
.brand{position:relative;align-self:stretch;margin:0 -6%;font-weight:800;letter-spacing:3px;font-size:17px;padding:7px 0 6px}
.nm{position:relative;font-weight:900;line-height:.93;margin-top:11px;letter-spacing:-.5px;text-shadow:0 1px 3px #0003}
.sub{position:relative;font-weight:700;font-size:11px;padding:3px 9px;border-radius:9px;margin-top:8px;white-space:nowrap}
.art{position:relative;flex:1;width:100%;min-height:0;display:flex;align-items:center;justify-content:center}.art svg{width:100%;height:100%;filter:drop-shadow(0 3px 3px #0005)}
.ft{position:relative;align-self:stretch;display:flex;justify-content:space-between;font-weight:800;font-size:13px;padding:4px 2px 8px}
canvas{position:absolute;left:0;top:0;width:100%;height:100%}
.gl{position:absolute;left:15%;right:15%;top:24%;background:#fffdf5;border:5px solid;border-radius:14px;text-align:center;padding-bottom:9px;overflow:hidden;color:#1b1b1b}
.gb{color:#fff;font-weight:800;letter-spacing:4px;font-size:21px;padding:8px}.gn{font-weight:900;font-size:45px;line-height:.95;margin:14px 6px 8px}.gs{font-weight:700;font-size:15px;letter-spacing:1px;color:#444}.gw{font-weight:900;font-size:31px;margin-top:12px}.gw small{font-size:17px;color:#555}
.tk{width:100%;height:100%;background:#fff;border:7px solid;text-align:center}.tb{color:#fff;font-weight:800;letter-spacing:5px;font-size:24px;padding:8px}.tn{font-weight:900;font-size:50px;margin-top:20px;letter-spacing:-1px}.ts{font-weight:700;color:#333;font-size:22px;margin-top:8px}
.bk{background:#f4f4f0;height:100%;padding:22px;color:#222;font-size:14px}.bk i{display:block;height:5px;background:#8a8a86;margin:7px 0}.bk b{display:block;margin-top:8px}.bc{background:#fff;padding:8px;height:62px;display:flex;gap:2px;margin-top:16px}.bc u{background:#000;height:100%}`;
(async () => {
  if (tiles.length > COLS * ROWS) throw new Error('too many tiles');
  let h = `<style>${css}</style><body style="width:${T * COLS}px;height:${T * ROWS}px;background:#fff">`;
  tiles.forEach(([id, asp, html, base], i) => {
    const H = base ? base / asp : 300 / Math.sqrt(asp), W = H * asp;
    h += `<div class="t" style="left:${i % COLS * T}px;top:${Math.floor(i / COLS) * T}px"><div class="i" style="width:${W}px;height:${H}px;transform:scale(${T / W},${T / H})">${html}</div></div>`;
  });
  const b = await chromium.launch();
  const p = await b.newPage({ viewport: { width: T * COLS, height: T * ROWS } });
  await p.setContent(h);
  await p.evaluate(() => {
    let s = 7; const R = () => (s = (s * 16807) % 2147483647) / 2147483647;
    for (const cv of document.querySelectorAll('canvas')) {
      const { cols, size } = JSON.parse(cv.dataset.p), g = cv.getContext('2d'), w = cv.width, h = cv.height;
      g.fillStyle = cols[2]; g.fillRect(0, 0, w, h);
      const n = w * h / (size * size) * .9;
      for (let i = 0; i < n; i++) {
        const x = R() * w, y = R() * h, r = size * (.6 + R() * .6), c = cols[Math.floor(R() * cols.length)];
        g.save(); g.translate(x, y); g.rotate(R() * 3);
        g.fillStyle = '#0006'; g.beginPath(); g.ellipse(r * .15, r * .25, r, r * .75, 0, 0, 7); g.fill();
        g.fillStyle = c; g.beginPath(); g.ellipse(0, 0, r, r * .75, 0, 0, 7); g.fill();
        if (size > 4) { g.fillStyle = '#fff3'; g.beginPath(); g.ellipse(-r * .3, -r * .25, r * .4, r * .25, 0, 0, 7); g.fill(); }
        g.restore();
      }
    }
  });
  const png = path.join(__dirname, 'labels.png');
  await p.screenshot({ path: png });
  await b.close();
  console.log(tiles.map(t => `"${t[0]}"`).join(', '));
})();
