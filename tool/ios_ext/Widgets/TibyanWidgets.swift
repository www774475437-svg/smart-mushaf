import SwiftUI
import WidgetKit

// What the app leaves for the widgets, in the shared group.
let kGroup = "group.com.abualathari.smartMushaf"
let shared = UserDefaults(suiteName: kGroup)
func val(_ k: String, _ d: String = "") -> String { shared?.string(forKey: k) ?? d }

let gold = Color(red: 0.66, green: 0.51, blue: 0.18)
let brown = Color(red: 0.54, green: 0.37, blue: 0.14)
let ink = Color(red: 0.12, green: 0.11, blue: 0.08)
let cream1 = Color(red: 1.0, green: 0.985, blue: 0.95)
let cream2 = Color(red: 0.96, green: 0.92, blue: 0.83)

let prayerNames = ["الفجر", "الشروق", "الظهر", "العصر", "المغرب", "العشاء", "الفجر"]

func link(_ s: String) -> URL? {
  // the app reads the address the widget opens; «homeWidget» lets it reach the app
  guard var c = URLComponents(string: s.isEmpty ? "smartmushaf://open" : s) else { return nil }
  var q = c.queryItems ?? []
  q.append(URLQueryItem(name: "homeWidget", value: "1"))
  c.queryItems = q
  return c.url
}

func rgb(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r, green: g, blue: b) }

// The face of every widget follows the sky of the hour, by the day's own prayer times: the deep
// blue of the night, the first light of dawn, the clear morning, the bright noon, the gold of the
// afternoon and the warm dusk after sunset. The writing turns light or dark with it.
struct Sky {
  let top: Color
  let bottom: Color
  let dark: Bool
  let accent: Color
  var fg: Color { dark ? Color.white : ink }
  var soft: Color { dark ? Color.white.opacity(0.66) : ink.opacity(0.56) }
  var tone: Color { dark ? accent : brown }
  var chip: Color { dark ? Color.white.opacity(0.11) : Color.white.opacity(0.62) }
  var onChip: Color { dark ? accent : brown }
  var onChipText: Color { dark ? ink : Color.white }
  var back: LinearGradient { LinearGradient(colors: [top, bottom], startPoint: .top, endPoint: .bottom) }
}

func dayTimes() -> [Date] {
  let parts = val("pr_times").split(separator: ",").compactMap { Double($0.trimmingCharacters(in: .whitespaces)) }
  return parts.count >= 7 ? parts.prefix(7).map { Date(timeIntervalSince1970: $0 / 1000) } : []
}

func sky(_ d: Date) -> Sky {
  let t = dayTimes()
  var phase = 0  // 0 night, 1 dawn, 2 morning, 3 noon, 4 afternoon, 5 dusk
  if t.count >= 7 && d < t[6] && d > t[0].addingTimeInterval(-86400) {
    if d < t[0] { phase = 0 } else if d < t[1] { phase = 1 } else if d < t[2] { phase = 2 } else if d < t[3] { phase = 3 } else if d < t[4] { phase = 4 } else if d < t[5] { phase = 5 } else { phase = 0 }
  } else {
    let h = Calendar.current.component(.hour, from: d)
    if h < 5 { phase = 0 } else if h < 7 { phase = 1 } else if h < 12 { phase = 2 } else if h < 15 { phase = 3 } else if h < 17 { phase = 4 } else if h < 19 { phase = 5 } else { phase = 0 }
  }
  switch phase {
  case 1: return Sky(top: rgb(0.15, 0.19, 0.36), bottom: rgb(0.74, 0.47, 0.42), dark: true, accent: rgb(0.99, 0.84, 0.58))
  case 2: return Sky(top: rgb(0.99, 0.975, 0.92), bottom: rgb(0.94, 0.88, 0.74), dark: false, accent: gold)
  case 3: return Sky(top: cream1, bottom: cream2, dark: false, accent: gold)
  case 4: return Sky(top: rgb(0.995, 0.94, 0.80), bottom: rgb(0.93, 0.77, 0.50), dark: false, accent: gold)
  case 5: return Sky(top: rgb(0.23, 0.16, 0.31), bottom: rgb(0.76, 0.40, 0.25), dark: true, accent: rgb(1.0, 0.84, 0.58))
  default: return Sky(top: rgb(0.08, 0.10, 0.19), bottom: rgb(0.03, 0.04, 0.08), dark: true, accent: rgb(0.86, 0.72, 0.42))
  }
}

