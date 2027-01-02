// The sending of phone alerts for «تبيان القرآن» (asked 2027-01-02). This block is pasted into the site's worker
// (tibyan-site, in the Cloudflare dashboard editor) and is reached by one line at the head of its fetch:
//     if (new URL(request.url).pathname.startsWith('/push/')) return pushApi(request, env);
// It stands by itself: its names all begin with px, and it uses nothing of the rest of the worker.
// The key FCM_KEY (the Firebase service account) is a secret in the worker's settings; it is never written here.
//   GET  /push/status            whether the key is there (no secrets)
//   POST /push/all  {title, body, a, who}   the developer alone: every phone («all»), or «ios» / «android»
//   POST /push/to   {uid, title, body, a}   the developer alone: one reader's phones (push/{uid} in Firestore)
//   POST /push/dev  {name}                   any reader with an account: tells the developer's phones that he wrote
const PX = { keys: null, at: 0, gt: null, gat: 0, last: new Map() };
const PX_PROJECT = 'tibyan-quran', PX_DEV = 'www774475437@gmail.com';
const PX_CORS = { 'access-control-allow-origin': '*', 'access-control-allow-headers': 'authorization, content-type', 'access-control-allow-methods': 'GET, POST, OPTIONS' };
const pxJ = (o, s = 200) => new Response(JSON.stringify(o), { status: s, headers: { 'content-type': 'application/json; charset=utf-8', 'cache-control': 'no-store', ...PX_CORS } });
const pxB = (x) => btoa(typeof x === 'string' ? x : String.fromCharCode(...new Uint8Array(x))).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
const pxD = (s) => Uint8Array.from(atob(s.replace(/-/g, '+').replace(/_/g, '/') + '==='.slice((s.length + 3) % 4)), (c) => c.charCodeAt(0));
const pxT = (x) => JSON.parse(new TextDecoder().decode(pxD(x)));

