export const esc = s => String(s ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));

const MARKS = /[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640\u200B-\u200F\u202A-\u202E\u2066-\u2069\uFEFF]/g;
export const plain = s => String(s ?? '').replace(MARKS, '')
  .replace(/[٠-٩]/g, d => d.charCodeAt(0) - 1632).replace(/[أإآٱ]/g, 'ا').replace(/ى/g, 'ي').replace(/ة/g, 'ه').replace(/ؤ/g, 'و').replace(/ئ/g, 'ي')
  .toLowerCase();

const STOP = new Set(plain(`السلام عليكم ورحمة الله وبركاته شيخنا الشيخ شيخ فضيلة حفظكم حفظه وفقكم وبارك فيكم جزاكم خيرا احسن اليكم سؤالي سؤال هل ما ماذا كيف متى اين لماذا من في على عن الى إلى او أو ثم لا لم لن قد كان كانت يكون هذا هذه ذلك التي الذي الذين وهو وهي هو هي انا أنا نحن انت مع كل اذا إذا ان أن إن بعد قبل عند حكم يجوز وما ولا يا بين غير اي أي لي له لها به بها فيه منه عليه حيث فهل علما بان الجواب بسم الرحمن الرحيم`).split(/\s+/));

/** تقريب الكلمة إلى أصلها: «والصلاة» و«صلاتي» تلتقيان في البحث. */
export function stem(w) {
  if (/^\d+$/.test(w)) return w;
  let s = w;
  for (const p of ['وبال', 'وال', 'بال', 'فال', 'كال', 'ولل', 'لل', 'ال']) if (s.startsWith(p) && s.length - p.length >= 3) { s = s.slice(p.length); break; }
  if (s === w && s.length >= 5 && /^[وف]/.test(s)) s = s.slice(1);
  for (const x of ['اتهم', 'يه', 'هما', 'كما', 'هم', 'هن', 'ها', 'نا', 'كم', 'ات', 'ون', 'ين', 'ان', 'تي', 'ته', 'ه', 'ي']) if (s.endsWith(x) && s.length - x.length >= 3) { s = s.slice(0, -x.length); break; }
  return s;
}
export const tokens = s => plain(s).split(/[^\p{L}\p{N}]+/u).filter(Boolean);
export const indexText = s => tokens(s).map(stem).join(' ');
/** [any]: يكفي بعض الكلمات (للأجوبة المشابهة)، وإلا فكلها. */
export function ftsQuery(s, any = false) {
  const t = [...new Set(tokens(s).filter(w => w.length > 1 && !STOP.has(w)).map(stem))].filter(w => w.length > 1).slice(0, any ? 24 : 8);
  return t.map(w => `"${w}"${any ? '' : '*'}`).join(any ? ' OR ' : ' AND ');
}