extension View {
  @ViewBuilder func cardBack(_ k: Sky) -> some View {
    if #available(iOSApplicationExtension 17.0, *) {
      self.containerBackground(for: .widget) { k.back }
    } else {
      self.padding(12).background(k.back)
    }
  }
}

func clock(_ d: Date) -> String {
  let f = DateFormatter()
  f.locale = Locale(identifier: "en_US_POSIX")
  f.dateFormat = "h:mm"
  return f.string(from: d)
}

// ---------------- prayer times ----------------

struct PrayerEntry: TimelineEntry {
  let date: Date
  let times: [Date]  // fajr, sunrise, dhuhr, asr, maghrib, isha, next fajr
  let city: String
  let hijri: String
  var next: Int {
    for (i, t) in times.enumerated() where t > date && i != 1 { return i }
    return 6
  }
}

struct PrayerProvider: TimelineProvider {
  func read(at d: Date) -> PrayerEntry {
    let parts = val("pr_times").split(separator: ",").compactMap { Double($0.trimmingCharacters(in: .whitespaces)) }
    let t = parts.count >= 7 ? parts.prefix(7).map { Date(timeIntervalSince1970: $0 / 1000) } : []
    return PrayerEntry(date: d, times: t, city: val("pr_city"), hijri: val("pr_hijri"))
  }
  func placeholder(in context: Context) -> PrayerEntry { read(at: Date()) }
  func getSnapshot(in context: Context, completion: @escaping (PrayerEntry) -> Void) { completion(read(at: Date())) }
  func getTimeline(in context: Context, completion: @escaping (Timeline<PrayerEntry>) -> Void) {
    let now = Date()
    let first = read(at: now)
    var entries = [first]
    // a new face at each prayer, so the next one is always right
    for t in first.times where t > now { entries.append(read(at: t.addingTimeInterval(1))) }
    let end = first.times.last ?? now.addingTimeInterval(3600)
    completion(Timeline(entries: entries, policy: .after(max(end, now.addingTimeInterval(1800)))))
  }
}

func prayerSymbol(_ n: Int) -> String {
  switch n {
  case 0, 6: return "sunrise"
  case 2: return "sun.max"
  case 3: return "sun.min"
  case 4: return "sunset"
  default: return "moon"
  }
}

struct PrayerSmall: View {
  let e: PrayerEntry
  var body: some View {
    let k = sky(e.date)
    if e.times.count < 7 {
      Text("افتح التطبيق وحدّد موقعك").font(.system(size: 14, weight: .semibold)).multilineTextAlignment(.center).foregroundColor(k.fg)
    } else {
      let n = e.next
      VStack(alignment: .leading, spacing: 2) {
        HStack(alignment: .center) {
          Image(systemName: prayerSymbol(n)).font(.system(size: 17, weight: .medium)).foregroundColor(k.tone)
          Spacer()
          Text(e.hijri).font(.system(size: 10, weight: .semibold)).foregroundColor(k.soft).lineLimit(1).minimumScaleFactor(0.8)
        }
        Spacer(minLength: 2)
        Text(prayerNames[n]).font(.system(size: 23, weight: .bold)).foregroundColor(k.fg)
        Text(clock(e.times[n])).font(.system(size: 15, weight: .semibold).monospacedDigit()).foregroundColor(k.tone)
        Spacer(minLength: 2)
        Text("بعد").font(.system(size: 10, weight: .medium)).foregroundColor(k.soft)
        Text(e.times[n], style: .timer).font(.system(size: 17, weight: .semibold).monospacedDigit()).foregroundColor(k.fg)
      }
      .environment(\.layoutDirection, .rightToLeft)
    }
  }
}

