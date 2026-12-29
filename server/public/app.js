(() => {
  const d = document, $ = s => d.querySelector(s), root = d.documentElement;
  const mem = { get(k) { try { return localStorage.getItem(k); } catch { return null; } }, set(k, v) { try { v == null ? localStorage.removeItem(k) : localStorage.setItem(k, v); } catch {} } };
  window.mem = mem;
  const th = mem.get('theme'); if (th) root.dataset.theme = th;
  const FS = [1.1, 1.2, 1.3, 1.45, 1.6, 1.8, 2]; let fs = +(mem.get('fs') ?? 2); const size = () => root.style.setProperty('--fs', FS[fs] + 'rem'); if (fs !== 2) size();
  window.toast = t => { $('.toast')?.remove(); const e = d.createElement('div'); e.className = 'toast'; e.setAttribute('role', 'status'); e.textContent = t; d.body.append(e); setTimeout(() => e.remove(), 2600); };
  const post = (u, b) => fetch('/api' + u, { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify(b || {}) });
  $('#theme')?.addEventListener('click', () => { const dark = root.dataset.theme ? root.dataset.theme === 'dark' : matchMedia('(prefers-color-scheme:dark)').matches; root.dataset.theme = dark ? 'light' : 'dark'; mem.set('theme', root.dataset.theme); });
  const nav = $('#nav'), menu = $('#menu'); menu?.addEventListener('click', () => { const o = nav.classList.toggle('open'); menu.setAttribute('aria-expanded', o); });
  d.addEventListener('click', e => { if (nav?.classList.contains('open') && !e.target.closest('.top')) { nav.classList.remove('open'); menu.setAttribute('aria-expanded', false); } });
  if (mem.get('in')) $('#me').textContent = 'حسابي';
  const f = $('.fatwa'); if (!f) return;
  const id = +f.dataset.id; f.dataset.url = location.origin + '/f/' + id;
  setTimeout(() => post(`/fatwa/${id}/view`), 4000);
  const auth = () => import('/auth.js');
  const saved = () => JSON.parse(mem.get('saves') || '[]'), sb = f.querySelector('[data-act=save]');
  const paint = () => { const on = saved().includes(id); sb.setAttribute('aria-pressed', on); sb.querySelector('span').textContent = on ? 'محفوظة' : 'حفظ'; }; paint();
  const text = () => { const t = [...f.querySelectorAll('.qa')].map(s => s.querySelector('h2').textContent + ':\n' + [...s.querySelectorAll('.tx p,.tx h3')].map(p => p.textContent).join('\n')).join('\n\n'); return `${f.querySelector('h1').textContent}\n\n${t}\n\nأجاب عنها: ${f.querySelector('.who b').textContent}\nرقم الفتوى: ${id}\n${location.origin}/f/${id}`; };
  const share = async () => {
    const g = d.createElement('dialog'), url = `${location.origin}/f/${id}`, title = f.querySelector('h1').textContent, cap = `${title}\n\nرابط الفتوى كاملة:\n${url}`, ios = /iP(hone|ad|od)/.test(navigator.userAgent) || (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1); g.className = 'shr';
    g.innerHTML = `<form method="dialog"><h2>مشاركة الفتوى</h2><div class="pics"><p class="empty">تُجهّز الصور…</p></div><p class="meta nt" hidden></p><button type="button" class="btn" data-s="img" disabled>الصور مع الرابط</button><button type="button" class="btn line" data-s="txt">النص كاملًا مع الرابط</button><button type="button" class="btn line" data-s="url">الرابط وحده</button><button class="lk">إغلاق</button></form>`;
    d.body.append(g); g.showModal(); let files = [], can = false; const box = g.querySelector('.pics'), img = g.querySelector('[data-s=img]'), nt = g.querySelector('.nt'), copy = t => navigator.clipboard.writeText(t);
    g.addEventListener('close', () => g.remove()); g.addEventListener('click', e => { if (e.target === g) g.close(); });
    const say = async (t, done) => { if (navigator.share) { try { await navigator.share({ text: t }); } catch {} } else { try { await copy(t); toast(done); } catch { toast('تعذّر النسخ من هذا المتصفح'); } } g.close(); };
    g.querySelector('[data-s=txt]').onclick = () => say(text(), 'نُسخت الفتوى كاملة مع رابطها'); g.querySelector('[data-s=url]').onclick = () => say(`${title}\n${url}`, 'نُسخ الرابط');
    img.onclick = async () => {
      if (!can) { files.forEach((x, i) => setTimeout(() => { const l = d.createElement('a'); l.href = URL.createObjectURL(x); l.download = x.name; l.click(); }, i * 350)); copy(cap).catch(() => {}); toast('نزلت الصور ونُسخ الرابط'); return g.close(); }
      if (ios) copy(cap).catch(() => {}); // واتساب في الآيفون يأخذ الصور دون النص، فيُنسخ الرابط ليُلصق تحتها
      try { await navigator.share(ios ? { files } : { files, text: cap }); } catch (x) { if (x.name !== 'AbortError') toast('تعذّرت المشاركة'); } g.close();
    };
    try {
      const [m, r] = await Promise.all([import('/card.js?v=5'), fetch('/api/fatwa/' + id)]), x = await r.json(), l = await m.draw({ ...x, by: f.querySelector('.who b').textContent, site: $('.brand').textContent.trim() }, location.host);
      files = l.map((b, i) => new File([b], `fatwa-${id}${l.length > 1 ? '-' + (i + 1) : ''}.png`, { type: 'image/png' })); can = !!navigator.canShare?.({ files }) && matchMedia('(pointer:coarse)').matches;
      box.innerHTML = ''; l.forEach(b => { const i = new Image(); i.src = URL.createObjectURL(b); i.alt = 'صورة الفتوى'; box.append(i); });
      img.textContent = can ? (l.length > 1 ? `${l.length} صور مع الرابط` : 'الصورة مع الرابط') : (l.length > 1 ? `تنزيل ${l.length} صور` : 'تنزيل الصورة'); img.disabled = false;
      if (can && ios) { nt.hidden = false; nt.textContent = 'الرابط مكتوب في الصورة، ويُنسخ أيضًا لتلصقه تحتها في واتساب.'; }
    } catch { box.innerHTML = '<p class="empty">تعذّر تجهيز الصور، وبقيت مشاركة النص والرابط.</p>'; }
  };
  f.addEventListener('click', async e => {
    const b = e.target.closest('[data-act]'); if (!b) return; const a = b.dataset.act;
    if (a === 'share') share();
    if (a === 'copy') { try { await navigator.clipboard.writeText(text()); toast('نُسخت الفتوى مع رقمها ورابطها'); } catch { toast('تعذّر النسخ من هذا المتصفح'); } }
    if (a === 'print') print();
    if (a === 'big' || a === 'small') { fs = Math.min(6, Math.max(0, fs + (a === 'big' ? 1 : -1))); size(); mem.set('fs', fs); }
    if (a === 'save') { const on = !saved().includes(id), l = saved().filter(x => x !== id); mem.set('saves', JSON.stringify(on ? [id, ...l] : l)); paint(); toast(on ? 'حُفظت في «المحفوظات»' : 'أُزيلت من المحفوظات'); if (mem.get('in')) auth().then(m => m.call('POST', '/saves', { id, on })).catch(() => {}); }
    if (a === 'yes' || a === 'no') { post(`/fatwa/${id}/vote`, { yes: a === 'yes' }); $('#vote').innerHTML = '<span>جزاك الله خيرًا، وصلنا رأيك.</span>'; }
    if (a === 'report') {
      const g = d.createElement('dialog'); g.innerHTML = '<form method="dialog"><h2>أبلغ عن خطأ</h2><label class="f"><span>ما الخطأ الذي وجدته؟</span><textarea maxlength="1500" required minlength="4"></textarea></label><p class="err" hidden></p><div class="go"><button class="btn" value="ok">إرسال</button><button class="btn line" value="x" formnovalidate>إلغاء</button></div></form>'; d.body.append(g); g.showModal();
      g.querySelector('form').addEventListener('submit', async v => { if (v.submitter.value !== 'ok') return g.remove(); v.preventDefault(); const r = await post(`/fatwa/${id}/report`, { text: g.querySelector('textarea').value }); if (r.ok) { g.remove(); toast('وصلت ملاحظتك إلى المشرفين'); } else { const p = g.querySelector('.err'); p.hidden = false; p.textContent = (await r.json()).error; } });
    }
  });
})();
