// Renders docs/settings/<lang>/*.png from the real settings code.
// usage: node tools/settings_preview.js   (needs lua5.1 and playwright)
// Texts, order, sizes and offsets come from UI/Settings.lua; fonts and frame art
// are substitutes, because Blizzard's are not redistributable.
const { execFileSync } = require('child_process');
const fs = require('fs'), path = require('path');
const { chromium } = require('playwright');
const root = path.resolve(__dirname, '..');
const NAMES = ['overview', 'general', 'lfg', 'raid-assist', 'rules', 'notifications', 'compatibility'];

function build({ data, pageIndex }) {
  const FONT = { GameFontNormalLarge: [16, '#ffd100'], GameFontNormal: [12, '#ffd100'], GameFontHighlight: [12, '#fff'],
    GameFontHighlightSmall: [10, '#fff'], GameFontDisableSmall: [10, '#9a9a9a'] };
  const el = (cls, parent, text) => { const e = document.createElement('div'); e.className = cls; if (text) e.textContent = text; parent.append(e); return e; };
  document.body.innerHTML = '';
  const win = el('win', document.body), side = el('side', win), pane = el('pane', win);
  data.pages.forEach((p, i) => el('cat' + (i ? ' sub' : '') + (i === pageIndex ? ' on' : ''), side, p.title));
  const page = data.nodes[data.pages[pageIndex].id - 1];
  const scroll = data.nodes.find(n => n.parent === page.id && n.child);
  const top = scroll ? scroll.child : page.id, width = scroll ? 600 : 620;
  const box = { [top]: { x: 0, y: 0, w: width, h: 0 } };
  const inside = n => { while (n && n.id !== top) n = data.nodes[n.parent - 1]; return !!n; };
  let bottom = 0;
  for (const n of data.nodes) {
    if (n.id === top || !inside(n)) continue;
    const size = { CheckButton: [32, 32] }[n.kind] || [0, 0];
    let w = n.w ?? size[0], h = n.h ?? size[1], left = null, right = null, yTop = null, mid = null;
    for (const q of n.points) {
      const r = box[q.rel]; if (!r) continue;
      const rx = r.x + (/RIGHT/.test(q.rp) ? r.w : /LEFT/.test(q.rp) ? 0 : r.w / 2) + q.x;
      const ry = r.y + (/BOTTOM/.test(q.rp) ? r.h : /TOP/.test(q.rp) ? 0 : r.h / 2) - q.y;
      if (/RIGHT/.test(q.p)) right = rx; else left = rx;
      if (/TOP/.test(q.p)) yTop = ry; else if (q.p === 'LEFT') mid = ry;
    }
    if (left === null) left = right - w;
    const text = n.kind === 'FontString';
    if (text && right !== null) w = right - left;
    let e = null;
    if (text && n.text) {
      const [size, color] = FONT[n.template] || FONT.GameFontNormal;
      e = el('fs', pane, n.text); e.style.fontSize = size + 'px';
      e.style.color = n.color ? `rgb(${n.color.map(c => c * 255)})` : color;
      if (w) e.style.width = w + 'px'; else e.style.whiteSpace = 'pre';
      h = e.offsetHeight; if (!w) w = e.offsetWidth;
    } else if (n.kind === 'CheckButton') { e = el('check' + (n.checked ? ' yes' : ''), pane); }
    else if (n.kind === 'Button') { e = el('btn', pane, n.text); }
    else if (n.kind === 'EditBox') { e = el('edit', pane, n.text); }
    else if (/UIDropDownMenu/.test(n.template)) { e = el('drop', pane); el('val', e, n.text); }
    const y = yTop ?? mid - h / 2;
    box[n.id] = { x: left, y, w, h };
    if (e) { e.style.left = left + 'px'; e.style.top = y + 'px'; if (!text) { e.style.width = w + 'px'; e.style.height = h + 'px'; } }
    bottom = Math.max(bottom, y + h);
  }
  pane.style.height = Math.ceil(bottom + 20) + 'px';
  // Overlapping texts would be a real layout bug in the addon.
  const fs = [...pane.querySelectorAll('.fs')].map(e => [e, e.getBoundingClientRect()]);
  const clash = [];
  fs.forEach(([a, r], i) => fs.slice(i + 1).forEach(([b, s]) => {
    if (r.left < s.right - 1 && s.left < r.right - 1 && r.top < s.bottom - 2 && s.top < r.bottom - 2) clash.push(a.textContent.slice(0, 50) + ' × ' + b.textContent.slice(0, 50));
  }));
  return { clash, bottom };
}

const css = `body{margin:0;background:#0c0c0f;font-family:"Noto Sans","DejaVu Sans",sans-serif;display:inline-block}
.win{display:flex;width:850px;background:#15130f;border:2px solid #6b5a33;box-sizing:border-box}
.side{width:200px;padding:14px 8px;border-right:1px solid #4a3f26;font-size:12px;color:#ffd100;box-sizing:border-box;flex:none}
.cat{padding:5px 8px;border-radius:3px;margin-bottom:2px}.sub{padding-left:20px;color:#fff}.on{background:#5b4512;color:#ffd100}
.pane{position:relative;flex:1;min-height:330px;margin:8px;background:#0b0b0d}
.pane>div{position:absolute;box-sizing:border-box}.fs{line-height:1.25;white-space:pre-wrap;text-shadow:1px 1px 0 #000}
.check::before{content:"";position:absolute;inset:7px;border:1px solid #8d7a4c;border-radius:3px;background:#1d1b17}
.yes::after{content:"";position:absolute;left:12px;top:7px;width:6px;height:12px;border:solid #ffd100;border-width:0 3px 3px 0;transform:rotate(42deg)}
.btn{background:linear-gradient(#8c1a12,#5a0d08);border:1px solid #a98a45;border-radius:3px;color:#ffd100;font-size:11px;display:flex;align-items:center;justify-content:center;white-space:nowrap}
.edit{background:#050505;border:1px solid #77705f;border-radius:3px;color:#fff;font-size:12px;line-height:20px;padding:0 6px;overflow:hidden;white-space:nowrap}
.val{position:absolute;left:18px;right:18px;top:3px;height:24px;border:1px solid #77705f;border-radius:3px;background:#1a1815;color:#fff;font-size:11px;line-height:22px;padding:0 26px 0 8px;text-align:right;overflow:hidden;white-space:nowrap}
.val::after{content:"";position:absolute;right:8px;top:9px;border:5px solid transparent;border-top-color:#ffd100}`;

(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 900, height: 700 }, deviceScaleFactor: 2 });
  await page.setContent(`<style>${css}</style>`);
  let failed = false;
  for (const [lang, dir] of [['ukUA', 'uk'], ['enUS', 'en']]) {
    const data = JSON.parse(execFileSync('lua5.1', ['settings_preview.lua', lang], { cwd: __dirname, maxBuffer: 1 << 26 }));
    const out = path.join(root, 'docs', 'settings', dir); fs.mkdirSync(out, { recursive: true });
    for (let i = 0; i < data.pages.length; i++) {
      const { clash, bottom } = await page.evaluate(build, { data, pageIndex: i });
      if (clash.length || bottom > 1550) { failed = true; console.log('LAYOUT', dir, NAMES[i], Math.round(bottom), clash); }
      await page.locator('.win').screenshot({ path: path.join(out, NAMES[i] + '.png') });
    }
    console.log(dir, data.pages.length, 'pages');
  }
  await browser.close();
  if (failed) process.exitCode = 1;
})();
