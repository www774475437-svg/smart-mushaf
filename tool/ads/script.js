// يقرأ أرقام الإعلان فقط ويرسلها إلى خانة المطوّر في تبيان القرآن. لا يغيّر شيئًا في الإعلان.
var KEY = 'ضع كلمة السر هنا';
var URL = 'https://tibyan-ads.www774475437.workers.dev/';

function main() {
  var by = {};
  var it = AdsApp.search("SELECT campaign.id, campaign.name, campaign.status, campaign.primary_status, campaign.primary_status_reasons, campaign.end_date, campaign_budget.amount_micros FROM campaign WHERE campaign.status != 'REMOVED'");
  while (it.hasNext()) {
    var r = it.next(), c = r.campaign;
    by[c.id] = { name: c.name, status: c.status, state: c.primaryStatus || '', why: c.primaryStatusReasons || [], end: c.endDate || '', budget: Number((r.campaignBudget || {}).amountMicros || 0) / 1e6, days: [] };
  }
  var tz = AdsApp.currentAccount().getTimeZone();
  var day = function (n) { return Utilities.formatDate(new Date(Date.now() - n * 864e5), tz, 'yyyy-MM-dd'); };
  var q = AdsApp.search("SELECT campaign.id, segments.date, metrics.impressions, metrics.clicks, metrics.biddable_app_install_conversions, metrics.cost_micros FROM campaign WHERE campaign.status != 'REMOVED' AND segments.date BETWEEN '" + day(59) + "' AND '" + day(0) + "' ORDER BY segments.date");
  while (q.hasNext()) {
    var x = q.next(), m = x.metrics;
    if (by[x.campaign.id]) by[x.campaign.id].days.push({ d: x.segments.date, v: Number(m.impressions || 0), c: Number(m.clicks || 0), i: Number(m.biddableAppInstallConversions || 0), m: Number(m.costMicros || 0) / 1e6 });
  }
  var list = Object.keys(by).map(function (k) { return by[k]; });
  var a = UrlFetchApp.fetch(URL, { method: 'post', contentType: 'application/json', headers: { 'x-key': KEY }, payload: JSON.stringify({ list: list }), muteHttpExceptions: true });
  Logger.log(a.getResponseCode() === 200 ? 'وصلت الأرقام' : 'لم تصل: ' + a.getResponseCode());
}