struct PrayerWide: View {
  let e: PrayerEntry
  var body: some View {
    let k = sky(e.date)
    if e.times.count < 7 {
      Text("افتح التطبيق وحدّد موقعك").font(.system(size: 15, weight: .semibold)).foregroundColor(k.fg)
    } else {
      let n = e.next
      VStack(spacing: 9) {
        HStack(alignment: .bottom) {
          VStack(alignment: .leading, spacing: 1) {
            Text("الصلاة القادمة").font(.system(size: 11, weight: .medium)).foregroundColor(k.soft)
            HStack(alignment: .firstTextBaseline, spacing: 7) {
              Text(prayerNames[n]).font(.system(size: 22, weight: .bold)).foregroundColor(k.fg)
              Text(clock(e.times[n])).font(.system(size: 17, weight: .semibold).monospacedDigit()).foregroundColor(k.tone)
            }
          }
          Spacer()
          VStack(alignment: .trailing, spacing: 1) {
            Text("بعد").font(.system(size: 11, weight: .medium)).foregroundColor(k.soft)
            Text(e.times[n], style: .timer).font(.system(size: 20, weight: .semibold).monospacedDigit()).foregroundColor(k.fg).multilineTextAlignment(.trailing)
          }
        }
        HStack(spacing: 4) {
          ForEach([0, 1, 2, 3, 4, 5], id: \.self) { i in
            let on = i == n || (n == 6 && i == 0)
            VStack(spacing: 3) {
              Text(prayerNames[i]).font(.system(size: 10, weight: .semibold)).foregroundColor(on ? k.onChipText : k.soft).lineLimit(1).minimumScaleFactor(0.8)
              Text(clock(e.times[i])).font(.system(size: 12.5, weight: .bold).monospacedDigit()).foregroundColor(on ? k.onChipText : k.fg)
            }
            .frame(maxWidth: .infinity).padding(.vertical, 7)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(on ? k.onChip : k.chip))
          }
        }
        HStack(spacing: 4) {
          Image(systemName: "location.fill").font(.system(size: 8)).foregroundColor(k.soft)
          Text(e.city).font(.system(size: 10)).foregroundColor(k.soft).lineLimit(1)
          Spacer()
          Text(e.hijri).font(.system(size: 10, weight: .semibold)).foregroundColor(k.tone).lineLimit(1)
        }
      }
      .environment(\.layoutDirection, .rightToLeft)
    }
  }
}

struct PrayerLock: View {
  @Environment(\.widgetFamily) var family
  let e: PrayerEntry
  var body: some View {
    if e.times.count < 7 {
      Text("تبيان")
    } else {
      let n = e.next
      switch family {
      case .accessoryCircular:
        VStack(spacing: 0) {
          Text(prayerNames[n]).font(.system(size: 11, weight: .bold))
          Text(clock(e.times[n])).font(.system(size: 13, weight: .heavy))
        }
      case .accessoryInline:
        Text("\(prayerNames[n]) \(clock(e.times[n]))")
      default:
        VStack(alignment: .leading, spacing: 1) {
          Text("\(prayerNames[n]) بعد").font(.system(size: 13, weight: .bold))
          Text(e.times[n], style: .timer).font(.system(size: 17, weight: .heavy).monospacedDigit())
          Text(clock(e.times[n])).font(.system(size: 12)).opacity(0.8)
        }
      }
    }
  }
}

