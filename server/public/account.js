import * as auth from '/auth.js';
import { gate } from '/login.js';
import { e, $, $$, form, day, ago, paras, opts, chapterOpts, sure } from '/ui.js';
const app = $('#app'), view = app.dataset.view, P = new URLSearchParams(location.search), get = u => auth.call('GET', u);
const title = (t, p = '') => `<div class="ph"><h1>${t}</h1>${p ? `<p>${p}</p>` : ''}</div>`;
const body = () => $('#body');
if (view === 'ask') ask(); if (view === 'mine') mine(); if (view === 'saved') saved(); if (view === 'invite') invite();

async function ask() {
  const [ch, sh, ss] = await Promise.all([get('/chapters'), get('/sheikhs'), P.get('session') ? get('/sessions') : { items: [] }]), s = ss.items.find(x => x.id === +P.get('session') && x.state === 'open'), first = [P.get('q') || '', mem.get('draft') || ''].find(Boolean) || '';
  app.innerHTML = title(s ? e(s.title) : 'اسأل الشيخ', s ? `يجيب ${e(s.sheikh)} في هذا المجلس.` : 'اكتب سؤالك، ويصلك الجواب في حسابك وعلى بريدك.') + `<form class="box" id="af"><label class="f" style="margin-top:0"><span>سؤالك</span><textarea name="text" required minlength="10" maxlength="4000" placeholder="اكتب المسألة واضحة، واذكر ما يؤثر في الجواب.">${e(first)}</textarea></label><div id="sim" aria-live="polite"></div>
<div class="row">${s ? '' : `<label class="f"><span>من تسأل؟</span><select name="sheikh">${opts([['', 'أي شيخ'], ...sh.items.filter(x => x.accepts).map(x => [x.id, (x.title ? x.title + ' ' : '') + x.name])], P.get('sheikh') || '')}</select></label>`}<label class="f"><span>الباب (إن عرفته)</span><select name="chapter">${chapterOpts(ch.items, '', 'لا أعرف')}</select></label></div>
<div class="row"><label class="f"><span>اسمك (اختياري)</span><input name="name" maxlength="60" autocomplete="name"></label><label class="f"><span>بلدك (اختياري)</span><input name="country" maxlength="40" autocomplete="country-name"><small>قد يحتاجه الشيخ في الجواب</small></label></div>
<label class="ck"><input type="checkbox" name="private"><span>لا تنشروا سؤالي<small>يصلك الجواب وحدك. وإن نُشر السؤال نُشر بلا اسمك.</small></span></label><p class="err" role="alert" hidden></p><div class="go"><button class="btn q">أرسل السؤال</button></div></form><div id="lg"></div>`;
  const f = $('#af'), tx = f.text || $('[name=text]', f); let t, last = '';
  const sim = async () => { const q = tx.value.trim(); mem.set('draft', q || null); if (q.length < 12 || q === last) return; last = q; const r = await get('/similar?q=' + encodeURIComponent(q.slice(0, 400))).catch(() => ({ items: [] })); if (last !== q) return; $('#sim').innerHTML = r.items.length ? `<div class="rel" style="margin-top:14px"><h2 style="font-size:1rem">قد يكون جوابك هنا</h2><ul>${r.items.map(x => `<li><a href="/f/${x.id}" target="_blank"><span class="no">${x.id}</span><span>${e(x.title)}</span></a></li>`).join('')}</ul></div>` : ''; };
  tx.addEventListener('input', () => { clearTimeout(t); t = setTimeout(sim, 700); }); if (first) sim();
  const send = async v => { const r = await auth.call('POST', '/questions', { ...v, private: !!v.private, session: s?.id }); mem.set('draft', null); app.innerHTML = title('وصل سؤالك') + `<div class="box"><p>رقم سؤالك <b>${r.id}</b>. إذا أجاب الشيخ وجدت الجواب في «أسئلتي»، ووصلك على بريدك.</p><div class="go"><a class="btn" href="/account">أسئلتي</a><a class="btn line" href="/">الرئيسية</a></div></div>`; scrollTo(0, 0); };
  form(f, async v => { if (await auth.token()) return send(v); $('#lg').scrollIntoView({ behavior: 'smooth' }); await gate($('#lg'), () => send(v), 'سؤالك محفوظ في الصفحة. سجّل دخولك ليُرسل ويصلك الجواب.'); $('#lg').scrollIntoView({ behavior: 'smooth' }); });
}
const ST = { new: ['ينتظر الجواب', ''], answered: ['وصل الجواب', 'ok'], declined: ['اعتُذر عن الجواب', ''] };
function mine() {
  app.innerHTML = title('حسابي') + '<div id="body"></div>';
  gate(body(), async me => {
    const r = await get('/questions');
    body().innerHTML = `<div class="box"><b>${e(me.name || me.email)}</b><p class="meta" dir="ltr" style="text-align:right">${e(me.email)}</p>${me.email && !me.verified ? `<p class="err">بريدك لم يؤكَّد بعد. افتح الرسالة التي أرسلناها إليك.</p><div class="go"><button class="btn line" id="rs">أعد إرسال الرسالة</button><button class="btn line" id="rc">أكّدته</button></div>` : ''}<label class="ck"><input type="checkbox" id="mo"${me.mail_ok ? ' checked' : ''}><span>أرسلوا إلى بريدي حين يصل الجواب</span></label><div class="go">${me.role ? '<a class="btn" href="/panel">لوحة المشايخ</a>' : ''}<a class="btn line" href="/saved">المحفوظات</a><button class="btn line" id="out">خروج</button></div></div>
<div class="sh"><h2>أسئلتي</h2><a href="/ask">سؤال جديد</a></div>${r.items.length ? r.items.map(q => `<article class="box" data-q="${q.id}"><p class="meta"><span class="tag ${ST[q.state][1]}">${ST[q.state][0]}</span> السؤال ${q.id}، ${ago(q.at)}${q.sheikh ? `، إلى ${e(q.sheikh)}` : ''}${q.private ? '، خاص' : ''}</p><div class="tx" style="margin-top:8px">${paras(q.text)}</div>${q.answer ? `<div class="qa aa" style="padding:16px 0 0;margin-top:14px"><h2>${q.state === 'declined' ? 'رسالة من المشايخ' : `جواب ${e(q.answered)}`}</h2><div class="tx">${paras(q.answer)}</div></div>` : ''}<div class="go">${q.fatwa_id ? `<a class="btn line" href="/f/${q.fatwa_id}">الفتوى ${q.fatwa_id}</a>` : ''}${q.state === 'answered' && !r.items.some(x => x.parent === q.id) ? `<button class="btn line" data-a="more">أستوضح عن الجواب</button>` : ''}<button class="btn line" data-a="del">حذف</button></div></article>`).join('') : '<p class="empty">لم تسأل بعد.</p>'}<p style="margin-top:34px"><button class="btn bad" id="drop">حذف الحساب</button></p>`;
    r.items.filter(q => q.state !== 'new').forEach(q => auth.call('POST', `/questions/${q.id}/seen`).catch(() => {}));
    $('#out').onclick = async () => { await auth.leave(); location.href = '/'; }; $('#mo').onchange = v => auth.call('POST', '/me', { mail_ok: v.target.checked }).then(() => toast('حُفظ'));
    $('#rs')?.addEventListener('click', () => auth.resend().then(() => toast('أرسلناها'), x => toast(auth.say(x)))); $('#rc')?.addEventListener('click', () => auth.recheck().then(mine));
    $('#drop').onclick = async () => { if (await sure('يُحذف حسابك وأسئلتك ومحفوظاتك، ولا يمكن استرجاعها.', 'احذف حسابي')) try { await auth.drop(); location.href = '/'; } catch (x) { toast(x.message); } };
    $$('[data-a]').forEach(b => b.onclick = async () => { const a = b.closest('article'), id = a.dataset.q; if (b.dataset.a === 'del') { if (await sure('يُحذف هذا السؤال وجوابه من حسابك.', 'حذف')) { await auth.call('DELETE', '/questions/' + id); mine(); } return; }
      const f = document.createElement('form'); f.innerHTML = '<label class="f"><span>ما الذي تستوضح عنه؟</span><textarea name="text" required minlength="10" maxlength="4000"></textarea><small>لك استيضاح واحد عن كل جواب، ويصل إلى الشيخ نفسه.</small></label><p class="err" hidden></p><div class="go"><button class="btn">إرسال</button></div>'; b.replaceWith(f); form(f, async v => { await auth.call('POST', '/questions', { text: v.text, parent: +id, private: r.items.find(x => x.id === +id).private }); toast('وصل استيضاحك'); mine(); }); });
  }, 'سجّل دخولك لترى أسئلتك وأجوبتها.');
}
async function saved() {
  app.innerHTML = title('المحفوظات') + '<div id="body"></div>'; let l = [];
  if (await auth.token().catch(() => null)) l = (await get('/saves')).items; else for (const id of JSON.parse(mem.get('saves') || '[]').slice(0, 60)) { const f = await get('/fatwa/' + id).catch(() => null); if (f) l.push(f); }
  body().innerHTML = l.length ? `<div class="list">${l.map(f => `<article class="fc"><h3><a href="/f/${f.id}">${e(f.title)}</a></h3><div class="mt"><span class="no">${f.id}</span><span>${e(f.sheikh)}</span><span>${e(f.chapter_name || '')}</span></div></article>`).join('')}</div>` : '<p class="empty">اضغط «حفظ» في أي فتوى لتجدها هنا.</p>'; if (!mem.get('in') && l.length) body().insertAdjacentHTML('beforeend', '<p class="meta" style="margin-top:14px">محفوظة في هذا الجهاز. <a href="/account">سجّل دخولك</a> لتجدها في كل أجهزتك.</p>');
}
function invite() {
  const token = location.hash.slice(1) || sessionStorage.getItem('inv') || ''; if (location.hash) { sessionStorage.setItem('inv', token); history.replaceState(null, '', '/invite'); }
  app.innerHTML = title('قبول الدعوة') + '<div id="body"></div>'; if (!token) { body().innerHTML = '<p class="empty">افتح رابط الدعوة كاملًا كما وصلك.</p>'; return; }
  const go = async me => { body().innerHTML = `<div class="box"><p>ستنضم بالبريد <b dir="ltr">${e(me.email)}</b>.</p>${me.verified ? '' : '<p class="err">أكّد بريدك أولًا من الرسالة التي أرسلناها إليك، ثم اضغط «أكّدته».</p>'}<p class="err" id="er" hidden></p><div class="go">${me.verified ? '<button class="btn" id="yes">قبول الدعوة</button>' : '<button class="btn" id="ck">أكّدته</button>'}<button class="btn line" id="out">الدخول ببريد آخر</button></div></div>`;
    $('#out').onclick = async () => { await auth.leave(); invite(); }; $('#ck')?.addEventListener('click', async () => { await auth.recheck(); go(await get('/me')); });
    $('#yes')?.addEventListener('click', async () => { try { await auth.call('POST', '/invite', { token }); sessionStorage.removeItem('inv'); location.href = '/panel'; } catch (x) { $('#er').hidden = false; $('#er').textContent = x.message; } }); };
  gate(body(), go, 'ادخل بالبريد الذي أُرسلت إليه الدعوة.');
}
