// العامل الذي يعمل كل دقيقة: يأتي بأجوبة الشيخ سلمان ويرسل البريد والإشعارات. لا عنوان له على الإنترنت.
import site from './index.js';
export default { scheduled: site.scheduled, fetch: () => new Response('', { status: 404 }) };