struct PrayerView: View {
  @Environment(\.widgetFamily) var family
  let e: PrayerEntry
  var body: some View {
    Group {
      switch family {
      case .systemSmall: PrayerSmall(e: e).cardBack(sky(e.date))
      case .systemMedium: PrayerWide(e: e).cardBack(sky(e.date))
      default:
        if #available(iOSApplicationExtension 17.0, *) {
          PrayerLock(e: e).containerBackground(for: .widget) { Color.clear }
        } else {
          PrayerLock(e: e)
        }
      }
    }
    .widgetURL(link("smartmushaf://open?to=pr"))
  }
}

struct PrayerWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "PrayerWidget", provider: PrayerProvider()) { e in PrayerView(e: e) }
      .configurationDisplayName("أوقات الصلاة")
      .description("الصلاة القادمة والوقت الباقي عليها")
      .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryCircular, .accessoryInline])
  }
}

// ---------------- the simple cards: khatma, ayah, continue, bookmarks ----------------

struct CardEntry: TimelineEntry { let date: Date }

struct CardProvider: TimelineProvider {
  func placeholder(in context: Context) -> CardEntry { CardEntry(date: Date()) }
  func getSnapshot(in context: Context, completion: @escaping (CardEntry) -> Void) { completion(CardEntry(date: Date())) }
  func getTimeline(in context: Context, completion: @escaping (Timeline<CardEntry>) -> Void) {
    let now = Date()
    var entries = [CardEntry(date: now)]
    // a new face at each prayer time, so the sky of the card turns with the day
    for t in dayTimes() where t > now && t < now.addingTimeInterval(3 * 3600) { entries.append(CardEntry(date: t.addingTimeInterval(1))) }
    completion(Timeline(entries: entries, policy: .after(now.addingTimeInterval(3600))))
  }
}

struct KhatmaView: View {
  @Environment(\.widgetFamily) var family
  let date: Date
  var body: some View {
    let k = sky(date)
    let done = Double(val("kh_done", "0")) ?? 0
    let total = Double(val("kh_total", "0")) ?? 0
    let has = total > 0
    let ring = ZStack {
      Circle().stroke(k.tone.opacity(0.18), lineWidth: 6)
      Circle().trim(from: 0, to: has ? done / total : 0).stroke(k.tone, style: StrokeStyle(lineWidth: 6, lineCap: .round)).rotationEffect(.degrees(-90))
      if has {
        Text("\(Int(done))/\(Int(total))").font(.system(size: 13, weight: .bold).monospacedDigit()).foregroundColor(k.fg).minimumScaleFactor(0.6)
      } else {
        Image(systemName: "book").foregroundColor(k.tone)
      }
    }
    Group {
      if family == .accessoryCircular {
        let g = Gauge(value: has ? done / total : 0) { Image(systemName: "book.fill") } currentValueLabel: { Text("\(Int(done))") }
          .gaugeStyle(.accessoryCircularCapacity)
        if #available(iOSApplicationExtension 17.0, *) { g.containerBackground(for: .widget) { Color.clear } } else { g }
      } else {
        VStack(spacing: 6) {
          ring.frame(width: 62, height: 62)
          Text(val("kh_name", "الختمة")).font(.system(size: 14, weight: .bold)).foregroundColor(k.fg).lineLimit(1)
          Text(val("kh_m", "ابدأ ختمة من التطبيق")).font(.system(size: 11, weight: .semibold)).foregroundColor(k.tone).lineLimit(1).minimumScaleFactor(0.7)
          if !val("kh_s").isEmpty {
            Text(val("kh_s")).font(.system(size: 9.5)).foregroundColor(k.soft).lineLimit(1).minimumScaleFactor(0.7)
          }
        }
        .environment(\.layoutDirection, .rightToLeft)
        .cardBack(k)
      }
    }
    .widgetURL(link(val("kh_u", "smartmushaf://open?to=kh")))
  }
}

struct KhatmaWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "KhatmaWidget", provider: CardProvider()) { e in KhatmaView(date: e.date) }
      .configurationDisplayName("الختمة")
      .description("تقدّم ختمتك وورد اليوم")
      .supportedFamilies([.systemSmall, .accessoryCircular])
  }
}

