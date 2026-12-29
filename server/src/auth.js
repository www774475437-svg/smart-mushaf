// من هو صاحب الطلب: رمز الدخول من Firebase يُتحقق من توقيعه هنا، ولا يُصدَّق شيء يرسله المتصفح غيره.
const bytes = s => Uint8Array.from(atob(s.replace(/-/g, '+').replace(/_/g, '/')), c => c.charCodeAt(0));
const json = s => JSON.parse(new TextDecoder().decode(bytes(s)));
let KEYS = null, UNTIL = 0;
async function keys() {
  if (KEYS && Date.now() < UNTIL) return KEYS;
  const r = await fetch('https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com');
  if (!r.ok) throw new Error('keys ' + r.status);
  KEYS = (await r.json()).keys; UNTIL = Date.now() + 3600e3; return KEYS;
}
export async function verify(token, env) {
  try {
    if (env.TEST_AUTH === 'local-only' && token.startsWith('test:')) { const email = token.slice(5); return { uid: 'u_' + email, email, name: email.split('@')[0], verified: true, fresh: true }; }
    if (!env.FB_PROJECT) return null;
    const [h, p, s] = token.split('.'); const head = json(h), c = json(p), now = Date.now() / 1000;
    if (head.alg !== 'RS256' || c.aud !== env.FB_PROJECT || c.iss !== 'https://securetoken.google.com/' + env.FB_PROJECT || !c.sub || c.exp < now || c.iat > now + 60) return null;
    const jwk = (await keys()).find(k => k.kid === head.kid); if (!jwk) return null;
    const key = await crypto.subtle.importKey('jwk', jwk, { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, false, ['verify']);
    if (!await crypto.subtle.verify('RSASSA-PKCS1-v1_5', key, bytes(s), new TextEncoder().encode(h + '.' + p))) return null;
    return { uid: c.sub, email: String(c.email || '').toLowerCase(), name: c.name || '', verified: c.email_verified === true, fresh: now - (c.auth_time || 0) < 600 };
  } catch { return null; }
}
export async function sha(s) { return [...new Uint8Array(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(s)))].map(b => b.toString(16).padStart(2, '0')).join(''); }
const list = s => String(s || '').toLowerCase().split(/[\s,]+/).filter(Boolean);

/** المستخدم ودوره: owner المدير العام، sheikh شيخ، editor مشرف. */
export async function who(req, env) {
  const m = /^Bearer (.+)$/.exec(req.headers.get('authorization') || ''); if (!m) return null;
  const u = await verify(m[1], env); if (!u) return null;
  const row = await env.DB.prepare('SELECT * FROM users WHERE uid=?').bind(u.uid).first();
  if (!row) await env.DB.prepare('INSERT OR IGNORE INTO users(uid,email,name,at) VALUES(?,?,?,?)').bind(u.uid, u.email, u.name.slice(0, 60), Date.now()).run();
  else if (row.email !== u.email) await env.DB.prepare('UPDATE users SET email=? WHERE uid=?').bind(u.email, u.uid).run();
  u.blocked = !!row?.blocked; u.mail_ok = row ? !!row.mail_ok : true; if (row?.name) u.name = row.name;
  if (u.email && u.verified) {
    let s = await env.DB.prepare('SELECT * FROM staff WHERE email=?').bind(u.email).first();
    const salman = list(env.SALMAN_EMAIL).includes(u.email);
    if (!s && (salman || list(env.OWNERS).includes(u.email))) {
      await env.DB.prepare('INSERT OR IGNORE INTO staff(email,uid,name,role,sheikh_id,by,at) VALUES(?,?,?,?,?,?,?)').bind(u.email, u.uid, salman ? 'سلمان بن صالح العماد' : u.name || 'الإدارة', 'owner', salman ? 1 : null, 'site', Date.now()).run();
      s = await env.DB.prepare('SELECT * FROM staff WHERE email=?').bind(u.email).first();
    }
    if (s) { u.staff = s; u.role = s.role; u.sheikh = s.sheikh_id; u.staffName = s.name; if (s.uid !== u.uid) await env.DB.prepare('UPDATE staff SET uid=? WHERE email=?').bind(u.uid, u.email).run(); }
  }
  return u;
}