const GREET = /^[\s.،,:؛!\-*•🔹▪️#]*(?:خيرا?(?=[\s.،])|وبارك فيك(?:م)?|و?(?:إني |اني )?(?:أحبك|احبك) في الله(?: حبا شديدا)?|و?الله (?:إني |اني )?(?:أحبك|احبك) في الله(?: حبا شديدا)?|و?جزاك(?:م)? الله (?:عنا )?خير(?:ا| الجزاء)?|لو ?سمحت(?:م)?|ياشيخ(?:نا)?(?: سلمان)?|بسم الله الرحمن الرحيم|(?:و?عليكم )?السلام عليكم(?: و\s*رحمة? ?الله)?(?: ?(?:تعالى|تعالي))?(?: و\s*بركاته)?|ورحمة الله وبركاته|(?:يا )?(?:فضيلة )?(?:الشيخ|شيخنا|شيخ)(?: (?:الفاضل|الكريم|العزيز|المبارك|سلمان))*|(?:حفظكم|حفظك|وفقكم|وفقك|بارك|أحسن|احسن|جزاكم|جزاك) الله(?: (?:فيكم|فيك|إليكم|اليكم|إليك|اليك|خيرا|خيرًا|خيراً))?(?: (?:يا ?شيخ(?:نا)?(?: سلمان)?))?|و?(?:بارك|نفع) (?:الله )?(?:فيك|فيكم|بك|بكم)|سؤال(?:ي)?\s*[:/]|أما بعد|اما بعد)/;
const loose = s => s.replace(MARKS, '').replace(/رحمه الله/g, 'رحمة الله');
/** عنوان مختصر من نص السؤال: يُترك السلام والدعاء، ويؤخذ أول الكلام المفيد. */
export function autoTitle(q, max = 78) {
  let s = loose(String(q ?? '')).replace(/\s+/g, ' ').trim();
  for (let i = 0; i < 20; i++) { const n = s.replace(GREET, '').replace(/^[\s.،,:؛!؟\-*•🔹▪️️#]+/, ''); if (n === s) break; s = n; }
  if (!s) s = loose(String(q ?? '')).replace(/\s+/g, ' ').trim();
  const mark = s.search(/[؟?]/);
  if (mark > 8 && mark < max) return s.slice(0, mark).trim() + '؟';
  if (s.length <= max) return s;
  const cut = s.slice(0, max); return cut.slice(0, cut.lastIndexOf(' ')) + '…';
}
export const weakTitle = (t, q) => !t || /^\s*#/.test(t) || GREET.test(loose(t).trim()) || loose(q || '').replace(/\s+/g, ' ').startsWith(loose(t).replace(/\s+/g, ' ').replace(/…$/, '')) && t.length > 40;

/** أرقام الفتاوى المذكورة في الجواب: «الفتوى رقم 1024»، «الفتاوى: 1024، 1031». */
export function refNumbers(s) {
  const out = new Set(), t = plain(s);
  for (const m of t.matchAll(/(?:فتوي|الفتوي|فتاوي|الفتاوي|جواب|الجواب|الاجوبه|اجوبه|السوال)\s*(?:ذات\s*)?(?:رقم|الارقام|ارقام)?\s*[:#(]*\s*((?:\d{4,7}(?:\s*[،,و\-]\s*)?)+)/g)) for (const n of m[1].match(/\d{4,7}/g)) out.add(+n);
  for (const m of t.matchAll(/#(\d{4,7})/g)) out.add(+m[1]);
  return [...out].slice(0, 30);
}

const NAMES = 'الإمام أحمد|أحمد بن حنبل|البخاري|رواه مسلم|الترمذي|النسائي|أبو داود|أبي داود|ابن ماجه|ابن ماجة|الدارقطني|البيهقي|الطبراني|ابن خزيمة|ابن حبان|شيخ الإسلام ابن تيمية|ابن تيمية|ابن القيم|ابن كثير|ابن قدامة|ابن حجر|ابن رجب|ابن عبد البر|النووي|الشافعي|أبو حنيفة|القرطبي|الشوكاني|الصنعاني|ابن باز|ابن عثيمين|العثيمين|الألباني|الوادعي|الفوزان|الحجوري';
const NAME_RE = new RegExp(`(?<![\\p{L}\\p{M}])((?:و|ل|ك|ف)?)(${NAMES})(?![\\p{L}\\p{M}])`, 'gu');
/** نص الجواب صفحةً: الآيات والأحاديث وأسماء العلماء بألوانها، والأرقام المحال إليها روابط. */
export function rich(s, refs = new Set(), base = '/f/') {
  const line = l => {
    let h = esc(l);
    h = h.replace(/(https?:\/\/[^\s<]+[^\s<.,،؛)])/g, '\u0001$1\u0002');
    h = h.replace(/(﴿[^﴾]{1,900}﴾)/g, '<span class="aya">$1</span>').replace(/(\{[^}]{3,900}\})/g, '<span class="aya">$1</span>');
    h = h.replace(/(«[^»]{3,900}»)/g, '<span class="hd">$1</span>').replace(/(&quot;(?:(?!&quot;).){8,900}&quot;)/g, '<span class="hd">$1</span>');
    h = h.replace(NAME_RE, '$1<span class="nm">$2</span>');
    h = h.replace(/\*([^*\n]{2,200})\*/g, '<b>$1</b>');
    h = h.replace(/(?<![\d\p{L}/&#;])#?(\d{4,7})(?![\d])/gu, (m, n) => refs.has(+n) ? `<a class="ref" href="${base}${n}">${n}</a>` : m);
    return h.replace(/\u0001([^\u0002]+)\u0002/g, (m, u) => { const c = u.replace(/<[^>]+>/g, ''); return `<a href="${c}" rel="nofollow noopener" target="_blank" dir="ltr">${c.length > 48 ? c.slice(0, 46) + '…' : c}</a>`; });
  };
  return String(s ?? '').replace(/\r/g, '').split(/\n+/).map(x => x.trim()).filter(Boolean)
    .map(l => l.length < 64 && /[:：]$/.test(l) || /^#{1,3} /.test(l) ? `<h3>${line(l.replace(/^#+ /, ''))}</h3>` : `<p>${line(l)}</p>`).join('');
}

const H = new Intl.DateTimeFormat('ar-u-ca-islamic-umalqura-nu-latn', { timeZone: 'Asia/Riyadh', day: 'numeric', month: 'long', year: 'numeric' });
const W = new Intl.DateTimeFormat('ar', { timeZone: 'Asia/Riyadh', weekday: 'long' });
const G = new Intl.DateTimeFormat('en-GB', { timeZone: 'Asia/Riyadh', day: 'numeric', month: 'numeric', year: 'numeric' });
export function dates(ms) {
  if (!ms) return { h: '', g: '', long: '' };
  const d = new Date(ms), h = H.format(d).replace(/\s*هـ\s*/, '').replace(/[\u200e\u200f]/g, '') + ' هـ', g = G.format(d).split('/').join('/') + ' م';
  return { h, g, long: `${W.format(d)} ${h} الموافق ${g}` };
}
export function ago(ms, now = Date.now()) {
  const m = Math.round((now - ms) / 60000);
  if (m < 2) return 'الآن'; if (m < 60) return `قبل ${m} دقيقة`;
  const h = Math.round(m / 60); if (h < 24) return h === 1 ? 'قبل ساعة' : h === 2 ? 'قبل ساعتين' : `قبل ${h} ${h < 11 ? 'ساعات' : 'ساعة'}`;
  const d = Math.round(h / 24); if (d < 30) return d === 1 ? 'أمس' : d === 2 ? 'قبل يومين' : `قبل ${d} ${d < 11 ? 'أيام' : 'يومًا'}`;
  return dates(ms).h;
}
export const count = (n, one, two, few, many) => n === 0 ? `لا ${few}` : n === 1 ? one : n === 2 ? two : `${n} ${n % 100 >= 3 && n % 100 <= 10 ? few : many}`;
export const fatwas = n => count(n, 'فتوى واحدة', 'فتويان', 'فتاوى', 'فتوى');
