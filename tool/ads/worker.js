// tibyan-ads: keeps the numbers of the Google ad, sent each hour by a reading-only script in the Ads
// account, and gives them to the developer's own verified account alone.
const PROJECT = 'tibyan-quran', OWNER = 'بريد حساب المطوّر';
const out = (o, s = 200) => new Response(JSON.stringify(o), { status: s, headers: { 'content-type': 'application/json; charset=utf-8', 'cache-control': 'no-store' } });
const b64 = (s) => Uint8Array.from(atob(s.replace(/-/g, '+').replace(/_/g, '/')), (c) => c.charCodeAt(0));
const part = (s) => JSON.parse(new TextDecoder().decode(b64(s)));

async function same(a, b) {
  const h = async (x) => new Uint8Array(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(x)));
  const [x, y] = await Promise.all([h(a), h(b)]);
  let d = 0;
  for (let i = 0; i < x.length; i++) d |= x[i] ^ y[i];
  return d === 0;
}

export async function owner(token, now = Date.now() / 1000) {
  try {
    const [h, p, s] = token.split('.');
    const head = part(h), c = part(p);
    if (head.alg !== 'RS256' || c.aud !== PROJECT || c.iss !== `https://securetoken.google.com/${PROJECT}`) return false;
    if (!c.sub || c.exp < now || c.iat > now + 300) return false;
    if (c.email_verified !== true || String(c.email).toLowerCase() !== OWNER.toLowerCase()) return false;
    const r = await fetch('https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com', { cf: { cacheTtl: 3600 } });
    const jwk = (await r.json()).keys.find((k) => k.kid === head.kid);
    if (!jwk) return false;
    const key = await crypto.subtle.importKey('jwk', jwk, { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, false, ['verify']);
    return await crypto.subtle.verify('RSASSA-PKCS1-v1_5', key, b64(s), new TextEncoder().encode(`${h}.${p}`));
  } catch (_) { return false; }
}

const num = (v) => (Number.isFinite(+v) && +v >= 0 ? +v : 0);
const txt = (v, n = 60) => String(v ?? '').slice(0, n);
export function clean(j) {
  return {
    at: Date.now(),
    list: (Array.isArray(j.list) ? j.list : []).slice(0, 20).map((c) => ({
      name: txt(c.name), status: txt(c.status), state: txt(c.state), why: (Array.isArray(c.why) ? c.why : []).slice(0, 6).map((x) => txt(x)),
      end: txt(c.end, 10), budget: num(c.budget),
      days: (Array.isArray(c.days) ? c.days : []).slice(-60).map((d) => ({ d: txt(d.d, 10), v: num(d.v), c: num(d.c), i: num(d.i), m: num(d.m) })),
    })),
  };
}

export default {
  async fetch(req, env) {
    if (new URL(req.url).pathname !== '/') return out({ error: 'none' }, 404);
    if (req.method === 'POST') {
      if (!env.ADS_KEY || env.ADS_KEY.length < 12 || !(await same(req.headers.get('x-key') || '', env.ADS_KEY))) return out({ error: 'key' }, 403);
      const t = await req.text();
      if (t.length > 60000) return out({ error: 'big' }, 413);
      let j;
      try { j = JSON.parse(t); } catch (_) { return out({ error: 'json' }, 400); }
      await env.ADS.put('now', JSON.stringify(clean(j)));
      return out({ ok: true });
    }
    if (req.method === 'GET') {
      if (!(await owner((req.headers.get('authorization') || '').replace(/^Bearer /, '')))) return out({ error: 'auth' }, 403);
      return out(JSON.parse((await env.ADS.get('now')) || '{"at":0,"list":[]}'));
    }
    return out({ error: 'method' }, 405);
  },
};
