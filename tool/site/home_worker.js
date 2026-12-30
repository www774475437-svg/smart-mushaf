// tibyanalquran.com/ : the site's first page and its pictures, brought from the site's own files; every other
// address goes on to the site as it was.
const FILES = 'https://raw.githubusercontent.com/www774475437-svg/smart-mushaf/gh-pages/';
const KIND = { html: 'text/html; charset=utf-8', png: 'image/png', webp: 'image/webp' };
export default {
  async fetch(request) {
    const url = new URL(request.url);
    const p = url.pathname;
    const name = p === '/' ? 'home.html' : /^\/home\/[a-z]+\.(png|webp)$/.test(p) ? p.slice(1) : '';
    if (!name || (request.method !== 'GET' && request.method !== 'HEAD')) return fetch(request);
    const r = await fetch(FILES + name, { cf: { cacheEverything: true, cacheTtl: 600 } });
    if (!r.ok) return fetch(request);
    return new Response(request.method === 'HEAD' ? null : r.body, {
      headers: { 'content-type': KIND[name.split('.').pop()], 'cache-control': 'public, max-age=600', 'x-content-type-options': 'nosniff' },
    });
  },
};
