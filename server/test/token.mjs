// رموز الدخول المزوّرة والمنتهية والتي لمشروع آخر تُرفض كلها، والصحيح يُقبل
import { verify } from '../src/auth.js';
const mk = () => crypto.subtle.generateKey({ name: 'RSASSA-PKCS1-v1_5', modulusLength: 2048, publicExponent: new Uint8Array([1, 0, 1]), hash: 'SHA-256' }, true, ['sign', 'verify']);
const good = await mk(), evil = await mk(), jwk = await crypto.subtle.exportKey('jwk', good.publicKey);
globalThis.fetch = async () => new Response(JSON.stringify({ keys: [{ ...jwk, kid: 'k1' }] }));
const b = x => Buffer.from(typeof x === 'string' ? x : JSON.stringify(x)).toString('base64url'), now = Math.floor(Date.now() / 1000), env = { FB_PROJECT: 'p1' };
const tok = async (c = {}, key = good, h = {}) => { const s = b({ alg: 'RS256', kid: 'k1', ...h }) + '.' + b({ iss: 'https://securetoken.google.com/p1', aud: 'p1', sub: 'u1', iat: now - 5, exp: now + 3000, email: 'A@b.co', email_verified: true, ...c }); return s + '.' + Buffer.from(await crypto.subtle.sign('RSASSA-PKCS1-v1_5', key.privateKey, Buffer.from(s))).toString('base64url'); };
const T = [['صحيح', (await verify(await tok(), env))?.email === 'a@b.co'], ['توقيع آخر', await verify(await tok({}, evil), env) === null], ['منتهٍ', await verify(await tok({ exp: now - 1 }), env) === null], ['مشروع آخر', await verify(await tok({ aud: 'p2' }), env) === null], ['بلا توقيع', await verify((await tok({}, good, { alg: 'none' })), env) === null], ['نص عشوائي', await verify('a.b.c', env) === null], ['رمز التجربة على الخادم الحقيقي', await verify('test:x@y.z', env) === null]];
for (const [n, ok] of T) console.log(ok ? '✓' : '✗', n); process.exit(T.every(x => x[1]) ? 0 : 1);
