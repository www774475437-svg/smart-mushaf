import { api, Err } from './api.js';
import { page } from './pages.js';
import { syncAlemad } from './sync.js';
import { flush } from './notify.js';

const SEC = { 'x-content-type-options': 'nosniff', 'referrer-policy': 'strict-origin-when-cross-origin', 'strict-transport-security': 'max-age=31536000', 'permissions-policy': 'camera=(), geolocation=(), microphone=()' };
const CSP = h => `default-src 'self'; script-src 'self' https://www.gstatic.com https://apis.google.com; style-src 'self' 'unsafe-inline'; img-src 'self' data: blob: https://www.gstatic.com; font-src 'self'; media-src https:; connect-src 'self' https://identitytoolkit.googleapis.com https://securetoken.googleapis.com https://www.googleapis.com https://www.gstatic.com; frame-src ${h ? 'https://' + h + ' ' : ''}https://accounts.google.com; frame-ancestors 'none'; base-uri 'none'; form-action 'self'`;

export default {
  async fetch(req, env, ctx) {
    const url = new URL(req.url);
    if (url.pathname.startsWith('/api/')) {
      // التطبيق والموقع كلاهما يستعمل الرمز في الترويسة، لا ملفات تعريف الارتباط، فلا يستطيع موقع آخر أن يتصرف باسم أحد
      const H = { ...SEC, 'content-type': 'application/json; charset=utf-8', 'cache-control': 'no-store' };
      try {
        const pub = req.method === 'GET' && !req.headers.get('authorization') && /^\/api\/(home|fatwas|search|similar|fatwa\/\d+|chapters|sheikhs|sessions|config)$/.test(url.pathname);
        if (pub) H['cache-control'] = 'public, max-age=60';
        const r = await cached(pub && env.TEST_AUTH !== 'local-only', req, ctx, async () => new Response(JSON.stringify(await api(req, env, ctx, url)), { headers: H })); return r;
      } catch (e) {
        if (!(e instanceof Err)) console.error(url.pathname, e?.stack || String(e));
        return new Response(JSON.stringify({ error: e instanceof Err ? e.message : 'حدث خطأ، حاول مرة أخرى' }), { status: e instanceof Err ? e.code : 500, headers: { ...H, 'cache-control': 'no-store' } });
      }
    }
    if (req.method !== 'GET' && req.method !== 'HEAD') return new Response('', { status: 405 });
    if (env.ASSETS && !url.pathname.startsWith('/.') && /\.(css|js|png|svg|woff2|json)$/.test(url.pathname) && url.pathname !== '/_worker.js') {
      const r = await env.ASSETS.fetch(req), h = new Headers(r.headers); h.set('x-content-type-options', 'nosniff'); if (r.ok) h.set('cache-control', /woff2$/.test(url.pathname) ? 'public, max-age=31536000, immutable' : 'public, max-age=86400'); return new Response(r.body, { status: r.status, headers: h });
    }
    try {
      return await cached(env.TEST_AUTH !== 'local-only', req, ctx, async () => {
        const r = await page(env, url);
        const h = { ...SEC, 'content-security-policy': CSP(env.FB_AUTH_DOMAIN), 'content-type': r.type || 'text/html; charset=utf-8', 'cache-control': r.code === 404 ? 'no-store' : `public, max-age=${r.age ?? 60}` };
        if (r.to) return new Response('', { status: 301, headers: { location: r.to } });
        return new Response(r.body, { status: r.code || 200, headers: h });
      });
    } catch (e) { console.error(url.pathname, e?.stack || String(e)); return new Response('<!doctype html><html lang="ar" dir="rtl"><meta charset="utf-8"><title>خطأ</title><p style="font:18px sans-serif;padding:40px">تعذّر فتح الصفحة، أعد المحاولة بعد قليل.</p>', { status: 500, headers: { 'content-type': 'text/html; charset=utf-8', 'cache-control': 'no-store' } }); }
  },
  async scheduled(ev, env, ctx) {
    const set = (k, v) => env.DB.prepare('INSERT INTO settings(k,v) VALUES(?,?) ON CONFLICT(k) DO UPDATE SET v=excluded.v').bind(k, v).run();
    try { const r = await syncAlemad(env); if (!r.same) { console.log('sync', JSON.stringify(r)); await set('alemad_error', ''); await set('alemad_checked', String(Date.now())); } }
    catch (e) { console.error('sync', String(e)); await set('alemad_error', String(e).slice(0, 160)); }
    await flush(env);
    if (new Date(ev.scheduledTime).getMinutes() === 7) await env.DB.prepare('DELETE FROM hits WHERE until<?').bind(Date.now()).run();
  },
};
/** الصفحات العامة تُحفظ دقيقة عند أقرب خادم إلى القارئ، فتفتح سريعًا ولا تُتعب القاعدة. */
async function cached(on, req, ctx, make) {
  if (!on || req.method !== 'GET' || typeof caches === 'undefined') return make();
  const c = caches.default, hit = await c.match(req.url); if (hit) return hit;
  const r = await make(); if (r.status === 200 && /public/.test(r.headers.get('cache-control') || '')) ctx.waitUntil(c.put(req.url, r.clone())); return r;
}
