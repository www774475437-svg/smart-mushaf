// يفحص الخادم كله على نسخة محلية: npx wrangler dev ثم node test/run.mjs
const B = process.env.BASE || 'http://127.0.0.1:8787'; let ok = 0, bad = 0;
const t = (n, c, x) => { if (c) ok++; else { bad++; console.log('✗', n, x === undefined ? '' : JSON.stringify(x).slice(0, 300)); } };
const call = async (m, u, b, who) => { const r = await fetch(B + '/api' + u, { method: m, headers: { ...(who ? { authorization: 'Bearer test:' + who } : {}), ...(b ? { 'content-type': 'application/json' } : {}) }, body: b ? JSON.stringify(b) : undefined }); return { s: r.status, j: await r.json() }; };
const OW = 'salman@test.local', DEV = 'dev@test.local', S2 = `sheikh${Date.now()}@test.local`, ED = `ed${Date.now()}@test.local`, U = `u${Date.now()}@test.local`, U2 = `v${Date.now()}@test.local`; let r;
r = await call('GET', '/me', null, OW); t('الشيخ مدير عام بصفحته', r.j.role === 'owner' && r.j.sheikh === 1, r);
r = await call('POST', '/staff/sync', {}, OW); t('السحب من تطبيق الشيخ', r.s === 200 && (r.j.added > 0 || r.j.changed >= 0), r); console.log('sync', r.j);
r = await call('GET', '/sheikhs'); t('للشيخ فتاوى', r.j.items[0].n > 5, r.j.items[0]);
r = await call('GET', '/home'); t('الرئيسية', r.j.fresh.length > 5); const F = r.j.fresh[0].id;
r = await call('GET', '/search?q=' + encodeURIComponent('البسملة قبل الوضوء')); t('البحث', r.j.items[0]?.title.includes('البسملة'), r.j.items.map(x => x.title));
r = await call('GET', '/search?q=' + encodeURIComponent('للصلاه في جماعه')); t('البحث بصيغة أخرى', r.j.total > 0, r.j);
r = await call('GET', '/search?q=' + F); t('البحث بالرقم', r.j.items[0]?.id === F);
r = await call('GET', '/search?q=' + encodeURIComponent('" OR * ) NEAR(')); t('بحث برموز لا يعطله', r.s === 200, r);
// صلاحيات
for (const [m, u] of [['GET', '/staff'], ['GET', '/staff/questions'], ['GET', '/staff/people'], ['POST', '/staff/invites'], ['POST', '/staff/fatwas'], ['GET', '/staff/threads/1'], ['GET', '/staff/settings']]) { r = await call(m, u, m === 'POST' ? {} : null, U); t('ممنوع على السائل ' + u, r.s === 403, r); r = await call(m, u, m === 'POST' ? {} : null); t('ممنوع بلا دخول ' + u, r.s === 401, r); }
// الدعوة
r = await call('POST', '/staff/invites', { email: S2, name: 'محمد التجريبي', role: 'sheikh', title: 'الشيخ' }, OW); t('إنشاء دعوة', /\/invite#\w{48}$/.test(r.j.link), r); const tok = r.j.link.split('#')[1];
r = await call('POST', '/invite', { token: tok }, U); t('الدعوة لغير صاحب البريد تُرد', r.s === 403, r);
const two = await Promise.all([call('POST', '/invite', { token: tok }, S2), call('POST', '/invite', { token: tok }, S2)]); t('تُقبل مرة واحدة فقط', two.filter(x => x.s === 200).length === 1, two);
r = await call('POST', '/invite', { token: tok }, S2); t('تنتهي بعد الدخول', r.s === 410 || r.s === 409, r);
r = await call('GET', '/me', null, S2); t('صار شيخًا', r.j.role === 'sheikh' && r.j.sheikh > 1, r); const sid2 = r.j.sheikh;
r = await call('POST', '/staff/invites', { email: 'x@y.zz', name: 'أحد الناس' }, S2); t('الشيخ لا يدعو', r.s === 403, r);
r = await call('POST', '/staff/invites', { email: ED, name: 'مشرف تجريبي', role: 'editor' }, OW); await call('POST', '/invite', { token: r.j.link.split('#')[1] }, ED); r = await call('GET', '/me', null, ED); t('صار مشرفًا', r.j.role === 'editor');
// السؤال والجواب
r = await call('POST', '/questions', { text: 'ما حكم المسح على الجورب الخفيف في السفر؟', name: 'سائل', country: 'اليمن', sheikh: sid2 }, U); t('إرسال سؤال', r.j.id > 0, r); const q = r.j.id;
r = await call('POST', '/questions', { text: 'سؤال خاص لا أريد نشره لأحد من الناس', private: true }, U); const qp = r.j.id;
r = await call('GET', '/questions', null, U2); t('لا يرى أسئلة غيره', r.j.items.length === 0);
r = await call('GET', '/staff/questions/' + q, null, S2); t('الشيخ يرى سؤاله بلا بريد السائل', r.j.id === q && !JSON.stringify(r.j).includes(U), r);
r = await call('POST', `/staff/questions/${q}/answer`, { answer: 'جواب' }, ED); t('المشرف لا يجيب', r.s === 403, r);
r = await call('POST', `/staff/questions/${q}/answer`, { answer: `الحمد لله. قال ابن تيمية: «كلام للتجربة». وانظر الفتوى رقم ${F}.\nوالله أعلم.`, publish: true, chapter: 'tayammum', title: 'المسح على الجورب الخفيف' }, S2); t('الجواب والنشر', r.j.fatwa > 0, r); const f2 = r.j.fatwa;
r = await call('GET', '/fatwa/' + f2); t('الإحالة برقم', r.j.refs?.[0]?.id === F, r.j.refs); t('اسم المجيب', r.j.sheikh === 'محمد التجريبي'); t('بلا اسم السائل ولا بريده', !JSON.stringify(r.j).includes('سائل"') && !JSON.stringify(r.j).includes('@'), r.j);
r = await call('GET', '/fatwa/' + F); t('أحالت إليها', r.j.back.some(x => x.id === f2));
r = await call('GET', '/questions', null, U); t('وصل الجواب إلى السائل', r.j.items.find(x => x.id === q)?.fatwa_id === f2); r = await call('GET', '/me', null, U); t('عدد الجديد', r.j.unseen === 1, r.j);
r = await call('POST', '/questions', { text: 'أستوضح: وإذا كان مخرقًا؟ جزاكم الله خيرا', parent: q }, U); t('استيضاح', r.j.id > 0); r = await call('POST', '/questions', { text: 'استيضاح ثانٍ لا يقبل هنا', parent: q }, U); t('استيضاح واحد', r.s === 400, r);
r = await call('POST', `/staff/questions/${qp}/answer`, { answer: 'جواب خاص', publish: true }, OW); t('الخاص لا يُنشر', r.s === 400, r); r = await call('POST', `/staff/questions/${qp}/answer`, { answer: 'جواب خاص' }, OW); t('جواب خاص', r.j.ok && !r.j.fatwa, r);
r = await call('POST', `/staff/questions/${qp}/answer`, { answer: 'جواب آخر' }, S2); t('لا يُكتب فوق جواب شيخ آخر', r.s === 409, r); r = await call('POST', '/questions', { text: 'سؤال موجّه إلى الشيخ سلمان وحده هنا', sheikh: 1 }, U2); r = await call('GET', '/staff/questions/' + r.j.id, null, S2); t('لا يرى ما وُجّه إلى غيره', r.s === 404, r);
r = await call('POST', '/staff/fatwas', { id: F, title: 'تغيير', answer: 'تغيير' }, S2); t('لا يعدّل فتوى غيره', r.s === 403, r);
const before = (await call('GET', '/fatwa/' + F)).j; r = await call('POST', '/staff/fatwas', { id: F, title: 'عنوان من المشرف', answer: 'تحريف', question: before.question, chapter: before.chapter, state: 'published' }, ED); r = await call('GET', '/fatwa/' + F); t('المشرف يعدّل العنوان دون نص الجواب', r.j.title === 'عنوان من المشرف' && r.j.answer === before.answer, r.j.title);
await call('POST', '/staff/sync', {}, OW); r = await call('GET', '/fatwa/' + F); t('السحب لا يمسح تعديل المشرف', r.j.title === 'عنوان من المشرف', r.j.title); await call('POST', '/staff/fatwas', { id: F, title: before.title, answer: before.answer, question: before.question, chapter: before.chapter, state: 'published' }, OW);
// الملخص
r = await call('GET', '/staff/summaries', null, OW); t('الملخص المقترح منقول بنصه', r.j.items.filter(x => x.summary).every(x => { const n = s => s.replace(/\*/g, '').replace(/\s+/g, ' '); return x.summary.split(/(?<=[.؟!]) /).every(k => n(x.answer).includes(n(k).trim())); }), r); t('لا يظهر الملخص قبل اعتماده', (await call('GET', '/fatwa/' + F)).j.summary === '');
{ const x = r.j.items[0]; await call('POST', '/staff/summaries', { id: x.id, summary: 'ملخص معتمد' }, OW); const y = await call('GET', '/fatwa/' + x.id); t('يظهر بعد اعتماده', y.j.summary === 'ملخص معتمد'); const z = await call('POST', '/staff/summaries', { id: x.id, summary: 'غيره' }, S2); t('لا يعتمد ملخص غيره', z.s === 403, z); await call('POST', '/staff/summaries', { id: x.id, summary: '' }, OW); }
r = await call('POST', '/staff/suggest', { question: 'ما حكم كذا في السفر', answer: 'وعليكم السلام ورحمة الله وبركاته. يجوز كذا في السفر عند الحاجة إليه وهو قول جمهور أهل العلم من المتقدمين والمتأخرين. لكن بشرط ألا يتخذه عادة في كل أسفاره. وقد تكلم العلماء في هذه المسألة كثيرا وأطالوا الكلام فيها في كتبهم المعروفة. ومن أراد الزيادة فليرجع إلى كلامهم في مواضعه من كتب الفقه والحديث. والله أعلم.' }, OW); t('لا يُنقل الحكم دون شرطه', r.j.summary.includes('يجوز كذا') && r.j.summary.includes('بشرط'), r);
r = await call('GET', '/staff/summaries', null, U); t('الملخصات ممنوعة على السائل', r.s === 403);
// المراسلة
r = await call('POST', '/staff/threads', { email: S2 }, OW); const th = r.j.id; await call('POST', '/staff/threads/' + th, { text: 'السلام عليكم' }, OW); r = await call('GET', '/staff/threads/' + th, null, S2); t('رسالة خاصة', r.j.items?.[0]?.text === 'السلام عليكم', r); r = await call('GET', '/staff/threads/' + th, null, ED); t('لا يقرؤها ثالث', r.s === 404, r); r = await call('POST', '/staff/threads/1', { text: 'x', question: qp }, OW); t('الخاص لا يُعرض في المجلس', r.s === 400, r);
// مجلس
r = await call('POST', '/staff/sessions', { title: 'مجلس تجريبي', starts: Date.now() - 1000, ends: Date.now() + 36e5 }, S2); const ses = r.j.id; r = await call('POST', '/questions', { text: 'سؤال في المجلس التجريبي الآن', session: ses }, U2); t('سؤال في المجلس', r.j.id > 0, r); r = await call('POST', `/staff/questions/${r.j.id}/answer`, { answer: 'جواب في المجلس', publish: true }, S2); r = await call('GET', '/fatwas?session=' + ses); t('أجوبة المجلس', r.j.total === 1, r);
r = await call('POST', '/staff/sheikh', { id: 1, bio: 'x' }, S2); r = await call('GET', '/sheikhs'); t('لا يعدّل صفحة غيره', r.j.items.find(x => x.id === 1).bio !== 'x'); r = await call('POST', '/staff/sheikh', { bio: '', links: [['x', 'javascript:alert(1)']] }, S2); t('رابط غير آمن يُرد', r.s === 400, r);
for (let i = 0; i < 4; i++) r = await call('POST', '/questions', { text: 'سؤال متكرر للحد اليومي رقم ' + i }, U2); t('حدّ الأسئلة اليومي', r.s === 429, r);
r = await call('DELETE', '/staff/people', { email: S2 }, OW); r = await call('GET', '/staff', null, S2); t('المُزال لا يدخل', r.s === 403, r); r = await call('GET', '/fatwa/' + f2); t('تبقى فتواه', r.s === 200); await call('DELETE', '/staff/people', { email: ED }, OW);
r = await call('POST', '/staff/bind', { id: sid2, email: 'new' + S2, owner: true }, S2); t('الربط للمدير وحده', r.s === 403, r); r = await call('POST', '/staff/bind', { id: 1, email: 'x@test.local' }, OW); t('لا تُربط صفحة لها حساب', r.s === 400, r); r = await call('POST', '/staff/bind', { id: sid2, email: 'new' + S2, owner: true }, OW); r = await call('GET', '/me', null, 'new' + S2); t('ربط صفحة ببريد', r.j.role === 'owner' && r.j.sheikh === sid2, r);
r = await call('DELETE', '/me', null, U); r = await call('GET', '/questions', null, U); t('حذف الحساب يمحو أسئلته', r.j.items.length === 0);
// الصفحات
for (const u of ['/', '/chapters', '/chapter/taharah', '/sheikhs', '/sheikh/salman-alemad', '/latest', '/read', '/featured', '/modern', '/sessions', '/sessions/' + ses, '/search', '/search?q=%D8%A7%D9%84%D9%88%D8%B6%D9%88%D8%A1', '/f/' + f2, '/ask', '/account', '/saved', '/panel', '/invite', '/about', '/privacy', '/sitemap.xml', '/rss.xml', '/robots.txt', '/style.css', '/app.js', '/manifest.json', '/icon-180.png']) { const x = await fetch(B + u); const b = await x.text(); t('صفحة ' + u, x.status === 200 && !b.includes('undefined') && !b.includes('[object'), [x.status, b.match(/.{40}undefined.{40}/)?.[0]]); }
t('404', (await fetch(B + '/f/999999')).status === 404); { const x = await (await fetch(B + '/search?q=%3Cscript%3Ealert(1)%3C/script%3E')).text(); t('لا حقن في الصفحة', !x.includes('<script>alert')); }
console.log(`نجح ${ok}، وأخفق ${bad}`); process.exit(bad ? 1 : 0);
