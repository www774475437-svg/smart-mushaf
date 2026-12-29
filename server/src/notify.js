// البريد والإشعارات. لا يُكتب نص السؤال ولا الجواب في البريد ولا في الإشعار، فقد يراه غير صاحبه.
import { esc } from './text.js';
const b64 = b => btoa(String.fromCharCode(...new Uint8Array(b))).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
const enc = s => new TextEncoder().encode(s);
let TOKEN = null, UNTIL = 0;
async function access(sa) {
  if (TOKEN && Date.now() < UNTIL) return TOKEN;
  const now = Math.floor(Date.now() / 1000), h = b64(enc('{"alg":"RS256","typ":"JWT"}'));
  const p = b64(enc(JSON.stringify({ iss: sa.client_email, aud: 'https://oauth2.googleapis.com/token', iat: now, exp: now + 3600, scope: 'https://www.googleapis.com/auth/firebase.messaging' })));
  const der = Uint8Array.from(atob(sa.private_key.replace(/-----[^-]+-----/g, '').replace(/\s+/g, '')), c => c.charCodeAt(0));
  const key = await crypto.subtle.importKey('pkcs8', der, { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, false, ['sign']);
  const sig = b64(await crypto.subtle.sign('RSASSA-PKCS1-v1_5', key, enc(`${h}.${p}`)));
  const j = await (await fetch('https://oauth2.googleapis.com/token', { method: 'POST', body: new URLSearchParams({ grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer', assertion: `${h}.${p}.${sig}` }) })).json();
  if (!j.access_token) throw new Error('fcm token'); TOKEN = j.access_token; UNTIL = Date.now() + 50 * 6e4; return TOKEN;
}
const queue = (env, kind, dest, data) => env.DB.prepare('INSERT INTO outbox(kind,dest,data,at) VALUES(?,?,?,?)').bind(kind, dest, JSON.stringify(data), Date.now()).run();
export const push = (env, topic, title, body, open) => env.FCM_SA ? queue(env, 'push', topic, { title, body, open }) : null;
export const topicOf = async uid => 'u_' + uid.replace(/[^\w-]/g, '_');
export const mail = (env, to, subject, body, button, url) => env.RESEND_KEY && env.MAIL_FROM && to ? queue(env, 'mail', to, { subject, body, button, url }) : null;

export async function announce(env, id) {
  const f = await env.DB.prepare('SELECT f.id,f.title,f.sheikh_id,s.name FROM fatwas f JOIN sheikhs s ON s.id=f.sheikh_id WHERE f.id=?').bind(id).first();
  if (f) await push(env, 'sheikh_' + f.sheikh_id, `فتوى جديدة للشيخ ${f.name}`, f.title, 'fatwa:' + id);
}
export async function flush(env) {
  if (!env.FCM_SA && !env.RESEND_KEY) return;
  const rows = (await env.DB.prepare('SELECT * FROM outbox WHERE tries<5 ORDER BY id LIMIT 30').all()).results;
  for (const r of rows) {
    const d = JSON.parse(r.data); let ok = false;
    // يُحجز قبل الإرسال حتى لا يُرسل مرتين
    const got = await env.DB.prepare('UPDATE outbox SET tries=tries+1 WHERE id=? AND tries=?').bind(r.id, r.tries).run(); if (!got.meta.changes) continue;
    try {
      if (r.kind === 'push' && env.FCM_SA) {
        const sa = JSON.parse(env.FCM_SA);
        const x = await fetch(`https://fcm.googleapis.com/v1/projects/${sa.project_id}/messages:send`, { method: 'POST', headers: { authorization: 'Bearer ' + await access(sa), 'content-type': 'application/json' },
          body: JSON.stringify({ message: { topic: r.dest, notification: { title: d.title, body: d.body }, data: { open: d.open || '' }, android: { priority: 'HIGH' }, apns: { payload: { aps: { sound: 'default' } } } } }) });
        ok = x.ok; if (!ok) console.log('push', x.status);
      } else if (r.kind === 'mail' && env.RESEND_KEY) {
        const x = await fetch('https://api.resend.com/emails', { method: 'POST', headers: { authorization: 'Bearer ' + env.RESEND_KEY, 'content-type': 'application/json', 'idempotency-key': 'm' + r.id + '-' + r.at },
          body: JSON.stringify({ from: env.MAIL_FROM, to: [r.dest], subject: d.subject, text: `${d.body}\n\n${d.url}`,
            html: `<div dir="rtl" style="font-family:Tahoma,Arial,sans-serif;font-size:17px;line-height:1.9;color:#17212b;max-width:520px;margin:auto;padding:24px"><p>${esc(d.body).replace(/\n/g, '<br>')}</p><p><a href="${esc(d.url)}" style="display:inline-block;background:#0f4c5c;color:#fff;padding:12px 24px;border-radius:12px;text-decoration:none">${esc(d.button)}</a></p><p style="color:#66727d;font-size:14px">${esc(env.SITE_NAME)}</p></div>` }) });
        ok = x.ok; if (!ok) console.log('mail', x.status);
      }
    } catch (e) { console.log('send', String(e)); }
    if (ok) await env.DB.prepare('DELETE FROM outbox WHERE id=?').bind(r.id).run();
  }
  await env.DB.prepare('DELETE FROM outbox WHERE at<?').bind(Date.now() - 3 * 864e5).run();
}
