const { chromium } = require('playwright');
const fs = require('fs');

// ---------- reusable SVG pieces ----------
function fish(x, y, s, kind, flip) {
  const f = flip ? -1 : 1;
  const g = (inner) => `<g transform="translate(${x},${y}) scale(${s*f},${s})">${inner}</g>`;
  const eye = (ex, ey, r=6) => `<circle cx="${ex}" cy="${ey}" r="${r}" fill="#fff"/><circle cx="${ex+1.5}" cy="${ey}" r="${r*0.55}" fill="#111"/><circle cx="${ex+3}" cy="${ey-2}" r="${r*0.2}" fill="#fff"/>`;
  if (kind === 'clown') return g(`
    <path d="M-62,0 L-95,-30 Q-88,0 -95,30 Z" fill="#ff7a1a" stroke="#222" stroke-width="3"/>
    <path d="M-10,-30 Q10,-58 35,-34 Z" fill="#ff7a1a" stroke="#222" stroke-width="3"/>
    <ellipse cx="0" cy="0" rx="68" ry="38" fill="#ff7a1a" stroke="#222" stroke-width="3"/>
    <path d="M28,-35 Q18,0 28,35 L40,30 Q30,0 40,-30 Z" fill="#fff" stroke="#222" stroke-width="3"/>
    <path d="M-12,-38 Q-24,0 -12,38 L2,38 Q-10,0 2,-38 Z" fill="#fff" stroke="#222" stroke-width="3"/>
    <path d="M-52,-24 Q-60,0 -52,24 L-44,28 Q-52,0 -44,-28 Z" fill="#fff" stroke="#222" stroke-width="3"/>
    <path d="M10,22 Q18,44 0,40 Z" fill="#ff8c33" stroke="#222" stroke-width="2.5"/>
    ${eye(46,-8,8)}`);
  if (kind === 'neon') return g(`
    <path d="M-50,0 L-78,-20 Q-72,0 -78,20 Z" fill="#cfd8dc" opacity="0.85"/>
    <ellipse cx="0" cy="0" rx="58" ry="20" fill="#d9e2e6"/>
    <path d="M-50,-3 Q0,-14 52,-6 L50,2 Q0,-4 -50,5 Z" fill="#26c6ff"/>
    <path d="M-48,6 Q-15,4 5,10 Q-10,18 -40,14 Z" fill="#e53935"/>
    ${eye(40,-4,5.5)}`);
  if (kind === 'angel') return g(`
    <path d="M-30,-6 L-62,-34 Q-55,0 -62,34 L-30,6 Z" fill="#ecebe6" stroke="#333" stroke-width="2.5"/>
    <path d="M18,-30 C0,-70 -30,-110 -48,-120 C-40,-80 -40,-40 -26,-18 Z" fill="#f1f0ea" stroke="#333" stroke-width="2.5"/>
    <path d="M18,30 C0,70 -30,110 -48,120 C-40,80 -40,40 -26,18 Z" fill="#f1f0ea" stroke="#333" stroke-width="2.5"/>
    <path d="M44,0 C40,-30 10,-42 -12,-36 C-34,-28 -36,28 -12,36 C10,42 40,30 44,0 Z" fill="#f6f5f0" stroke="#333" stroke-width="2.5"/>
    <path d="M22,-38 Q14,0 22,38" stroke="#262626" stroke-width="7" fill="none"/>
    <path d="M-4,-36 Q-12,0 -4,36" stroke="#262626" stroke-width="7" fill="none"/>
    <path d="M-26,-26 Q-32,0 -26,26" stroke="#262626" stroke-width="5" fill="none"/>
    <path d="M16,26 Q20,70 8,96" stroke="#555" stroke-width="2" fill="none"/>
    ${eye(30,-6,6)}`);
  if (kind === 'betta') {
    let rays = '';
    for (let k = -4; k <= 4; k++) rays += `<path d="M-20,0 Q-70,${k * 12} -125,${k * 20}" stroke="#7f1010" stroke-width="2" opacity="0.6" fill="none"/>`;
    return g(`
    <path d="M-20,0 C-60,-70 -140,-95 -135,-40 C-150,-15 -140,15 -135,40 C-140,95 -60,70 -20,0 Z" fill="#c62828"/>
    <path d="M-135,-40 C-150,-15 -140,15 -135,40 C-125,20 -125,-20 -135,-40 Z" fill="#6a1b9a" opacity="0.8"/>
    ${rays}
    <path d="M0,-16 C-10,-60 -50,-70 -40,-10 Z" fill="#b71c1c"/>
    <path d="M0,16 C-10,70 -60,80 -40,10 Z" fill="#8e24aa" opacity="0.9"/>
    <path d="M45,0 C40,-18 10,-22 -20,-14 C-30,-8 -30,8 -20,14 C10,22 40,18 45,0 Z" fill="#d32f2f"/>
    <path d="M14,6 Q20,30 8,40 Q4,20 6,8 Z" fill="#b71c1c"/>
    ${eye(30,-4,5)}`);
  }
  if (kind === 'guppy') return g(`
    <path d="M-26,0 C-60,-48 -118,-46 -112,0 C-118,46 -60,48 -26,0 Z" fill="#29b6f6"/>
    <path d="M-26,0 C-60,-30 -95,-30 -95,0 C-95,30 -60,30 -26,0 Z" fill="#4fc3f7"/>
    <circle cx="-78" cy="-14" r="5" fill="#0d47a1"/><circle cx="-92" cy="10" r="5" fill="#0d47a1"/><circle cx="-66" cy="14" r="4" fill="#ffca28"/>
    <path d="M36,0 C34,-12 10,-15 -10,-10 L-30,-4 L-30,4 L-10,10 C10,15 34,12 36,0 Z" fill="#cfd8dc"/>
    <path d="M-4,-12 Q8,-30 20,-12 Z" fill="#ff7043"/>
    ${eye(24,-3,4.5)}`);
  if (kind === 'gold') return g(`
    <path d="M-40,0 C-90,-60 -130,-30 -120,0 C-130,30 -90,60 -40,0 Z" fill="#ffb74d" opacity="0.9"/>
    <path d="M-10,-30 Q10,-70 40,-30 Z" fill="#ffa726"/>
    <ellipse cx="0" cy="0" rx="55" ry="40" fill="#ff9800"/>
    <ellipse cx="5" cy="14" rx="40" ry="20" fill="#ffcc80" opacity="0.8"/>
    ${eye(34,-10,7)}`);
  return '';
}
function bubbles(seed, n, x0, x1, y0, y1) {
  let s = seed, out = '';
  const r = () => { s = (s * 9301 + 49297) % 233280; return s / 233280; };
  for (let i = 0; i < n; i++) {
    const x = x0 + r() * (x1 - x0), y = y0 + r() * (y1 - y0), rad = 3 + r() * 9;
    out += `<circle cx="${x}" cy="${y}" r="${rad}" fill="rgba(255,255,255,0.18)" stroke="rgba(255,255,255,0.7)" stroke-width="1.5"/>`;
  }
  return out;
}
function plant(x, y, h, col) {
  let o = '';
  for (let k = -2; k <= 2; k++) {
    const bend = k * 18;
    o += `<path d="M${x + k * 6},${y} Q${x + k * 10 + bend},${y - h * 0.5} ${x + k * 16 + bend * 1.3},${y - h * (0.8 + 0.2 * ((k + 3) % 2))}" stroke="${col}" stroke-width="${10 - Math.abs(k)}" stroke-linecap="round" fill="none"/>`;
  }
  return o;
}
function tank(x, y, w, h, opts = {}) {
  const gid = 'w' + Math.round(x + y);
  return `
  <defs><linearGradient id="${gid}" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0" stop-color="#5fd0f0"/><stop offset="1" stop-color="#0b5f86"/></linearGradient>
    <radialGradient id="${gid}l" cx="0.5" cy="0" r="0.8"><stop offset="0" stop-color="rgba(255,255,255,0.35)"/><stop offset="1" stop-color="rgba(255,255,255,0)"/></radialGradient></defs>
  <rect x="${x - 10}" y="${y - 22}" width="${w + 20}" height="26" rx="6" fill="#1c2733"/>
  <rect x="${x + 20}" y="${y - 2}" width="${w - 40}" height="6" fill="#fffbe6" opacity="0.9"/>
  <rect x="${x}" y="${y}" width="${w}" height="${h}" fill="url(#${gid})"/>
  <rect x="${x}" y="${y}" width="${w}" height="${h}" fill="url(#${gid}l)"/>
  ${[0.25, 0.55, 0.8].map(t => `<path d="M${x + w * t - 40},${y} L${x + w * t + 20},${y + h} L${x + w * t + 50},${y + h} L${x + w * t - 10},${y} Z" fill="rgba(255,255,255,0.06)"/>`).join('')}
  <clipPath id="${gid}c"><rect x="${x}" y="${y}" width="${w}" height="${h}"/></clipPath>
  <g clip-path="url(#${gid}c)">${opts.inner || ''}
  <path d="M${x},${y + h - 40} Q${x + w * 0.3},${y + h - 60} ${x + w * 0.6},${y + h - 45} T${x + w},${y + h - 50} L${x + w},${y + h} L${x},${y + h} Z" fill="#c9b48a"/>
  ${Array.from({ length: Math.floor(w / 9) }, (_, i) => `<circle cx="${x + 4 + i * 9 + (i % 3) * 2}" cy="${y + h - 14 - (i % 4) * 6}" r="${3 + (i % 3)}" fill="${['#a8926a', '#d8c7a0', '#8f7c5a'][i % 3]}"/>`).join('')}</g>
  <rect x="${x}" y="${y}" width="${w}" height="${h}" fill="none" stroke="#e8f6fb" stroke-width="5" opacity="0.8"/>
  <rect x="${x - 14}" y="${y + h}" width="${w + 28}" height="${opts.stand || 60}" rx="4" fill="#6b4a33"/>
  <rect x="${x - 14}" y="${y + h}" width="${w + 28}" height="10" fill="#3d2a1d"/>
  ${(() => { const st = opts.stand || 60; if (st < 70) return ''; const dw = (w - 20) / 2;
     return [0, 1].map(k => `<rect x="${x + 4 + k * (dw + 12)}" y="${y + h + 22}" width="${dw}" height="${st - 36}" rx="4" fill="none" stroke="#4e3524" stroke-width="5"/>
       <circle cx="${x + 4 + k * (dw + 12) + (k ? 18 : dw - 18)}" cy="${y + h + 22 + (st - 36) / 2}" r="7" fill="#c9a66b"/>`).join(''); })()}`;
}
function title(cx, y, size, line1, line2) {
  const t = (txt, yy, fill, sz) => `
    <text x="${cx}" y="${yy}" text-anchor="middle" font-family="Inter" font-weight="900" font-size="${sz}" fill="none" stroke="#0b2233" stroke-width="${sz * 0.22}" stroke-linejoin="round">${txt}</text>
    <text x="${cx}" y="${yy}" text-anchor="middle" font-family="Inter" font-weight="900" font-size="${sz}" fill="${fill}">${txt}</text>`;
  return t(line1, y, 'url(#tg)', size) + (line2 ? t(line2, y + size * 1.02, '#ffd54f', size * 0.82) : '');
}
const DEFS = `<defs>
  <linearGradient id="tg" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffffff"/><stop offset="1" stop-color="#9ee8ff"/></linearGradient>
  <linearGradient id="bg" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#0e7fa6"/><stop offset="1" stop-color="#062c45"/></linearGradient>
  <radialGradient id="glow" cx="0.5" cy="0.4" r="0.6"><stop offset="0" stop-color="rgba(120,230,255,0.45)"/><stop offset="1" stop-color="rgba(120,230,255,0)"/></radialGradient>
</defs>`;
function badge(x, y, txt, col) {
  const w = txt.length * 22 + 60;
  return `<g transform="translate(${x},${y})"><rect x="0" y="0" width="${w}" height="74" rx="37" fill="${col}" stroke="#0b2233" stroke-width="6"/>
  <text x="${w / 2}" y="50" text-anchor="middle" font-family="Inter" font-weight="900" font-size="38" fill="#fff">${txt}</text></g>`;
}

