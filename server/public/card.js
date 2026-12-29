// صور الفتوى للمشاركة: الفتوى كاملة، وإن طالت وُزّعت على صور متساوية المقاس بخط واحد.
const W = 1080, M = 64, PAD = 58, TOP = 166, FOOT = 116, MAX = 1800, IN = W - 2 * (M + PAD);
const C = { bg: '#f3efe4', box: '#fffdf8', edge: '#e2dccb', ink: '#1b2530', main: '#0f4c5c', ask: '#b4552d', sum: '#94661f', dim: '#6a6558', aya: '#1c6b45', hd: '#0f5f73', nm: '#8a3a1c' };
const NAMES = 'الإمام أحمد|أحمد بن حنبل|البخاري|رواه مسلم|الترمذي|النسائي|أبو داود|أبي داود|ابن ماجه|ابن ماجة|الدارقطني|البيهقي|الطبراني|ابن خزيمة|ابن حبان|شيخ الإسلام ابن تيمية|ابن تيمية|ابن القيم|ابن كثير|ابن قدامة|ابن حجر|ابن رجب|ابن عبد البر|النووي|الشافعي|أبو حنيفة|القرطبي|الشوكاني|الصنعاني|ابن باز|ابن عثيمين|العثيمين|الألباني|الوادعي|الفوزان|الحجوري';
const MARK = new RegExp(`(﴿[^﴾]+﴾|\\{[^}]{3,}\\})|(«[^»]{3,}»|"[^"\\n]{8,}")|(?<![\\p{L}\\p{M}])((?:${NAMES}))(?![\\p{L}\\p{M}])`, 'gu');
const cv = document.createElement('canvas').getContext('2d'), font = (s, b) => `${b ? 700 : 400} ${s}px Amiri, serif`;
const lines = t => String(t || '').replace(/\r/g, '').split(/\n+/).map(x => x.trim().replace(/^#{1,3} /, '#')).filter(Boolean);
const strong = p => /^#|^\*+[^*]+\*+[:：.؟]?$/.test(p) || p.length < 64 && /[:：]\**$/.test(p), clean = p => p.replace(/^#|\*/g, '').trim();

function words(t, color) {
  const seg = []; let at = 0;
  for (const m of t.matchAll(MARK)) { if (m.index > at) seg.push([t.slice(at, m.index), color]); seg.push([m[0], m[1] ? C.aya : m[2] ? C.hd : m[3] ? C.nm : color]); at = m.index + m[0].length; }
  if (at < t.length) seg.push([t.slice(at), color]);
  const out = []; let cur = [];
  for (const [s, c] of seg) s.split(/(\s+)/).forEach(x => { if (!x) return; if (/^\s+$/.test(x)) { if (cur.length) out.push(cur); cur = []; } else cur.push([x, c]); });
  if (cur.length) out.push(cur);
  // الكلمات اللاتينية المتتابعة تبقى معًا حتى لا ينعكس ترتيبها
  return out.reduce((a, w) => { const p = a[a.length - 1], l = x => x.length === 1 && /^[A-Za-z0-9.,:;'’()\-/]*[A-Za-z][A-Za-z0-9.,:;'’()\-/]*$/.test(x[0][0].split(' ').pop()); if (p && l(p) && l(w)) p[0] = [p[0][0] + ' ' + w[0][0], p[0][1]]; else a.push(w); return a; }, []);
}
function wrap(t, size, bold, color, lh, before, stay) {
  cv.font = font(size, bold); const sp = cv.measureText(' ').width, out = []; let row = [], w = 0;
  for (const x of words(t, color)) { const ww = x.reduce((n, [s]) => n + cv.measureText(s).width, 0); if (row.length && w + sp + ww > IN) { out.push({ row, w }); row = []; w = 0; } w += (row.length ? sp : 0) + ww; row.push({ x, ww }); }
  if (row.length) out.push({ row, w });
  return out.map((l, i) => ({ ...l, size, bold, sp, h: size * lh, before: i ? 0 : before, last: i === out.length - 1 || stay, stay: stay || out.length > 2 && (i === 0 || i === out.length - 2) }));
}
function build(f, s) {
  const L = wrap(f.title, s * 1.26, 1, C.ink, 1.62, 0, true);
  for (const [name, text, col] of [['السؤال', f.question, C.ask], ['الملخص', f.summary, C.sum], ['الجواب', f.answer, C.main]]) {
    const ps = lines(text); if (!ps.length) continue;
    L.push(...wrap(name, s * .9, 1, col, 1.7, s * .75, true));
    ps.forEach((p, i) => L.push(...wrap(clean(p), s, strong(p), C.ink, 1.76, i ? s * .22 : 0).map(l => ({ ...l, part: name, col, stay: l.stay || strong(p) }))));
  }
  return L;
}
function paginate(L, H, s) {
  const room = H - TOP - FOOT - 84, pages = []; let a = 0;
  while (a < L.length) {
    const more = a && L[a].part && L[a].part === L[a - 1].part ? wrap('تتمة ' + L[a].part, s * .8, 1, L[a].col, 1.7, 0, true) : [];
    let y = more.reduce((n, l) => n + l.h, 0), b = a, ok = -1;
    while (b < L.length) { const h = L[b].h + (b > a ? L[b].before : 0); if (y + h > room) break; y += h; if (!L[b].stay || b === L.length - 1) ok = b; b++; }
    if (b < L.length) b = ok >= a ? ok + 1 : Math.max(b, a + 1);
    pages.push([...more, ...L.slice(a, b)]); a = b;
  }
  return pages;
}
export function plan(f) {
  let L, s, n = 0;
  const fits = (k, sizes, H = MAX) => sizes.some(z => { const l = build(f, z), p = paginate(l, H, z).length; if (p <= k) { L = l; s = z; n = p; return true; } });
  if (!fits(1, [46, 44, 42, 40], 1350) && !fits(1, [40, 38, 36]) && !fits(2, [40, 38, 36]) && !fits(3, [40, 38, 36]) && !fits(4, [38, 36, 34, 32, 30])) { s = 32; L = build(f, s); n = paginate(L, MAX, s).length; }
  let lo = 1080, hi = MAX; while (lo < hi) { const m = (lo + hi) >> 1; if (paginate(L, m, s).length <= n) hi = m; else lo = m + 1; } // أقصر طول يكفي، فتتساوى الصور
  return { H: lo, size: s, pages: paginate(L, lo, s) };
}
export async function draw(f, host) {
  await Promise.all([400, 700].map(w => document.fonts.load(`${w} 40px Amiri`, 'فتوى')));
  const mark = new Image(); mark.src = '/icon-192.png'; await mark.decode().catch(() => {});
  const { H, pages } = plan(f), out = [];
  for (const [i, rows] of pages.entries()) {
    const c = document.createElement('canvas'); c.width = W; c.height = H; const g = c.getContext('2d'); g.direction = 'rtl'; g.textAlign = 'right'; g.textBaseline = 'alphabetic';
    const say = (t, x, y, size, b, col, al = 'right') => { g.font = font(size, b); g.fillStyle = col; g.textAlign = al; g.fillText(t, x, y); return g.measureText(t).width; };
    g.fillStyle = C.bg; g.fillRect(0, 0, W, H);
    g.fillStyle = C.box; g.fillRect(M, TOP - 8, W - 2 * M, H - TOP - FOOT + 8); g.strokeStyle = C.edge; g.lineWidth = 2; g.strokeRect(M + 1, TOP - 8, W - 2 * M - 2, H - TOP - FOOT + 7);
    g.font = font(34, 1); const tag = `فتوى رقم ${f.id}`, tw = g.measureText(tag).width + 60;
    g.fillStyle = C.main; g.fillRect(M, TOP - 10, W - 2 * M, 10); g.fillRect(W - M - tw, TOP - 92, tw, 84); say(tag, W - M - 30, TOP - 38, 34, 1, '#fff');
    if (pages.length > 1) say(`${i + 1} من ${pages.length}`, W - M - tw - 24, TOP - 38, 30, 1, C.main);
    if (mark.width) { g.save(); g.beginPath(); g.roundRect(M, TOP - 100, 74, 74, 18); g.clip(); g.drawImage(mark, M, TOP - 100, 74, 74); g.restore(); }
    g.direction = 'rtl'; say(f.site, M + 92 , TOP - 50, 36, 1, C.main, 'left');
    let y = TOP + 40; const R = W - M - PAD;
    rows.forEach((l, k) => {
      if (k) y += l.before; g.font = font(l.size, l.bold); g.textAlign = 'right'; const gap = l.last || l.row.length < 2 ? l.sp : l.sp + (IN - l.w) / (l.row.length - 1); let x = R; const base = y + l.h * .5 + l.size * .32;
      for (const { x: ps, ww } of l.row) { let px = x; for (const [t, col] of ps) { g.fillStyle = col; g.fillText(t, px, base); px -= g.measureText(t).width; } x -= ww + gap; }
      y += l.h;
    });
    const by = H - FOOT + 62; let bs = 32; g.font = font(bs, 0); const url = `${host}/f/${f.id}`, by1 = `المجيب: ${f.by}`; g.font = font(28, 0); const uw = g.measureText(url).width; g.font = font(bs, 0); while (g.measureText(by1).width > W - 2 * M - uw - 40 && bs > 20) g.font = font(--bs, 0);
    say(by1, W - M, by, bs, 0, C.dim); g.direction = 'ltr'; say(url, M, by, 28, 0, C.dim, 'left');
    out.push(await new Promise(r => c.toBlob(r, 'image/png')));
  }
  return out;
}
