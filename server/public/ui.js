// كل نص يأتي من الناس يمرّ من هنا قبل أن يوضع في الصفحة
export const e = s => String(s ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
export const $ = (s, r = document) => r.querySelector(s), $$ = (s, r = document) => [...r.querySelectorAll(s)];
export const day = ms => ms ? new Intl.DateTimeFormat('ar-u-ca-islamic-umalqura-nu-latn', { day: 'numeric', month: 'long', year: 'numeric' }).format(ms) : '';
export const hour = ms => new Intl.DateTimeFormat('ar-u-nu-latn', { hour: 'numeric', minute: '2-digit' }).format(ms);
export function ago(ms) { const m = Math.round((Date.now() - ms) / 6e4); return m < 2 ? 'الآن' : m < 60 ? `قبل ${m} دقيقة` : m < 1440 ? `قبل ${Math.round(m / 60)} ساعة` : m < 2880 ? 'أمس' : day(ms); }
export const paras = s => e(s).split(/\n+/).filter(x => x.trim()).map(x => `<p>${x.replace(/(?:https:\/\/[^\s<]+)/g, u => `<a href="${u}" rel="noopener" target="_blank">${u}</a>`)}</p>`).join('');
export function form(el, fn) { el.addEventListener('submit', async ev => { ev.preventDefault(); const b = ev.submitter || $('button', el), err = $('.err', el); if (err) err.hidden = true; b.disabled = true; try { await fn(Object.fromEntries([...new FormData(el)]), b, el); } catch (x) { if (err && x.message) { err.hidden = false; err.textContent = x.message; } else if (x.message) toast(x.message); } finally { b.disabled = false; } }); }
export const opts = (l, v) => l.map(([k, t]) => `<option value="${e(k)}"${String(k) === String(v ?? '') ? ' selected' : ''}>${e(t)}</option>`).join('');
export const chapterOpts = (ch, v, first = 'اختر الباب') => opts([['', first], ...ch.flatMap(c => [[c.id, c.name], ...c.subs.map(x => [x.id, '— ' + x.name])])], v);
export async function sure(t, yes = 'نعم') { return new Promise(r => { const g = document.createElement('dialog'); g.innerHTML = `<p>${e(t)}</p><div class="go"><button class="btn">${e(yes)}</button><button class="btn line">إلغاء</button></div>`; document.body.append(g); g.showModal(); const [a, b] = $$('button', g); const end = v => { g.remove(); r(v); }; a.onclick = () => end(true); b.onclick = () => end(false); g.oncancel = () => end(false); }); }
