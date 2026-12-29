import { indexText, ftsQuery, stem, tokens, refNumbers, autoTitle, plain } from './text.js';

export const CARD = `f.id, f.title, f.question, f.summary, substr(f.answer,1,260) AS head, f.chapter, c.name AS chapter_name, f.sheikh_id, s.name AS sheikh, s.slug, s.title AS sheikh_title, f.published_at, f.updated_at, f.views, f.featured, f.modern, f.audio<>'' AS has_audio, f.state`;
const FROM = 'FROM fatwas f JOIN sheikhs s ON s.id=f.sheikh_id LEFT JOIN chapters c ON c.id=f.chapter';
export const PER = 20;

/** قائمة فتاوى منشورة. */
export async function listF(db, { chapter, sheikh, sort = 'new', featured, modern, session, page = 1, per = PER } = {}) {
  const w = ["f.state='published'"], b = [];
  if (chapter) { w.push('f.chapter IN (SELECT id FROM chapters WHERE id=? OR parent=?)'); b.push(chapter, chapter); }
  if (sheikh) { w.push('f.sheikh_id=?'); b.push(sheikh); }
  if (featured) w.push('f.featured=1'); if (modern) w.push('f.modern=1');
  if (session) { w.push('f.session_id=?'); b.push(session); }
  const order = { read: 'f.views DESC, f.id DESC', old: 'f.published_at, f.id', useful: 'f.yes-f.no DESC, f.id DESC' }[sort] || 'f.published_at DESC, f.id DESC';
  page = Math.min(Math.max(1, page | 0 || 1), 5000);
  const [rows, n] = await db.batch([
    db.prepare(`SELECT ${CARD} ${FROM} WHERE ${w.join(' AND ')} ORDER BY ${order} LIMIT ? OFFSET ?`).bind(...b, per, (page - 1) * per),
    db.prepare(`SELECT count(*) AS n FROM fatwas f WHERE ${w.join(' AND ')}`).bind(...b)]);
  return { items: rows.results, total: n.results[0].n, page, pages: Math.max(1, Math.ceil(n.results[0].n / per)) };
}
export async function search(db, q, { chapter, sheikh, page = 1, any = false, per = PER, not = 0 } = {}) {
  const num = plain(q).trim().match(/^#?(\d{1,7})$/);
  if (num) { const r = await db.prepare(`SELECT ${CARD} ${FROM} WHERE f.state='published' AND f.id=?`).bind(+num[1]).all(); return { items: r.results, total: r.results.length, page: 1, pages: 1, number: true }; }
  const run = async any => {
    const m = ftsQuery(q, any); if (!m) return { items: [], total: 0, page: 1, pages: 1 };
    const w = ["fts MATCH ?", "f.state='published'"], b = [m];
    if (chapter) { w.push('f.chapter IN (SELECT id FROM chapters WHERE id=? OR parent=?)'); b.push(chapter, chapter); }
    if (sheikh) { w.push('f.sheikh_id=?'); b.push(sheikh); }
    if (not) { w.push('f.id<>?'); b.push(not); }
    const p = Math.min(Math.max(1, page | 0 || 1), 200);
    const [rows, n] = await db.batch([
      db.prepare(`SELECT ${CARD}, bm25(fts, 8.0, 4.0, 1.0) AS rank ${FROM} JOIN fts ON fts.rowid=f.id WHERE ${w.join(' AND ')} ORDER BY rank LIMIT ? OFFSET ?`).bind(...b, per, (p - 1) * per),
      db.prepare(`SELECT count(*) AS n FROM fts JOIN fatwas f ON f.id=fts.rowid WHERE ${w.join(' AND ')}`).bind(...b)]);
    return { items: rows.results, total: n.results[0].n, page: p, pages: Math.max(1, Math.ceil(n.results[0].n / per)) };
  };
  // المشابه: لا يكفي أن تتفق كلمة واحدة، بل كلمتان فأكثر بحسب طول السؤال
  if (any) { const r = await run(true), w = ftsQuery(q, true).match(/"([^"]+)"/g)?.map(x => x.slice(1, -1)) || [], need = w.length < 3 ? 1 : w.length < 9 ? 2 : 3; r.items = r.items.filter(x => { const t = new Set(tokens(`${x.title} ${x.question}`).map(stem)); return w.filter(k => t.has(k)).length >= need; }); return r; }
  const r = await run(false);
  return r.total || page > 1 ? r : { ...await run(true), near: true };
}
/** الفتوى كاملة، ومعها ما أحالت إليه وما أحال إليها وما يشبهها. */
export async function one(db, id, all = false) {
  const f = await db.prepare(`SELECT f.*, c.name AS chapter_name, c.parent, p.name AS parent_name, s.name AS sheikh, s.slug, s.title AS sheikh_title, s.kind ${FROM} LEFT JOIN chapters p ON p.id=c.parent WHERE f.id=? ${all ? '' : "AND f.state='published'"}`).bind(id).first();
  if (!f) return null;
  const [to, back, nx, pv] = await db.batch([
    db.prepare(`SELECT f.id, f.title FROM refs r JOIN fatwas f ON f.id=r.ref_id WHERE r.fatwa_id=? AND f.state='published' ORDER BY f.id`).bind(id),
    db.prepare(`SELECT f.id, f.title FROM refs r JOIN fatwas f ON f.id=r.fatwa_id WHERE r.ref_id=? AND f.state='published' ORDER BY f.id DESC LIMIT 12`).bind(id),
    db.prepare(`SELECT id,title FROM fatwas WHERE state='published' AND chapter=? AND id>? ORDER BY id LIMIT 1`).bind(f.chapter, id),
    db.prepare(`SELECT id,title FROM fatwas WHERE state='published' AND chapter=? AND id<? ORDER BY id DESC LIMIT 1`).bind(f.chapter, id)]);
  f.refs = to.results; f.back = back.results; f.next = nx.results[0] || null; f.prev = pv.results[0] || null;
  const known = new Set([id, ...f.refs.map(x => x.id)]);
  f.related = (await search(db, `${f.title} ${f.question}`.slice(0, 400), { any: true, per: 9, not: id })).items.filter(x => !known.has(x.id)).slice(0, 6);
  if (f.related.length < 4) { const seen = new Set([...known, ...f.related.map(x => x.id)]); f.related.push(...(await listF(db, { chapter: f.chapter, per: 10 })).items.filter(x => !seen.has(x.id)).slice(0, 6 - f.related.length)); }
  return f;
}
export const chaptersOf = async db => {
  const [c, n] = await db.batch([db.prepare('SELECT * FROM chapters ORDER BY ord, name'), db.prepare("SELECT chapter, count(*) AS n FROM fatwas WHERE state='published' GROUP BY chapter")]);
  const m = new Map(n.results.map(x => [x.chapter, x.n])), all = c.results.map(x => ({ ...x, own: m.get(x.id) || 0 }));
  return all.filter(x => !x.parent).map(x => { const subs = all.filter(y => y.parent === x.id).map(y => ({ ...y, n: y.own })); return { ...x, subs, n: x.own + subs.reduce((a, y) => a + y.n, 0) }; });
};
export const sheikhsOf = async db => (await db.prepare(`SELECT s.id,s.slug,s.name,s.title,s.kind,s.bio,s.links,s.accepts, (SELECT count(*) FROM fatwas f WHERE f.sheikh_id=s.id AND f.state='published') AS n FROM sheikhs s WHERE s.active=1 ORDER BY s.ord, s.id`).all()).results.map(s => ({ ...s, links: JSON.parse(s.links || '[]') }));
export const settings = async db => Object.fromEntries((await db.prepare('SELECT k,v FROM settings').all()).results.map(x => [x.k, x.v]));
export const sessionsOf = async db => { const now = Date.now(); return (await db.prepare(`SELECT x.*, s.name AS sheikh, s.slug, s.title AS sheikh_title FROM sessions x JOIN sheikhs s ON s.id=x.sheikh_id WHERE x.ends>? ORDER BY x.starts LIMIT 20`).bind(now - 14 * 864e5).all()).results.map(x => ({ ...x, state: x.closed || x.ends < now ? 'done' : x.starts <= now ? 'open' : 'soon' })); };

/** حفظ فتوى (جديدة أو معدّلة) مع فهرس البحث والإحالات. */
export async function saveF(db, f) {
  const now = Date.now();
  f.title = (f.title || '').trim() || autoTitle(f.question || f.answer);
  if (f.state === 'published' && !f.published_at) f.published_at = now;
  const cols = ['ext', 'sheikh_id', 'chapter', 'title', 'question', 'summary', 'answer', 'audio', 'source', 'state', 'featured', 'modern', 'session_id', 'sig', 'locked', 'published_at', 'by'];
  const have = cols.filter(k => f[k] !== undefined);
  if (f.id) await db.prepare(`UPDATE fatwas SET ${have.map(k => k + '=?').join(',')}, updated_at=? WHERE id=?`).bind(...have.map(k => f[k]), now, f.id).run();
  else f.id = (await db.prepare(`INSERT INTO fatwas(${have.join(',')}, updated_at) VALUES(${have.map(() => '?').join(',')}, ?) RETURNING id`).bind(...have.map(k => f[k]), now).first()).id;
  const row = await db.prepare('SELECT title,question,answer FROM fatwas WHERE id=?').bind(f.id).first();
  const nums = refNumbers(row.answer).filter(n => n !== f.id);
  await db.batch([
    db.prepare('DELETE FROM fts WHERE rowid=?').bind(f.id),
    db.prepare('INSERT INTO fts(rowid,title,question,answer) VALUES(?,?,?,?)').bind(f.id, indexText(row.title), indexText(row.question), indexText(row.answer)),
    db.prepare('DELETE FROM refs WHERE fatwa_id=?').bind(f.id),
    ...nums.map(n => db.prepare('INSERT OR IGNORE INTO refs(fatwa_id,ref_id) SELECT ?, id FROM fatwas WHERE id=?').bind(f.id, n))]);
  return f.id;
}
export const logIt = (db, email, what, about = '') => db.prepare('INSERT INTO log(email,what,about,at) VALUES(?,?,?,?)').bind(email, what, String(about).slice(0, 140), Date.now()).run();
/** حدّ للطلبات المتكررة: false إذا تجاوزه. */
export async function allow(db, key, max, ms) {
  const now = Date.now();
  const r = await db.prepare('INSERT INTO hits(k,n,until) VALUES(?,1,?) ON CONFLICT(k) DO UPDATE SET n=CASE WHEN until<? THEN 1 ELSE n+1 END, until=CASE WHEN until<? THEN ? ELSE until END RETURNING n').bind(key, now + ms, now, now, now + ms).first();
  return r.n <= max;
}