// who is asking: his Firebase sign-in token, checked against Google's own keys
async function pxUser(req) {
  try {
    const p = (req.headers.get('authorization') || '').replace(/^Bearer\s+/i, '').split('.');
    if (p.length !== 3) return null;
    const h = pxT(p[0]), c = pxT(p[1]), now = Date.now() / 1000;
    if (h.alg !== 'RS256' || c.aud !== PX_PROJECT || c.iss !== 'https://securetoken.google.com/' + PX_PROJECT || !(c.exp > now) || !(c.iat < now + 300) || !c.sub) return null;
    if (!PX.keys || Date.now() - PX.at > 3600e3 || !PX.keys.find((x) => x.kid === h.kid)) {
      PX.keys = (await (await fetch('https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com')).json()).keys || [];
      PX.at = Date.now();
    }
    const k = PX.keys.find((x) => x.kid === h.kid);
    if (!k) return null;
    const key = await crypto.subtle.importKey('jwk', { kty: k.kty, n: k.n, e: k.e, alg: 'RS256', ext: true }, { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, false, ['verify']);
    const ok = await crypto.subtle.verify('RSASSA-PKCS1-v1_5', key, pxD(p[2]), new TextEncoder().encode(p[0] + '.' + p[1]));
    return ok ? c : null;
  } catch (e) {
    return null;
  }
}

// the site's own pass at Google, from the key (kept an hour)
async function pxGoogle(env) {
  if (PX.gt && Date.now() - PX.gat < 3000e3) return PX.gt;
  const k = JSON.parse(env.FCM_KEY), now = Math.floor(Date.now() / 1000);
  const der = Uint8Array.from(atob(k.private_key.replace(/-----[^-]+-----/g, '').replace(/\s+/g, '')), (c) => c.charCodeAt(0));
  const key = await crypto.subtle.importKey('pkcs8', der, { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, false, ['sign']);
  const s = pxB(JSON.stringify({ alg: 'RS256', typ: 'JWT' })) + '.' + pxB(JSON.stringify({ iss: k.client_email, scope: 'https://www.googleapis.com/auth/firebase.messaging https://www.googleapis.com/auth/datastore', aud: 'https://oauth2.googleapis.com/token', iat: now, exp: now + 3600 }));
  const sg = await crypto.subtle.sign('RSASSA-PKCS1-v1_5', key, new TextEncoder().encode(s));
  const r = await fetch('https://oauth2.googleapis.com/token', { method: 'POST', headers: { 'content-type': 'application/x-www-form-urlencoded' }, body: 'grant_type=urn%3Aietf%3Aparams%3Aoauth%3Agrant-type%3Ajwt-bearer&assertion=' + s + '.' + pxB(sg) });
  const d = await r.json();
  if (!d.access_token) throw new Error('google ' + r.status);
  PX.gt = d.access_token;
  PX.gat = Date.now();
  return PX.gt;
}

async function pxSend(env, target, title, body, a) {
  const m = { ...target, notification: { title, body }, data: { a: a || '' }, android: { priority: 'HIGH', notification: { channel_id: 'tibyan_push' } }, apns: { payload: { aps: { sound: 'default' } } } };
  const r = await fetch('https://fcm.googleapis.com/v1/projects/' + PX_PROJECT + '/messages:send', { method: 'POST', headers: { authorization: 'Bearer ' + (await pxGoogle(env)), 'content-type': 'application/json' }, body: JSON.stringify({ message: m }) });
  const d = await r.json().catch(() => ({}));
  return { ok: r.ok, why: r.ok ? '' : String((d.error && ((((d.error.details || [])[0] || {}).errorCode) || d.error.status)) || r.status) };
}

// the phones of one reader, from his own paper
async function pxPhones(env, uid) {
  const r = await fetch('https://firestore.googleapis.com/v1/projects/' + PX_PROJECT + '/databases/(default)/documents/push/' + encodeURIComponent(uid), { headers: { authorization: 'Bearer ' + (await pxGoogle(env)) } });
  if (!r.ok) return [];
  const f = ((await r.json()).fields || {}).t;
  return (((f || {}).arrayValue || {}).values || []).map((x) => x.stringValue).filter((x) => typeof x === 'string' && x.length > 20).slice(0, 5);
}

async function pushApi(req, env) {
  try {
    if (req.method === 'OPTIONS') return new Response(null, { status: 204, headers: PX_CORS });
    const path = new URL(req.url).pathname;
    if (path === '/push/status') return pxJ({ key: !!env.FCM_KEY, v: 1 });
    if (req.method !== 'POST') return pxJ({ error: 'method' }, 405);
    if (!env.FCM_KEY) return pxJ({ error: 'key' }, 503);
    const u = await pxUser(req);
    if (!u) return pxJ({ error: 'login' }, 401);
    const dev = u.email === PX_DEV && u.email_verified === true;
    const b = await req.json().catch(() => ({}));
    const cut = (x, n) => String(x == null ? '' : x).replace(/\s+/g, ' ').trim().slice(0, n);
    const title = cut(b.title, 80), body = cut(b.body, 240), a = cut(b.a, 300);
    if (path === '/push/all') {
      if (!dev) return pxJ({ error: 'owner' }, 403);
      if (!title) return pxJ({ error: 'title' }, 400);
      const who = b.who === 'ios' || b.who === 'android' ? b.who : 'all';
      const r = await pxSend(env, { topic: who }, title, body, a);
      return pxJ(r.ok ? { ok: true, who } : { error: r.why }, r.ok ? 200 : 502);
    }
    if (path === '/push/to') {
      if (!dev) return pxJ({ error: 'owner' }, 403);
      const uid = cut(b.uid, 128);
      if (!uid || !title) return pxJ({ error: 'fields' }, 400);
      let sent = 0;
      for (const t of await pxPhones(env, uid)) if ((await pxSend(env, { token: t }, title, body, a)).ok) sent++;
      return pxJ({ ok: true, sent });
    }
    if (path === '/push/dev') {
      // one word in five minutes from each reader, and the words are the site's own: only his name goes
      if (u.firebase && u.firebase.sign_in_provider === 'anonymous') return pxJ({ error: 'guest' }, 403);
      const was = PX.last.get(u.sub) || 0;
      if (Date.now() - was < 300e3) return pxJ({ ok: true, held: true });
      PX.last.set(u.sub, Date.now());
      if (PX.last.size > 5000) PX.last.clear();
      const r = await pxSend(env, { topic: 'dev' }, 'رسالة جديدة من قارئ', cut(b.name, 40) || 'قارئ', 'dm');
      return pxJ(r.ok ? { ok: true } : { error: r.why }, r.ok ? 200 : 502);
    }
    return pxJ({ error: 'path' }, 404);
  } catch (e) {
    return pxJ({ error: 'fail' }, 500);
  }
}
