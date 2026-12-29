// الملخص المقترح: جُمل منقولة من جواب الشيخ بنصها، لا تُكتب فيه كلمة من عندنا، ولا يُنشر حتى يعتمده الشيخ أو المشرف.
import { plain, tokens, stem } from './text.js';
const OPEN = /^(?:و?عليكم السلام|السلام عليكم|بسم الله|الحمد لله|و?الصلاه والسلام|اما بعد|و?بعد فان|و?جزاك|و?اياك|بارك الله|حياك|نسال الله|اسال الله|و?الله اعلم|و?بالله التوفيق|و?الله الموفق|هذا والله|و?الله المستعان|و?ولمزيد|و?للفائده|انظر|و?راجع)/;
const RULE = /(?<![\p{L}])(?:و|ف|ال|فال|وال)?(?:يجوز|تجوز|جايز|جاءز|حرام|محرم|يحرم|واجب|يجب|تجب|فرض|سنه|مستحب|يستحب|مكروه|يكره|مباح|لا حرج|لا باس|يلزم|تلزم|لا يلزم|تصح|يصح|صحيحه|باطل|تبطل|يبطل|لا شيء عليه|عليه القضاء|كفاره|ينبغي|يشرع|مشروع|بدعه|شرك|لا يحل|يحل|لا يخرج|يخرجه|فيه سعه|احق|افضل|فلا يوخذ)(?![\p{L}])/u;
const BEST = /^(?:و|ف)?(?:الخلاصه|خلاصه|الحاصل|حاصل|الراجح|الصحيح|الصواب|الاظهر|الجواب|فالجواب|بالجمله|وعليه|فعلي هذا|وعلي هذا)/;
// ما بعد هذه الكلمات قيد أو استثناء، فلا يُنقل الحكم دونه
const LIMIT = /^(?:لكن|ولكن|الا |الا$|بشرط|وبشرط|اما اذا|واما اذا|اما ان|واما ان|فاما|واما|اما|فان |وان |فاذا|واذا|ما لم|غير ان|ويستثني|يستثني|وهذا اذا|هذا اذا|بل )/;
// جملة تبدأ بضمير أو إشارة لا تُفهم وحدها
const HANGS = /^(?:(?:و|ف)(?:له|لها|لهم|هو|هي|هم|هذا|هذه|ذلك|كذلك|منه|منها|فيه|فيها|لا|يلزم|ينفق|يجوز|يجب)|هو|هي|وهو|فهو|كذلك|ذلك|هذا|هذه|ثم|منها|ومنها|لان|ولان|فانه|وانه|لانه)(?![\p{L}])/u;
const cites = t => /[﴿{«"]/.test(t) || /^(?:و|ف)?(?:قال|روي|وروي|لقوله|لقول|كما قال|لحديث|عن )/.test(plain(t).trim());

export function sentences(s) {
  const out = [];
  for (const line of String(s || '').replace(/\r/g, '').split(/\n+/)) for (const m of line.trim().matchAll(/[^.؟!]+(?:[.؟!]+(?=\s|$)|$)|[^.؟!]+[.؟!]+/g)) { const t = m[0].replace(/\*/g, '').replace(/^[\s\-•🔹▪️#]+/u, '').replace(/^(?:ال|ف)?جواب\s*[:：]\s*/, '').trim(); if (/[\p{L}]/u.test(t)) out.push(t); }
  return out;
}
/** نص الملخص، أو '' إن لم يصلح الجواب لذلك: قصير، أو أوله لا يفي وحده بالحكم. */
export function suggest(question, answer, max = 420) {
  const all = sentences(answer), body = all.join(' '); if (body.length < 260) return '';
  // جواب طويل بلا خلاصة من الشيخ، أو سؤال فيه مسائل كثيرة: لا تكفي منه جملة
  const sums = all.some(t => /^(?:و|ف)?(?:ال)?(?:خلاصه|حاصل|راجح|وعليه)/.test(plain(t).trim()) || /^وعليه/.test(plain(t).trim()));
  if (!sums && (body.length > 2400 || (String(question).match(/[؟?]/g) || []).length > 3)) return '';
  const ask = new Set(tokens(question).map(stem).filter(w => w.length > 2));
  const mark = all.map((t, i) => {
    const p = plain(t).trim(); if (OPEN.test(p) || cites(t) || /[؟?]$/.test(t) || t.length < 18 || t.length > max || /[:：]$/.test(t) || LIMIT.test(p) || HANGS.test(p)) return -1;
    return (BEST.test(p) ? 6 : 0) + (RULE.test(p) ? 4 : 0) + Math.min(3, tokens(t).map(stem).filter(w => ask.has(w)).length) + (i < 4 ? 1.5 : 0) + (i > all.length - 4 ? .5 : 0);
  });
  const best = mark.indexOf(Math.max(...mark)); if (best < 0 || mark[best] < 4) return '';
  const pick = [all[best]];
  for (let i = best + 1; i < all.length && LIMIT.test(plain(all[i]).trim()); i++) pick.push(all[i]);
  const s = pick.join(' '); return s.length > max + 260 || s.length > body.length * .7 ? '' : s;
}
