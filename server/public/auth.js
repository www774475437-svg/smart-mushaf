// تسجيل الدخول عبر Firebase. يُحمّل في الصفحات التي تحتاجه فقط، فتبقى صفحات القراءة خفيفة.
const VER = '13.5.1'; let A = null, F = null, ready = null; const local = /^(localhost|127\.0\.0\.1)$/.test(location.hostname);
export let config = null;
const test = () => local && mem.get('test');
export const start = () => ready ||= (async () => {
  config = await (await fetch('/api/config')).json(); if (!config.firebase) return;
  const [{ initializeApp }, m] = await Promise.all([import(`https://www.gstatic.com/firebasejs/${VER}/firebase-app.js`), import(`https://www.gstatic.com/firebasejs/${VER}/firebase-auth.js`)]);
  F = m; A = m.getAuth(initializeApp(config.firebase)); A.languageCode = 'ar'; await A.authStateReady();
})();
export const token = async (fresh = false) => { if (test()) return 'test:' + test(); await start(); return A?.currentUser ? A.currentUser.getIdToken(fresh) : null; };
export async function call(m, u, b) {
  const t = await token(), r = await fetch('/api' + u, { method: m, headers: { ...(t ? { authorization: 'Bearer ' + t } : {}), ...(b ? { 'content-type': 'application/json' } : {}) }, body: b ? JSON.stringify(b) : undefined });
  const j = await r.json().catch(() => ({ error: 'تعذّر الاتصال' })); if (!r.ok) throw Object.assign(new Error(j.error || 'تعذّر الاتصال'), { code: r.status }); return j;
}
const MSG = { 'auth/invalid-credential': 'البريد أو كلمة المرور غير صحيحة', 'auth/email-already-in-use': 'لهذا البريد حساب، فسجّل دخولك', 'auth/weak-password': 'اختر كلمة مرور أطول (8 أحرف فأكثر)', 'auth/popup-closed-by-user': '', 'auth/cancelled-popup-request': '', 'auth/popup-blocked': 'المتصفح منع نافذة الدخول، اسمح بها وأعد المحاولة', 'auth/too-many-requests': 'محاولات كثيرة، انتظر قليلًا', 'auth/invalid-email': 'اكتب البريد صحيحًا', 'auth/network-request-failed': 'تحقق من اتصالك', 'auth/account-exists-with-different-credential': 'سجّلت من قبل بهذا البريد بطريقة أخرى، فادخل بها' };
export const say = e => MSG[e.code] ?? (e.code ? 'تعذّر الدخول، أعد المحاولة' : e.message);
export async function enter(how, email, pass) {
  if (local && how === 'test') { mem.set('test', email); mem.set('in', '1'); return; }
  await start(); if (!A) throw new Error('تسجيل الدخول لم يُفعّل بعد');
  if (how === 'google') { const p = new F.GoogleAuthProvider(); p.setCustomParameters({ prompt: 'select_account' }); await F.signInWithPopup(A, p); }
  if (how === 'apple') { const p = new F.OAuthProvider('apple.com'); p.addScope('email'); p.addScope('name'); await F.signInWithPopup(A, p); }
  if (how === 'in') await F.signInWithEmailAndPassword(A, email, pass);
  if (how === 'up') { const c = await F.createUserWithEmailAndPassword(A, email, pass); await F.sendEmailVerification(c.user); }
  if (how === 'reset') return F.sendPasswordResetEmail(A, email);
  mem.set('in', '1');
}
export const resend = async () => { await start(); await F.sendEmailVerification(A.currentUser); };
export const recheck = async () => { await start(); await A?.currentUser?.reload(); await token(true); };
export async function leave() { mem.set('in', null); mem.set('test', null); mem.set('saves', null); await start(); if (A) await F.signOut(A); }
export async function drop() { await call('DELETE', '/me'); try { if (A?.currentUser) await A.currentUser.delete(); } catch {} await leave(); }
export { local };