// ---------- the four images ----------
const W = (w, h, body) => `<!DOCTYPE html><html><body style="margin:0"><svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}" viewBox="0 0 ${w} ${h}">${DEFS}${body}</svg></body></html>`;

const icon = W(512, 512, `
  <rect width="512" height="512" fill="url(#bg)"/><rect width="512" height="512" fill="url(#glow)"/>
  ${tank(46, 120, 420, 250, { stand: 60, inner: plant(110, 360, 150, '#2e9d4a') + plant(400, 360, 120, '#4caf50') + fish(260, 235, 1.25, 'clown') + fish(390, 180, 0.8, 'neon', true) + fish(130, 200, 0.7, 'neon') + bubbles(7, 14, 60, 460, 140, 330) })}
  <text x="256" y="92" text-anchor="middle" font-family="Inter" font-weight="900" font-size="64" fill="none" stroke="#0b2233" stroke-width="14" stroke-linejoin="round">FISH STORE</text>
  <text x="256" y="92" text-anchor="middle" font-family="Inter" font-weight="900" font-size="64" fill="url(#tg)">FISH STORE</text>
  <g transform="translate(256,470)"><rect x="-120" y="-36" width="240" height="60" rx="30" fill="#ffca28" stroke="#0b2233" stroke-width="6"/>
  <text x="0" y="8" text-anchor="middle" font-family="Inter" font-weight="900" font-size="38" fill="#0b2233">TYCOON</text></g>`);

