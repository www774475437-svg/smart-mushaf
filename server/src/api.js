import { who, sha } from './auth.js';
import { listF, search, one, chaptersOf, sheikhsOf, settings, sessionsOf, saveF, logIt, allow, CARD } from './store.js';
import { autoTitle, dates, plain } from './text.js';
import { push, mail, announce, topicOf, flush } from './notify.js';
import { syncAlemad } from './sync.js';
import { suggest } from './summary.js';

export class Err extends Error { constructor(msg, code = 400) { super(msg); this.code = code; } }
const need = (x, msg, code) => { if (!x) throw new Err(msg, code); return x; };
const str = (v, max, name, min = 0) => { const s = String(v ?? '').replace(/\u0000/g, '').trim(); if (s.length > max) throw new Err(`${name || 'النص'} أطول من المسموح (${max} حرف)`); if (s.length < min) throw new Err(`اكتب ${name || 'النص'}`); return s; };
const int = v => Number.isInteger(+v) && +v > 0 ? +v : 0;
const link = v => { const s = str(v, 400, 'الرابط'); if (s && !/^https:\/\/[^\s"'<>]+$/.test(s)) throw new Err('الرابط يجب أن يبدأ بـ https://'); return s; };
export const EMAIL = /^[^\s@<>"',;]+@[^\s@<>"',;]+\.[^\s@<>"',;]{2,}$/;
const view = f => ({ ...f, dates: dates(f.published_at) });
const cards = r => ({ ...r, items: r.items.map(view) });

const isStaff = u => need(u?.role, 'هذه الصفحة للمشايخ والمشرفين', 403) && u;
const isOwner = u => need(u?.role === 'owner', 'هذا للمدير العام وحده', 403) && u;
const canAnswer = u => u.sheikh;
/** من يرى السؤال: المدير والمشرف كل شيء، والشيخ ما وُجّه إليه أو كان لأي شيخ. */
const seesQ = (u, q) => u.role !== 'sheikh' || !q.sheikh_id || q.sheikh_id === u.sheikh || q.answered_by === u.sheikh;
const editsF = (u, f) => u.role !== 'sheikh' || f.sheikh_id === u.sheikh;
const pubQ = q => ({ id: q.id, name: q.name, country: q.country, text: q.text, chapter: q.chapter, sheikh_id: q.sheikh_id, sheikh: q.sheikh || '', private: q.private, state: q.state, parent: q.parent, answer: q.answer, fatwa_id: q.fatwa_id, fatwa_title: q.fatwa_title || '', at: q.at, answered_at: q.answered_at, answered: q.answered || '', session_id: q.session_id });
const QCOLS = `q.*, s.name AS sheikh, a.name AS answered, f.title AS fatwa_title FROM questions q LEFT JOIN sheikhs s ON s.id=q.sheikh_id LEFT JOIN sheikhs a ON a.id=q.answered_by LEFT JOIN fatwas f ON f.id=q.fatwa_id`;

export async function api(req, env, ctx, url) {
  const db = env.DB, path = url.pathname.slice(4), m = req.method, P = url.searchParams, ip = req.headers.get('cf-connecting-ip') || 'local';
  let body = {};
  if (m !== 'GET') {
    if (+(req.headers.get('content-length') || 0) > 400000) throw new Err('المحتوى كبير', 413);
    const raw = await req.text(); if (raw.length > 400000) throw new Err('المحتوى كبير', 413);
    try { body = raw ? JSON.parse(raw) : {}; } catch { throw new Err('طلب غير صحيح'); }
    if (!body || typeof body !== 'object' || Array.isArray(body)) throw new Err('طلب غير صحيح');
  }
  let mm; const at = re => (mm = path.match(re));
  const filt = { chapter: P.get('chapter') || '', sheikh: int(P.get('sheikh')), page: int(P.get('page')) || 1 };

  // ————— للجميع
  if (m === 'GET') {
    if (path === '/home') {
      const [fresh, read, featured, ch, sh, ses, st] = await Promise.all([listF(db, { per: 12 }), listF(db, { sort: 'read', per: 8 }), listF(db, { featured: 1, per: 8 }), chaptersOf(db), sheikhsOf(db), sessionsOf(db), settings(db)]);
      return { name: env.SITE_NAME, fresh: fresh.items.map(view), total: fresh.total, read: read.items.map(view), featured: featured.items.map(view), chapters: ch, sheikhs: sh, sessions: ses.filter(x => x.state !== 'done'), notice: st.notice || '', ask: st.ask !== 'off' };
    }
    if (path === '/fatwas') return cards(await listF(db, { ...filt, sort: P.get('sort') || 'new', featured: P.get('featured'), modern: P.get('modern'), session: int(P.get('session')) }));
    if (path === '/search') return cards(await search(db, str(P.get('q'), 200), filt));
    if (path === '/similar') return { items: (await search(db, str(P.get('q'), 600).slice(0, 500), { any: true, per: 5 })).items.map(view) };
    if (at(/^\/fatwa\/(\d+)$/)) { const f = need(await one(db, +mm[1]), 'لم نجد هذه الفتوى', 404); delete f.by; delete f.sig; return { ...view(f), updated: dates(f.updated_at) }; }
    if (path === '/chapters') return { items: await chaptersOf(db) };
    if (path === '/sheikhs') return { items: await sheikhsOf(db) };
    if (path === '/sessions') return { items: await sessionsOf(db) };
    if (path === '/config') return { name: env.SITE_NAME, site: env.SITE_URL || url.origin, firebase: env.FB_API_KEY ? { apiKey: env.FB_API_KEY, authDomain: env.FB_AUTH_DOMAIN, projectId: env.FB_PROJECT, appId: env.FB_APP_ID } : null };
  }
  if (m === 'POST' && at(/^\/fatwa\/(\d+)\/(view|vote|report)$/)) {
    const id = +mm[1], who1 = (await sha('v' + ip + (req.headers.get('user-agent') || '') + id)).slice(0, 24), act = mm[2];
    need(await db.prepare("SELECT 1 FROM fatwas WHERE id=? AND state='published'").bind(id).first(), 'لم نجد هذه الفتوى', 404);
    if (act === 'view') { if (await allow(db, 'view:' + who1, 1, 6 * 3600e3)) await db.prepare('UPDATE fatwas SET views=views+1 WHERE id=?').bind(id).run(); return { ok: true }; }
    if (act === 'vote') {
      const v = body.yes ? 1 : -1, r = await db.prepare('INSERT OR IGNORE INTO votes(fatwa_id,who,v) VALUES(?,?,?)').bind(id, who1, v).run();
      if (r.meta.changes) await db.prepare(`UPDATE fatwas SET ${v > 0 ? 'yes=yes+1' : 'no=no+1'} WHERE id=?`).bind(id).run(); return { ok: true };
    }
    need(await allow(db, 'rep:' + ip, 6, 3600e3), 'أرسلت عدة ملاحظات، حاول لاحقًا', 429);
    await db.prepare('INSERT INTO reports(fatwa_id,text,at) VALUES(?,?,?)').bind(id, str(body.text, 1500, 'الملاحظة', 4), Date.now()).run(); return { ok: true };
  }

  // ————— من سجّل دخوله
  const u = need(await who(req, env), 'سجّل دخولك أولًا', 401);
  if (path === '/me' && m === 'GET') {
    const [un, saves] = await db.batch([db.prepare("SELECT count(*) AS n FROM questions WHERE uid=? AND state='answered' AND seen=0").bind(u.uid), db.prepare('SELECT fatwa_id FROM saves WHERE uid=? ORDER BY at DESC LIMIT 1000').bind(u.uid)]);
    return { email: u.email, name: u.name, verified: u.verified, role: u.role || '', sheikh: u.sheikh || 0, staff_name: u.staffName || '', mail_ok: u.mail_ok, unseen: un.results[0].n, saves: saves.results.map(x => x.fatwa_id), topic: await topicOf(u.uid) };
  }
  if (path === '/me' && m === 'POST') { await db.prepare('UPDATE users SET name=?, mail_ok=? WHERE uid=?').bind(str(body.name ?? u.name, 60, 'الاسم'), body.mail_ok === false ? 0 : 1, u.uid).run(); return { ok: true }; }
  if (path === '/me' && m === 'DELETE') {
    if (u.role) throw new Err('حسابك من حسابات الإدارة، يزيله المدير العام أولًا');
    // تبقى الفتوى المنشورة لأنها بلا اسم، ويُمحى كل ما يدل على صاحبها
    await db.batch(['DELETE FROM questions WHERE uid=?', 'DELETE FROM saves WHERE uid=?', 'DELETE FROM users WHERE uid=?'].map(s => db.prepare(s).bind(u.uid))); return { ok: true };
  }
  if (path === '/saves' && m === 'GET') return { items: (await db.prepare(`SELECT ${CARD} FROM saves v JOIN fatwas f ON f.id=v.fatwa_id JOIN sheikhs s ON s.id=f.sheikh_id LEFT JOIN chapters c ON c.id=f.chapter WHERE v.uid=? AND f.state='published' ORDER BY v.at DESC LIMIT 300`).bind(u.uid).all()).results.map(view) };
  if (path === '/saves' && m === 'POST') { const id = int(body.id); if (body.on === false) await db.prepare('DELETE FROM saves WHERE uid=? AND fatwa_id=?').bind(u.uid, id).run(); else await db.prepare('INSERT OR IGNORE INTO saves(uid,fatwa_id,at) SELECT ?, id, ? FROM fatwas WHERE id=?').bind(u.uid, Date.now(), id).run(); return { ok: true }; }

  if (path === '/questions' && m === 'GET') return { items: (await db.prepare(`SELECT ${QCOLS} WHERE q.uid=? ORDER BY q.id DESC LIMIT 100`).bind(u.uid).all()).results.map(pubQ) };
  if (path === '/questions' && m === 'POST') {
    need(!u.blocked, 'لا يمكنك إرسال الأسئلة الآن', 403);
    need((await settings(db)).ask !== 'off', 'استقبال الأسئلة متوقف مؤقتًا، ويعود قريبًا إن شاء الله');
    const text = str(body.text, 4000, 'سؤالك', 10); let sheikh = int(body.sheikh), session = int(body.session), parent = int(body.parent);
    if (sheikh) need(await db.prepare('SELECT 1 FROM sheikhs WHERE id=? AND active=1 AND accepts=1').bind(sheikh).first(), 'هذا الشيخ لا يستقبل الأسئلة الآن، اختر غيره أو «أي شيخ»');
    if (session) { const s = (await sessionsOf(db)).find(x => x.id === session); need(s?.state === 'open', 'انتهى وقت هذا المجلس'); sheikh = s.sheikh_id; }
    if (parent) { const p = need(await db.prepare("SELECT * FROM questions WHERE id=? AND uid=? AND state='answered'").bind(parent, u.uid).first(), 'لم نجد السؤال السابق'); need(!await db.prepare('SELECT 1 FROM questions WHERE parent=?').bind(parent).first(), 'أرسلت استيضاحًا لهذا الجواب من قبل'); sheikh = p.answered_by || p.sheikh_id; }
    if (!u.role) need(await allow(db, 'ask:' + u.uid, 5, 864e5), 'وصلت إلى حدّ الأسئلة لهذا اليوم (5 أسئلة)، نستقبلك غدًا إن شاء الله', 429);
    const chapter = body.chapter && await db.prepare('SELECT 1 FROM chapters WHERE id=?').bind(String(body.chapter)).first() ? String(body.chapter) : '';
    const r = await db.prepare('INSERT INTO questions(uid,name,country,text,chapter,sheikh_id,private,session_id,parent,at) VALUES(?,?,?,?,?,?,?,?,?,?) RETURNING id').bind(u.uid, str(body.name, 60, 'الاسم'), str(body.country, 40, 'البلد'), text, chapter, sheikh || null, body.private ? 1 : 0, session || null, parent || null, Date.now()).first();
    await push(env, sheikh ? 'staff_' + sheikh : 'staff', 'سؤال جديد', sheikh ? 'وصلك سؤال في لوحة المشايخ' : 'وصل سؤال ينتظر من يجيبه', 'panel'); ctx.waitUntil(flush(env));
    return { id: r.id };
  }
  if (at(/^\/questions\/(\d+)\/seen$/) && m === 'POST') { await db.prepare('UPDATE questions SET seen=1 WHERE id=? AND uid=?').bind(+mm[1], u.uid).run(); return { ok: true }; }
  if (at(/^\/questions\/(\d+)$/) && m === 'DELETE') { await db.prepare('DELETE FROM questions WHERE id=? AND uid=?').bind(+mm[1], u.uid).run(); return { ok: true }; }

  // الدعوة: لبريد واحد، ولمرة واحدة، وتنتهي ساعة يدخل صاحبها
  if (path === '/invite' && m === 'POST') {
    need(await allow(db, 'inv:' + u.uid, 20, 3600e3), 'حاول لاحقًا', 429);
    const v = await db.prepare('SELECT * FROM invites WHERE hash=?').bind(await sha(str(body.token, 100))).first();
    need(v && !v.revoked, 'رابط الدعوة غير صحيح أو أُلغي', 404); need(!v.used_at, 'استُعمل رابط الدعوة هذا من قبل، ولا يُستعمل مرتين', 410); need(v.until > Date.now(), 'انتهت مدة رابط الدعوة، اطلب رابطًا جديدًا', 410);
    need(u.verified, 'أكّد بريدك أولًا من الرسالة التي وصلتك', 403);
    need(u.email === v.email, 'هذه الدعوة لبريد آخر. ادخل بالبريد الذي أُرسلت إليه الدعوة.', 403); need(!u.role, 'حسابك مضاف من قبل', 409);
    if (!(await db.prepare('UPDATE invites SET used_at=? WHERE id=? AND used_at IS NULL AND revoked=0').bind(Date.now(), v.id).run()).meta.changes) throw new Err('استُعمل رابط الدعوة هذا من قبل', 410);
    let sid = null;
    if (v.role === 'sheikh') sid = (await db.prepare('INSERT INTO sheikhs(slug,name,title,kind,at) VALUES(?,?,?,?,?) RETURNING id').bind(slug(v.name) + '-' + v.id, v.name, v.title, v.kind, Date.now()).first()).id;
    await db.batch([db.prepare('INSERT INTO staff(email,uid,name,role,sheikh_id,by,at) VALUES(?,?,?,?,?,?,?)').bind(u.email, u.uid, v.name, v.role, sid, v.by, Date.now()), db.prepare('INSERT OR IGNORE INTO members(thread,email) VALUES(1,?)').bind(u.email)]);
    await logIt(db, u.email, 'قبل الدعوة', v.name); return { role: v.role, name: v.name };
  }

  // ————— المشايخ والمشرفون
  if (!path.startsWith('/staff')) throw new Err('غير موجود', 404);
  isStaff(u); const p = path.slice(6);
  const mineQ = u.role === 'sheikh' ? ` AND (q.sheikh_id IS NULL OR q.sheikh_id=${+u.sheikh})` : '';
  if (p === '' && m === 'GET') {
    const [a, b, c, d, e] = await db.batch([db.prepare(`SELECT count(*) AS n FROM questions q WHERE state='new'${mineQ}`), db.prepare("SELECT count(*) AS n FROM fatwas WHERE state='review'"), db.prepare('SELECT count(*) AS n FROM reports WHERE done=0'),
      db.prepare(`SELECT count(*) AS n FROM messages x JOIN threads t ON t.id=x.thread LEFT JOIN members mb ON mb.thread=x.thread AND mb.email=?1 WHERE x.by<>?1 AND x.at>coalesce(mb.read_at,0) AND (t.kind='group' OR mb.email IS NOT NULL)`).bind(u.email),
      db.prepare("SELECT count(*) AS f, coalesce(sum(views),0) AS v, sum(published_at>?) AS w FROM fatwas WHERE state='published'").bind(Date.now() - 7 * 864e5)]);
    return { role: u.role, sheikh: u.sheikh || 0, name: u.staffName, email: u.email, questions: a.results[0].n, review: u.role === 'sheikh' ? 0 : b.results[0].n, reports: u.role === 'sheikh' ? 0 : c.results[0].n, messages: d.results[0].n, fatwas: e.results[0].f, views: e.results[0].v, week: e.results[0].w || 0, topics: ['staff', ...(u.sheikh ? ['staff_' + u.sheikh] : [])] };
  }
  if (p === '/questions' && m === 'GET') {
    const s = P.get('state') || 'new', w = { new: `q.state='new'`, mine: `q.state='new' AND q.sheikh_id=${+u.sheikh || 0}`, answered: `q.state='answered'${u.role === 'sheikh' ? ` AND q.answered_by=${+u.sheikh}` : ''}`, declined: `q.state='declined'` }[s] || `q.state='new'`;
    return { items: (await db.prepare(`SELECT ${QCOLS} WHERE ${w}${s === 'answered' ? '' : mineQ} ORDER BY q.id ${s === 'new' || s === 'mine' ? '' : 'DESC'} LIMIT 100`).all()).results.map(pubQ) };
  }
  if (at(/^\/staff\/questions\/(\d+)(?:\/(\w+))?$/)) {
    const q = await db.prepare(`SELECT ${QCOLS} WHERE q.id=?`).bind(+mm[1]).first(); need(q && seesQ(u, q), 'لم نجد السؤال', 404); const act = mm[2] || '';
    if (m === 'GET') {
      const par = q.parent ? await db.prepare(`SELECT ${QCOLS} WHERE q.id=?`).bind(q.parent).first() : null;
      return { ...pubQ(q), draft: q.draft, parentQ: par && pubQ(par), suggest: autoTitle(q.text), similar: (await search(db, q.text.slice(0, 500), { any: true, per: 5 })).items.map(view) };
    }
    if (act === 'draft') { need(canAnswer(u), 'الجواب للمشايخ', 403); await db.prepare('UPDATE questions SET draft=? WHERE id=?').bind(str(body.text, 60000), q.id).run(); return { ok: true }; }
    if (act === 'assign') {
      const to = int(body.sheikh); if (to) need(await db.prepare('SELECT 1 FROM sheikhs WHERE id=? AND active=1').bind(to).first(), 'اختر الشيخ');
      need(q.state === 'new', 'أُجيب عن هذا السؤال'); await db.prepare('UPDATE questions SET sheikh_id=? WHERE id=?').bind(to || null, q.id).run();
      if (to) { await push(env, 'staff_' + to, 'أُحيل إليك سؤال', 'افتح لوحة المشايخ لقراءته', 'panel'); ctx.waitUntil(flush(env)); } await logIt(db, u.email, 'أحال سؤالًا', q.id); return { ok: true };
    }
    if (act === 'decline') { need(q.state === 'new', 'أُجيب عن هذا السؤال'); await db.prepare("UPDATE questions SET state='declined', answer=?, answered_at=?, seen=0 WHERE id=?").bind(str(body.note, 1000), Date.now(), q.id).run(); await logIt(db, u.email, 'اعتذر عن سؤال', q.id); return { ok: true }; }
    if (act === 'block') { need(u.role !== 'sheikh', 'هذا للمشرفين', 403); await db.prepare('UPDATE users SET blocked=? WHERE uid=?').bind(body.on === false ? 0 : 1, q.uid).run(); await logIt(db, u.email, 'أوقف سائلًا', q.id); return { ok: true }; }
    if (act === 'answer') {
      need(canAnswer(u), 'الجواب للمشايخ، ولك أن تحيل السؤال إلى أحدهم', 403);
      let fid = int(body.link), answer = str(body.answer, 60000, 'الجواب');
      if (fid) { need(await db.prepare("SELECT 1 FROM fatwas WHERE id=? AND state='published'").bind(fid).first(), 'لا توجد فتوى منشورة بهذا الرقم'); answer ||= `سبق الجواب عن هذا السؤال في الفتوى رقم ${fid}.`; }
      need(answer.length > 1, 'اكتب الجواب');
      // سؤالٌ أُجيب عنه لا يُجاب مرتين إن سبق إليه شيخ آخر
      const claim = await db.prepare("UPDATE questions SET state='answered', answer=?, answered_by=?, answered_at=?, seen=0, draft='' WHERE id=? AND (state<>'answered' OR answered_by=?)").bind(answer, u.sheikh, Date.now(), q.id, u.sheikh).run();
      if (!claim.meta.changes) throw new Err('سبقك شيخ آخر إلى هذا السؤال', 409);
      const publish = body.publish === true && !fid;
      if (publish && q.private) { await db.prepare("UPDATE questions SET state=?, answer=?, answered_by=? WHERE id=?").bind(q.state, q.answer, q.answered_by, q.id).run(); throw new Err('طلب السائل ألا يُنشر سؤاله، فأرسل الجواب إليه وحده'); }
      if (publish) {
        const f = { sheikh_id: u.sheikh, chapter: str(body.chapter, 40) || q.chapter || 'mutafarriq', title: str(body.title, 200) || autoTitle(q.text), question: str(body.question, 6000) || q.text, summary: str(body.summary, 1200), answer, modern: body.modern ? 1 : 0, session_id: q.session_id, state: 'published', by: u.email };
        if (q.fatwa_id) f.id = q.fatwa_id; fid = await saveF(db, f); if (!q.fatwa_id) await announce(env, fid);
      }
      await db.prepare('UPDATE questions SET fatwa_id=? WHERE id=?').bind(fid || null, q.id).run();
      const o = await db.prepare('SELECT email,mail_ok FROM users WHERE uid=?').bind(q.uid).first(), site = env.SITE_URL || url.origin;
      await push(env, await topicOf(q.uid), 'وصل جواب سؤالك', 'افتح «أسئلتي» لقراءته', 'mine');
      if (o?.mail_ok) await mail(env, o.email, 'وصل جواب سؤالك', `السلام عليكم ورحمة الله وبركاته\nأجاب الشيخ ${u.staffName} عن سؤالك رقم ${q.id}.`, 'اقرأ الجواب', site + '/account');
      ctx.waitUntil(flush(env)); await logIt(db, u.email, publish ? 'أجاب ونشر' : 'أجاب جوابًا خاصًا', q.id); return { ok: true, fatwa: fid || 0 };
    }
  }
  if (p === '/fatwas' && m === 'GET') {
    const s = P.get('state') || 'published', q = P.get('q') || '', b = [s], w = ['f.state=?']; if (u.role === 'sheikh') { w.push('f.sheikh_id=?'); b.push(u.sheikh); }
    if (int(q)) { w.push('f.id=?'); b.push(int(q)); } else if (q) { w.push('(f.title LIKE ? OR f.question LIKE ?)'); b.push(`%${q}%`, `%${q}%`); }
    return { items: (await db.prepare(`SELECT ${CARD} FROM fatwas f JOIN sheikhs s ON s.id=f.sheikh_id LEFT JOIN chapters c ON c.id=f.chapter WHERE ${w.join(' AND ')} ORDER BY f.id DESC LIMIT 60 OFFSET ?`).bind(...b, ((int(P.get('page')) || 1) - 1) * 60).all()).results.map(view) };
  }
  if (p === '/fatwas' && m === 'POST') {
    const id = int(body.id); let old = null;
    if (id) { old = need(await db.prepare('SELECT * FROM fatwas WHERE id=?').bind(id).first(), 'لم نجد الفتوى', 404); need(editsF(u, old), 'هذه فتوى شيخ آخر', 403); }
    const sid = old ? old.sheikh_id : u.sheikh || 0; need(sid, 'إضافة الفتوى للمشايخ', 403);
    const f = { sheikh_id: sid, title: str(body.title, 200), question: str(body.question, 6000), summary: str(body.summary, 1200), answer: str(body.answer, 60000, 'الجواب', 2), chapter: str(body.chapter, 40) || 'mutafarriq', audio: link(body.audio), state: ['draft', 'published', 'hidden', 'review'].includes(body.state) ? body.state : 'draft', modern: body.modern ? 1 : 0, locked: 1 };
    // نص الشيخ لا يغيّره المشرف، إنما العنوان والباب والخلاصة وحال النشر
    if (old && u.role === 'editor') { f.answer = old.answer; f.question = old.question; }
    if (u.role !== 'sheikh') f.featured = body.featured ? 1 : 0;
    if (id) f.id = id; else f.by = u.email; if (old) f.published_at = old.published_at || (f.state === 'published' ? Date.now() : null);
    need(await db.prepare('SELECT 1 FROM chapters WHERE id=?').bind(f.chapter).first(), 'اختر الباب');
    const n = await saveF(db, f); if (f.state === 'published' && old?.state !== 'published' && old?.state !== 'hidden') { await announce(env, n); ctx.waitUntil(flush(env)); }
    await logIt(db, u.email, id ? 'عدّل فتوى' : 'أضاف فتوى', n); return { id: n };
  }
  // الملخص: يُقترح من كلام الشيخ بنصه، ولا يظهر للناس حتى يُعتمد
  if (p === '/suggest' && m === 'POST') return { summary: suggest(str(body.question, 6000), str(body.answer, 60000)) };
  if (p === '/summaries' && m === 'GET') {
    const r = (await db.prepare(`SELECT f.id,f.title,f.question,f.answer,s.name AS sheikh,s.title AS sheikh_title FROM fatwas f JOIN sheikhs s ON s.id=f.sheikh_id WHERE f.state='published' AND f.summary='' AND length(f.answer)>260${u.role === 'sheikh' ? ' AND f.sheikh_id=' + +u.sheikh : ''} ORDER BY f.id DESC LIMIT 60`).all()).results;
    return { items: r.map(x => ({ ...x, summary: suggest(x.question, x.answer) })) };
  }
  if (p === '/summaries' && m === 'POST') {
    const f = need(await db.prepare('SELECT * FROM fatwas WHERE id=?').bind(int(body.id)).first(), 'لم نجد الفتوى', 404); need(editsF(u, f), 'هذه فتوى شيخ آخر', 403);
    await db.prepare('UPDATE fatwas SET summary=? WHERE id=?').bind(str(body.summary, 1200), f.id).run(); await logIt(db, u.email, 'اعتمد ملخصًا', f.id); return { ok: true };
  }
  if (at(/^\/staff\/fatwas\/(\d+)$/) && m === 'GET') { const f = need(await one(db, +mm[1], true), 'لم نجد الفتوى', 404); need(editsF(u, f), 'هذه فتوى شيخ آخر', 403); return view(f); }

  if (p === '/sheikh' && m === 'POST') {
    const id = u.role === 'owner' && int(body.id) ? int(body.id) : u.sheikh; need(id, 'لا صفحة لحسابك', 403);
    const links = (Array.isArray(body.links) ? body.links : []).slice(0, 8).map(x => [str(x?.[0], 40), link(x?.[1])]).filter(x => x[0] && x[1]);
    const s = need(await db.prepare('SELECT * FROM sheikhs WHERE id=?').bind(id).first(), 'لم نجد الشيخ', 404);
    await db.prepare('UPDATE sheikhs SET name=?, title=?, bio=?, links=?, accepts=?, active=? WHERE id=?').bind(u.role === 'owner' ? str(body.name, 80) || s.name : s.name, u.role === 'owner' ? str(body.title ?? s.title, 60) : s.title, str(body.bio, 6000), JSON.stringify(links), body.accepts === false ? 0 : 1, u.role === 'owner' && body.active === false ? 0 : u.role === 'owner' ? 1 : s.active, id).run();
    await logIt(db, u.email, 'عدّل صفحة الشيخ', s.name); return { ok: true };
  }
  // المراسلة بين المشايخ
  if (p === '/people' && m === 'GET') return { items: (await db.prepare('SELECT t.email,t.name,t.role,t.sheikh_id,t.at,s.title,s.kind,s.active FROM staff t LEFT JOIN sheikhs s ON s.id=t.sheikh_id ORDER BY t.role<>"owner", t.at'.replace(/"/g, "'")).all()).results.map(x => u.role === 'owner' ? x : { name: x.name, role: x.role, title: x.title, kind: x.kind, sheikh_id: x.sheikh_id, email: x.email }) };
  if (p === '/threads' && m === 'GET') {
    const r = (await db.prepare(`SELECT t.id,t.kind,t.name, mb.read_at, (SELECT text FROM messages WHERE thread=t.id ORDER BY id DESC LIMIT 1) AS last, (SELECT at FROM messages WHERE thread=t.id ORDER BY id DESC LIMIT 1) AS last_at,
      (SELECT count(*) FROM messages WHERE thread=t.id AND by<>?1 AND at>coalesce(mb.read_at,0)) AS unread, (SELECT coalesce(st.name,o.email) FROM members o LEFT JOIN staff st ON st.email=o.email WHERE o.thread=t.id AND o.email<>?1 LIMIT 1) AS other
      FROM threads t LEFT JOIN members mb ON mb.thread=t.id AND mb.email=?1 WHERE t.kind='group' OR mb.email IS NOT NULL ORDER BY t.kind='group' DESC, last_at DESC`).bind(u.email).all()).results;
    return { items: r.map(x => ({ id: x.id, group: x.kind === 'group', name: x.kind === 'group' ? x.name : x.other, last: x.last || '', at: x.last_at || 0, unread: x.unread })) };
  }
  if (p === '/threads' && m === 'POST') {
    const to = str(body.email, 200).toLowerCase(); need(to !== u.email && await db.prepare('SELECT 1 FROM staff WHERE email=?').bind(to).first(), 'اختر من تراسله');
    const key = [to, u.email].sort().join('|'); await db.prepare("INSERT OR IGNORE INTO threads(kind,key,at) VALUES('dm',?,?)").bind(key, Date.now()).run();
    const t = await db.prepare('SELECT id FROM threads WHERE key=?').bind(key).first(); await db.batch([to, u.email].map(e => db.prepare('INSERT OR IGNORE INTO members(thread,email) VALUES(?,?)').bind(t.id, e))); return { id: t.id };
  }
  if (at(/^\/staff\/threads\/(\d+)$/)) {
    const id = +mm[1], t = await db.prepare(`SELECT t.* FROM threads t WHERE t.id=? AND (t.kind='group' OR EXISTS(SELECT 1 FROM members WHERE thread=t.id AND email=?))`).bind(id, u.email).first(); need(t, 'لم نجد المحادثة', 404);
    if (m === 'GET') {
      const r = (await db.prepare(`SELECT x.id,x.text,x.at,x.question_id,x.fatwa_id,x.by=?1 AS me, coalesce(s.name,'عضو سابق') AS name, substr(q.text,1,240) AS qtext, f.title AS ftitle FROM messages x LEFT JOIN staff s ON s.email=x.by LEFT JOIN questions q ON q.id=x.question_id LEFT JOIN fatwas f ON f.id=x.fatwa_id WHERE x.thread=?2 AND x.id>?3 ORDER BY x.id DESC LIMIT 100`).bind(u.email, id, int(P.get('after'))).all()).results.reverse();
      await db.prepare('INSERT INTO members(thread,email,read_at) VALUES(?,?,?) ON CONFLICT(thread,email) DO UPDATE SET read_at=excluded.read_at').bind(id, u.email, Date.now()).run(); return { items: r };
    }
    const q = int(body.question), text = str(body.text, 6000, 'الرسالة', q ? 0 : 1);
    // لا يُعرض في المحادثة سؤال طلب صاحبه أن يبقى خاصًا، إلا بين اثنين
    if (q) { const x = await db.prepare('SELECT * FROM questions WHERE id=?').bind(q).first(); need(x && seesQ(u, x), 'لم نجد السؤال', 404); need(!(x.private && t.kind === 'group'), 'هذا سؤال خاص، فلا يُعرض في المجلس العام'); }
    const r = await db.prepare('INSERT INTO messages(thread,by,text,question_id,at) VALUES(?,?,?,?,?) RETURNING id').bind(id, u.email, text, q || null, Date.now()).first();
    const others = t.kind === 'group' ? [] : (await db.prepare('SELECT s.uid FROM members mb JOIN staff s ON s.email=mb.email WHERE mb.thread=? AND mb.email<>?').bind(id, u.email).all()).results;
    if (t.kind === 'group') await push(env, 'staff', 'مجلس المشايخ', `رسالة من ${u.staffName}`, 'chat:' + id); for (const o of others) if (o.uid) await push(env, await topicOf(o.uid), u.staffName, 'أرسل إليك رسالة', 'chat:' + id);
    ctx.waitUntil(flush(env)); return { id: r.id };
  }
  if (at(/^\/staff\/messages\/(\d+)$/) && m === 'DELETE') { await db.prepare('DELETE FROM messages WHERE id=? AND by=?').bind(+mm[1], u.email).run(); return { ok: true }; }
  // مجالس الفتوى
  if (p === '/sessions' && m === 'POST') {
    const sid = u.role !== 'sheikh' && int(body.sheikh) ? int(body.sheikh) : u.sheikh; need(sid, 'اختر الشيخ'); const id = int(body.id);
    if (id && body.close) { const s = await db.prepare('SELECT * FROM sessions WHERE id=?').bind(id).first(); need(s && (u.role !== 'sheikh' || s.sheikh_id === u.sheikh), 'لم نجد المجلس', 404); await db.prepare('UPDATE sessions SET closed=1 WHERE id=?').bind(id).run(); return { ok: true }; }
    const starts = +body.starts, ends = +body.ends; need(starts && ends > starts && ends - starts <= 864e5 && ends > Date.now(), 'راجع وقت البداية والنهاية');
    const r = await db.prepare('INSERT INTO sessions(sheikh_id,title,about,link,starts,ends) VALUES(?,?,?,?,?,?) RETURNING id').bind(sid, str(body.title, 120, 'عنوان المجلس', 3), str(body.about, 600), link(body.link), starts, ends).first();
    await logIt(db, u.email, 'أعلن مجلس فتوى', body.title); return { id: r.id };
  }
  if (p === '/reports' && m === 'GET') { need(u.role !== 'sheikh', 'هذا للمشرفين', 403); return { items: (await db.prepare('SELECT r.*, f.title FROM reports r LEFT JOIN fatwas f ON f.id=r.fatwa_id WHERE r.done=0 ORDER BY r.id DESC LIMIT 100').all()).results }; }
  if (p === '/reports' && m === 'POST') { need(u.role !== 'sheikh', 'هذا للمشرفين', 403); await db.prepare('UPDATE reports SET done=1 WHERE id=?').bind(int(body.id)).run(); return { ok: true }; }

  // ————— المدير العام
  isOwner(u);
  if (p === '/invites' && m === 'GET') return { items: (await db.prepare('SELECT id,email,name,title,role,kind,at,until,used_at,revoked FROM invites ORDER BY id DESC LIMIT 100').all()).results.map(x => ({ ...x, state: x.revoked ? 'revoked' : x.used_at ? 'used' : x.until < Date.now() ? 'expired' : 'open' })) };
  if (p === '/invites' && m === 'POST') {
    const email = str(body.email, 200, 'البريد', 5).toLowerCase(), name = str(body.name, 80, 'الاسم', 3), role = ['sheikh', 'editor'].includes(body.role) ? body.role : 'sheikh'; need(EMAIL.test(email), 'اكتب البريد صحيحًا');
    need(!await db.prepare('SELECT 1 FROM staff WHERE email=?').bind(email).first(), 'هذا البريد مضاف من قبل');
    const token = [...crypto.getRandomValues(new Uint8Array(24))].map(b => b.toString(16).padStart(2, '0')).join('');
    await db.batch([db.prepare('UPDATE invites SET revoked=1 WHERE email=? AND used_at IS NULL').bind(email), db.prepare('INSERT INTO invites(hash,email,name,title,role,kind,by,at,until) VALUES(?,?,?,?,?,?,?,?,?)').bind(await sha(token), email, name, str(body.title, 60), role, body.kind === 'doctor' ? 'doctor' : 'sheikh', u.email, Date.now(), Date.now() + 7 * 864e5)]);
    const l = (env.SITE_URL || url.origin) + '/invite#' + token; await mail(env, email, `دعوة إلى ${env.SITE_NAME}`, `السلام عليكم ورحمة الله وبركاته\n${name}، يدعوك ${u.staffName} إلى الإجابة عن أسئلة الناس في ${env.SITE_NAME}.\nالرابط لبريدك هذا وحده، وينتهي بعد دخولك أو بعد 7 أيام.`, 'قبول الدعوة', l); ctx.waitUntil(flush(env));
    await logIt(db, u.email, 'دعا', name); return { link: l, mailed: !!(env.RESEND_KEY && env.MAIL_FROM) };
  }
  if (at(/^\/staff\/invites\/(\d+)$/) && m === 'DELETE') { await db.prepare('UPDATE invites SET revoked=1 WHERE id=? AND used_at IS NULL').bind(+mm[1]).run(); return { ok: true }; }
  // صفحة شيخ موجودة تُربط ببريد صاحبها، فيعرفه الموقع ساعة يدخل به
  if (p === '/bind' && m === 'POST') {
    const id = int(body.id), email = str(body.email, 200, 'البريد', 5).toLowerCase(); need(EMAIL.test(email), 'اكتب البريد صحيحًا');
    const s = need(await db.prepare('SELECT * FROM sheikhs WHERE id=?').bind(id).first(), 'لم نجد الشيخ', 404);
    need(!await db.prepare('SELECT 1 FROM staff WHERE sheikh_id=?').bind(id).first(), 'لهذه الصفحة حساب من قبل، أزله أولًا'); need(!await db.prepare('SELECT 1 FROM staff WHERE email=?').bind(email).first(), 'هذا البريد مضاف من قبل');
    await db.batch([db.prepare('INSERT INTO staff(email,name,role,sheikh_id,by,at) VALUES(?,?,?,?,?,?)').bind(email, s.name, body.owner === true ? 'owner' : 'sheikh', id, u.email, Date.now()), db.prepare('INSERT OR IGNORE INTO members(thread,email) VALUES(1,?)').bind(email), db.prepare('UPDATE sheikhs SET accepts=1 WHERE id=?').bind(id)]);
    await logIt(db, u.email, 'ربط صفحة ببريد', s.name); return { ok: true };
  }
  if (p === '/people' && m === 'DELETE') {
    const e = str(body.email, 200).toLowerCase(), s = need(await db.prepare('SELECT * FROM staff WHERE email=?').bind(e).first(), 'لم نجده', 404); need(s.role !== 'owner', 'لا يُزال المدير العام من هنا');
    // تبقى فتاواه باسمه، ويتوقف دخوله
    await db.batch([db.prepare('DELETE FROM staff WHERE email=?').bind(e), db.prepare('DELETE FROM members WHERE email=?').bind(e), db.prepare('UPDATE sheikhs SET accepts=0 WHERE id=?').bind(s.sheikh_id || 0), db.prepare("UPDATE questions SET sheikh_id=NULL WHERE sheikh_id=? AND state='new'").bind(s.sheikh_id || 0)]); await logIt(db, u.email, 'أزال من الإدارة', s.name); return { ok: true };
  }
  if (p === '/chapters' && m === 'POST') {
    const name = str(body.name, 60, 'اسم الباب', 2), id = str(body.id, 40), parent = str(body.parent, 40);
    if (id) await db.prepare('UPDATE chapters SET name=?, about=?, ord=? WHERE id=?').bind(name, str(body.about, 400), int(body.ord) || 100, id).run();
    else { if (parent) need(await db.prepare("SELECT 1 FROM chapters WHERE id=? AND parent=''").bind(parent).first(), 'اختر الباب الأصل'); await db.prepare('INSERT INTO chapters(id,parent,name,about,ord) VALUES(?,?,?,?,?)').bind('b' + Date.now().toString(36), parent, name, str(body.about, 400), int(body.ord) || 90).run(); }
    await logIt(db, u.email, 'عدّل الأبواب', name); return { ok: true };
  }
  if (p === '/settings' && m === 'GET') { const s = await settings(db); return { ask: s.ask !== 'off', notice: s.notice || '', alemad_at: +(s.alemad_checked || 0), alemad_error: s.alemad_error || '', mail: !!(env.RESEND_KEY && env.MAIL_FROM), push: !!env.FCM_SA }; }
  if (p === '/settings' && m === 'POST') { const set = (k, v) => db.prepare('INSERT INTO settings(k,v) VALUES(?,?) ON CONFLICT(k) DO UPDATE SET v=excluded.v').bind(k, v); await db.batch([set('ask', body.ask === false ? 'off' : 'on'), set('notice', str(body.notice, 400))]); await logIt(db, u.email, 'عدّل الإعدادات'); return { ok: true }; }
  if (p === '/log' && m === 'GET') return { items: (await db.prepare('SELECT l.*, s.name FROM log l LEFT JOIN staff s ON s.email=l.email ORDER BY l.id DESC LIMIT 200').all()).results };
  if (p === '/sync' && m === 'POST') return await syncAlemad(env, true);
  throw new Err('غير موجود', 404);
}
const LAT = { ا: 'a', أ: 'a', إ: 'i', آ: 'a', ب: 'b', ت: 't', ث: 'th', ج: 'j', ح: 'h', خ: 'kh', د: 'd', ذ: 'dh', ر: 'r', ز: 'z', س: 's', ش: 'sh', ص: 's', ض: 'd', ط: 't', ظ: 'z', ع: 'a', غ: 'gh', ف: 'f', ق: 'q', ك: 'k', ل: 'l', م: 'm', ن: 'n', ه: 'h', و: 'w', ي: 'y', ى: 'a', ة: 'a', ئ: 'e', ؤ: 'o', ء: '' };
export const slug = s => plain(s).split(/\s+/).map(w => [...w].map(c => LAT[c] ?? (/[a-z0-9]/.test(c) ? c : '')).join('')).filter(Boolean).join('-').slice(0, 60) || 'sheikh';