struct AyahView: View {
  let date: Date
  var body: some View {
    let k = sky(date)
    VStack(spacing: 6) {
      HStack {
        Text("آية اليوم").font(.system(size: 12, weight: .semibold)).foregroundColor(k.soft)
        Spacer()
        Text(val("ay_s")).font(.system(size: 11, weight: .semibold)).foregroundColor(k.tone)
      }
      Text(val("ay_m", "افتح التطبيق")).font(.system(size: 17, weight: .medium)).foregroundColor(k.fg)
        .multilineTextAlignment(.center).lineSpacing(3).lineLimit(4).minimumScaleFactor(0.6).frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    .environment(\.layoutDirection, .rightToLeft)
    .cardBack(k)
    .widgetURL(link(val("ay_u")))
  }
}

struct AyahWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "AyahWidget", provider: CardProvider()) { e in AyahView(date: e.date) }
      .configurationDisplayName("آية اليوم")
      .description("آية كل يوم")
      .supportedFamilies([.systemMedium])
  }
}

struct ContinueView: View {
  let date: Date
  var body: some View {
    let k = sky(date)
    VStack(alignment: .leading, spacing: 4) {
      Image(systemName: "book").font(.system(size: 21, weight: .medium)).foregroundColor(k.tone)
      Spacer(minLength: 2)
      Text("أكمل القراءة").font(.system(size: 11, weight: .medium)).foregroundColor(k.soft)
      Text(val("co_m", "المصحف")).font(.system(size: 18, weight: .bold)).foregroundColor(k.fg).lineLimit(1).minimumScaleFactor(0.7)
      Text(val("co_s")).font(.system(size: 10)).foregroundColor(k.soft).lineLimit(2)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .environment(\.layoutDirection, .rightToLeft)
    .cardBack(k)
    .widgetURL(link(val("co_u")))
  }
}

struct ContinueWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "ContinueWidget", provider: CardProvider()) { e in ContinueView(date: e.date) }
      .configurationDisplayName("أكمل القراءة")
      .description("يفتح المصحف على آخر صفحة قرأتها")
      .supportedFamilies([.systemSmall])
  }
}

struct MarksView: View {
  let colors: [Color] = [
    Color(red: 0.80, green: 0.25, blue: 0.22), Color(red: 0.90, green: 0.70, blue: 0.15),
    Color(red: 0.25, green: 0.60, blue: 0.35), Color(red: 0.22, green: 0.45, blue: 0.80),
  ]
  let date: Date
  var body: some View {
    let k = sky(date)
    VStack(alignment: .leading, spacing: 7) {
      Text("الفواصل").font(.system(size: 12, weight: .semibold)).foregroundColor(k.soft)
      LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
        ForEach(0..<4, id: \.self) { i in
          Link(destination: link(val("fw\(i)_u", "smartmushaf://open?to=fw"))!) {
            HStack(spacing: 6) {
              Image(systemName: "bookmark.fill").foregroundColor(colors[i])
              Text(val("fw\(i)_m").isEmpty ? "—" : val("fw\(i)_m")).font(.system(size: 12, weight: .semibold)).foregroundColor(k.fg).lineLimit(1).minimumScaleFactor(0.7)
              Spacer(minLength: 0)
            }
            .padding(.horizontal, 8).padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(k.chip))
          }
        }
      }
    }
    .environment(\.layoutDirection, .rightToLeft)
    .cardBack(k)
  }
}

struct MarksWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "FawasilWidget", provider: CardProvider()) { e in MarksView(date: e.date) }
      .configurationDisplayName("الفواصل")
      .description("علاماتك الملوّنة، والضغط يفتح صفحتها")
      .supportedFamilies([.systemMedium])
  }
}

@main
struct TibyanWidgets: WidgetBundle {
  var body: some Widget {
    PrayerWidget()
    KhatmaWidget()
    AyahWidget()
    ContinueWidget()
    MarksWidget()
  }
}