const thumb1 = W(1920, 1080, `
  <rect width="1920" height="1080" fill="url(#bg)"/><rect width="1920" height="1080" fill="url(#glow)"/>
  ${bubbles(3, 40, 0, 1920, 0, 1080)}
  ${tank(260, 470, 1400, 470, { stand: 140, inner:
    plant(380, 930, 300, '#2e9d4a') + plant(520, 930, 220, '#66bb6a') + plant(1450, 930, 330, '#2e7d32') + plant(1560, 930, 200, '#81c784') +
    fish(820, 700, 1.9, 'clown') + fish(1290, 650, 1.15, 'angel', true) + fish(560, 600, 1.1, 'neon') + fish(650, 680, 1.0, 'neon') + fish(1450, 760, 1.0, 'neon', true) +
    fish(1020, 800, 1.3, 'betta', true) + fish(470, 800, 1.1, 'guppy') + bubbles(11, 30, 280, 1640, 500, 880) })}
  ${title(960, 190, 150, 'FISH STORE TYCOON')}
  <text x="960" y="300" text-anchor="middle" font-family="Inter" font-weight="800" font-size="60" fill="#ffffff" stroke="#0b2233" stroke-width="10" paint-order="stroke">Run your own aquarium shop!</text>`);

const thumb2 = W(1920, 1080, `
  <rect width="1920" height="1080" fill="url(#bg)"/><rect width="1920" height="1080" fill="url(#glow)"/>
  ${bubbles(5, 40, 0, 1920, 0, 1080)}
  ${title(960, 170, 120, 'DECORATE YOUR TANKS')}
  ${tank(180, 360, 760, 520, { stand: 120, inner: plant(260, 850, 300, '#2e9d4a') + plant(860, 850, 260, '#43a047') +
    `<g transform="translate(560,760)"><ellipse cx="0" cy="40" rx="120" ry="30" fill="#8d8d8d"/><path d="M-110,40 Q-120,-90 0,-110 Q120,-90 110,40 Z" fill="#efe9dd" stroke="#555" stroke-width="5"/>
      <ellipse cx="-45" cy="-30" rx="30" ry="34" fill="#222"/><ellipse cx="45" cy="-30" rx="30" ry="34" fill="#222"/><path d="M-12,20 L0,-2 L12,20 Z" fill="#222"/>
      <rect x="-50" y="42" width="100" height="22" fill="#222"/></g>` +
    fish(420, 560, 1.2, 'clown') + fish(760, 520, 1.0, 'guppy', true) + bubbles(21, 18, 200, 920, 380, 800) })}
  ${tank(1000, 360, 740, 520, { stand: 120, inner: plant(1060, 850, 340, '#1b5e20') + plant(1160, 850, 280, '#388e3c') + plant(1640, 850, 360, '#2e7d32') + plant(1500, 850, 240, '#66bb6a') +
    `<path d="M1240,850 Q1300,700 1420,720 L1440,740 Q1330,740 1290,850 Z" fill="#6d4c33" stroke="#3e2a1c" stroke-width="5"/>` +
    fish(1380, 590, 1.15, 'angel') + fish(1180, 650, 1.0, 'neon') + fish(1250, 690, 0.95, 'neon') + fish(1560, 600, 1.2, 'gold', true) + bubbles(31, 18, 1020, 1720, 380, 800) })}
  ${badge(250, 960, 'PLANTS', '#43a047')}${badge(640, 960, 'SKULLS', '#757575')}${badge(1030, 960, 'DRIFTWOOD', '#8d6e63')}${badge(1500, 960, 'LIGHTS', '#fbc02d')}`);

