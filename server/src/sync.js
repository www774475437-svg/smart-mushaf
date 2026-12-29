// الربط بتطبيق الشيخ سلمان: يقرأ ما نشره الشيخ للعامة في تطبيقه، ولا يكتب فيه شيئًا.
// يُقرأ مستند صغير واحد كل مرة، ولا تُقرأ الأجوبة إلا إذا تغيّر.
import { saveF, settings } from './store.js';
import { autoTitle, weakTitle, plain } from './text.js';
import { sha } from './auth.js';
import { announce } from './notify.js';

const val = v => v == null ? null : 'stringValue' in v ? v.stringValue : 'timestampValue' in v ? v.timestampValue : 'booleanValue' in v ? v.booleanValue : 'integerValue' in v ? +v.integerValue : 'arrayValue' in v ? (v.arrayValue.values || []).map(val) : null;
const MAP = { hajj: 'hajj', nikah: 'nikah', akhlaq: 'akhlaq' };
async function col(env, name) {
  const out = []; let t = '';
  for (let i = 0; i < 12; i++) {
    const r = await fetch(`https://firestore.googleapis.com/v1/projects/${env.ALEMAD_PROJECT}/databases/(default)/documents/${name}?pageSize=300${t ? '&pageToken=' + encodeURIComponent(t) : ''}`);
    if (!r.ok) throw new Error(`${name} ${r.status}`);
    const j = await r.json();
    for (const d of j.documents || []) out.push([d.name.split('/').pop(), Object.fromEntries(Object.entries(d.fields || {}).map(([k, v]) => [k, val(v)]))]);
    if (!(t = j.nextPageToken)) return out;
  }
  throw new Error(name + ' too long');
}
const day = s => { const t = Date.parse(String(s || '') + 'T09:00:00+03:00'); return t || null; };

export async function syncAlemad(env, force = false) {
  const db = env.DB, st = await settings(db);
  const v = await fetch(`https://firestore.googleapis.com/v1/projects/${env.ALEMAD_PROJECT}/databases/(default)/documents/answers/_ver`);
  if (!v.ok) throw new Error('ver ' + v.status);
  const ver = val((await v.json()).fields?.at) || '';
  // المجدول ينشر في وقته دون أن تتغيّر العلامة، فننظر إليه أيضًا
  const due = +(st.alemad_next || 0), hourly = Date.now() - +(st.alemad_at || 0) > 6 * 3600e3;
  if (!force && ver === st.alemad_ver && !(due && Date.now() >= due) && !hourly) return { same: true };
  const [answers, edits] = await Promise.all([col(env, 'answers'), col(env, 'titleEdits')]);
  const ed = new Map(edits), items = []; let next = 0;
  for (const [id, a] of answers) {
    if (id.startsWith('_') || a.type !== 'fatwa' || !a.answer?.trim()) continue;
    const at = a.publishAt ? Date.parse(a.publishAt) : 0;
    if (at > Date.now()) { next = next ? Math.min(next, at) : at; continue; }
    items.push({ id: 'alemad:' + id, a, at });
  }
  // أجوبة موقع الشيخ التي يعرضها تطبيقه، وما فُرز من قناته سؤالًا وجوابًا ينتظر مراجعة المشرف
  if (hourly || force) try {
    const r = await fetch(env.ALEMAD_SITE + 'assets/assets/data/fatwas.json');
    if (r.ok) for (const a of await r.json()) if (a.type === 'fatwa' && a.question?.trim() && a.answer?.trim()) items.push({ id: 'alemad:' + a.id, a, at: 0, review: String(a.id).startsWith('tg-') });
  } catch (e) { console.log('site list', String(e)); }
  // السؤال الواحد إذا نُشر مرتين يبقى أحدثه، وينتظر الآخر المراجعة
  const last = new Map();
  for (const it of items) { const k = plain((ed.get(it.id.slice(7)) || {}).question || it.a.question || '').replace(/[^\p{L}\p{N}]+/gu, ''); if (k.length < 12) continue; const o = last.get(k), t = it.at || day(it.a.date) || 0; if (!o) last.set(k, { it, t }); else if (t >= o.t) { o.it.review = true; last.set(k, { it, t }); } else it.review = true; }
  const rows = new Map((await db.prepare("SELECT id,ext,sig,locked,state,title FROM fatwas WHERE ext LIKE 'alemad:%'").all()).results.map(x => [x.ext, x]));
  const chapters = new Set((await db.prepare('SELECT id FROM chapters').all()).results.map(x => x.id));
  const first = !st.alemad_ver; let added = 0, changed = 0, hidden = 0;
  for (const it of items) {
    const e = ed.get(it.id.slice(7)) || {}, a = { ...it.a };
    for (const k of ['title', 'question', 'answer', 'chapter']) if (e[k]) a[k] = e[k];
    // عبارة موقع الشيخ تكرر العنوان في أول الجواب
    const q = (a.question || '').trim(); let ans = a.answer.trim(); if (q && plain(ans).startsWith(plain(q)) && ans.length > q.length + 40) ans = ans.slice(q.length).trim();
    const title = weakTitle(a.title, q) ? autoTitle(q || ans) : a.title.trim(), state = e.hidden === true ? 'hidden' : it.review ? 'review' : 'published';
    const sig = (await sha(JSON.stringify([title, q, ans, a.chapter, a.audio, state]))).slice(0, 24), row = rows.get(it.id);
    if (row?.sig === sig) continue;
    const f = { ext: it.id, sheikh_id: 1, question: q, answer: ans, audio: a.audio || '', source: a.source || '', sig, by: 'sync' };
    // ما عدّله المشرفون هنا (العنوان والباب) لا يُمسح، ونص الشيخ يتبع تطبيقه
    if (!row || !row.locked) { f.title = title; f.chapter = chapters.has(MAP[a.chapter] || a.chapter) ? (MAP[a.chapter] || a.chapter) : 'mutafarriq'; }
    else f.title = row.title;
    if (!row) { f.state = state; f.published_at = it.at || day(a.date) || Date.now(); }
    else if (state === 'hidden') f.state = 'hidden';
    else if (!row.locked) f.state = state;
    // إذا غيّر الشيخ جوابه سقط الملخص القديم حتى يُعتمد من جديد، فلا يخالف الملخصُ الجواب
    if (row) { f.id = row.id; const o = await db.prepare('SELECT answer FROM fatwas WHERE id=?').bind(row.id).first(); if (o.answer !== ans) f.summary = ''; }
    const id = await saveF(db, f);
    if (row) changed++; else { added++; if (!first && state === 'published') await announce(env, id); }
  }
  // ما حذفه الشيخ من تطبيقه يُخفى هنا (ولا يُمحى)
  const live = new Set(answers.map(([id]) => 'alemad:' + id));
  if (answers.length) for (const [ext, r] of rows) if (!/^alemad:(tg-|site-)/.test(ext) && !live.has(ext) && r.state === 'published') { await saveF(db, { id: r.id, title: r.title, state: 'hidden' }); hidden++; }
  await db.batch([['alemad_ver', ver], ['alemad_next', String(next)], ['alemad_at', String(hourly || force ? Date.now() : st.alemad_at || 0)]].map(([k, v]) => db.prepare('INSERT INTO settings(k,v) VALUES(?,?) ON CONFLICT(k) DO UPDATE SET v=excluded.v').bind(k, v)));
  return { added, changed, hidden };
}