const thumb3 = W(1920, 1080, `
  <rect width="1920" height="1080" fill="url(#bg)"/><rect width="1920" height="1080" fill="url(#glow)"/>
  ${bubbles(9, 40, 0, 1920, 0, 1080)}
  ${title(960, 170, 120, 'BUILD YOUR FISH EMPIRE')}
  ${[0, 1, 2].map(i => tank(160 + i * 560, 400, 480, 300, { stand: 80, inner: plant(200 + i * 560, 690, 180, '#2e9d4a') + plant(580 + i * 560, 690, 150, '#66bb6a') +
      fish(330 + i * 560, 540, 1.0, ['clown', 'betta', 'gold'][i], i === 1) + fish(500 + i * 560, 500, 0.8, ['neon', 'guppy', 'neon'][i], true) + bubbles(40 + i, 10, 170 + i * 560, 630 + i * 560, 420, 660) })).join('')}
  ${badge(170, 860, '25+ FISH', '#1e88e5')}${badge(560, 860, 'HIRE STAFF', '#8e24aa')}${badge(1010, 860, 'DELIVERIES', '#ef6c00')}${badge(1460, 860, 'UPGRADES', '#2e7d32')}
  <text x="960" y="1010" text-anchor="middle" font-family="Inter" font-weight="800" font-size="52" fill="#ffd54f" stroke="#0b2233" stroke-width="9" paint-order="stroke">Serve customers • Keep tanks clean • Grow your store</text>`);

(async () => {
  const b = await chromium.launch();
  const out = process.argv[2];
  for (const [name, html, w, h] of [['icon', icon, 512, 512], ['thumbnail-1', thumb1, 1920, 1080], ['thumbnail-2', thumb2, 1920, 1080], ['thumbnail-3', thumb3, 1920, 1080]]) {
    const p = await b.newPage({ viewport: { width: w, height: h }, deviceScaleFactor: 1 });
    await p.setContent(html); await p.waitForTimeout(300);
    await p.screenshot({ path: `${out}/${name}.png`, clip: { x: 0, y: 0, width: w, height: h } });
  }
  await b.close();
  console.log('done');
})();
