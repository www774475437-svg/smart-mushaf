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

extension View {
  @ViewBuilder func cardBack() -> some View {
    if #available(iOSApplicationExtension 17.0, *) {
      self.containerBackground(for: .widget) { LinearGradient(colors: [cream1, cream2], startPoint: .topTrailing, endPoint: .bottomLeading) }
    } else {
      self.padding(12).background(LinearGradient(colors: [cream1, cream2], startPoint: .topTrailing, endPoint: .bottomLeading))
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

struct PrayerSmall: View {
  let e: PrayerEntry
  var body: some View {
    if e.times.count < 7 {
      Text("افتح التطبيق وحدّد موقعك").font(.system(size: 14, weight: .semibold)).multilineTextAlignment(.center).foregroundColor(ink)
    } else {
      let n = e.next
      VStack(alignment: .leading, spacing: 3) {
        HStack {
          Image(systemName: n == 0 || n == 6 ? "sunrise.fill" : (n >= 4 ? "moon.stars.fill" : "sun.max.fill")).foregroundColor(gold)
          Spacer()
          Text(e.hijri).font(.system(size: 10, weight: .semibold)).foregroundColor(brown).lineLimit(1)
        }
        Spacer(minLength: 2)
        Text(prayerNames[n]).font(.system(size: 22, weight: .heavy)).foregroundColor(ink)
        Text(clock(e.times[n])).font(.system(size: 15, weight: .bold)).foregroundColor(brown)
        Text(e.times[n], style: .timer).font(.system(size: 13, weight: .semibold).monospacedDigit()).foregroundColor(ink.opacity(0.7))
        Text(e.city).font(.system(size: 10)).foregroundColor(ink.opacity(0.5)).lineLimit(1)
      }
      .environment(\.layoutDirection, .rightToLeft)
    }
  }
}

struct PrayerWide: View {
  let e: PrayerEntry
  var body: some View {
    if e.times.count < 7 {
      Text("افتح التطبيق وحدّد موقعك").font(.system(size: 15, weight: .semibold)).foregroundColor(ink)
    } else {
      let n = e.next
      VStack(spacing: 8) {
        HStack {
          VStack(alignment: .leading, spacing: 1) {
            Text("الصلاة القادمة").font(.system(size: 11, weight: .semibold)).foregroundColor(ink.opacity(0.55))
            Text("\(prayerNames[n])  \(clock(e.times[n]))").font(.system(size: 19, weight: .heavy)).foregroundColor(ink)
          }
          Spacer()
          VStack(alignment: .trailing, spacing: 1) {
            Text("بعد").font(.system(size: 11, weight: .semibold)).foregroundColor(ink.opacity(0.55))
            Text(e.times[n], style: .timer).font(.system(size: 18, weight: .heavy).monospacedDigit()).foregroundColor(brown).multilineTextAlignment(.trailing)
          }
        }
        HStack(spacing: 4) {
          ForEach([0, 1, 2, 3, 4, 5], id: \.self) { i in
            let on = i == n || (n == 6 && i == 0)
            VStack(spacing: 2) {
              Text(prayerNames[i]).font(.system(size: 10, weight: .bold)).foregroundColor(on ? .white : ink.opacity(0.6))
              Text(clock(e.times[i])).font(.system(size: 12, weight: .heavy).monospacedDigit()).foregroundColor(on ? .white : ink)
            }
            .frame(maxWidth: .infinity).padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 10).fill(on ? brown : Color.white.opacity(0.65)))
          }
        }
        HStack {
          Image(systemName: "location.fill").font(.system(size: 9)).foregroundColor(ink.opacity(0.45))
          Text(e.city).font(.system(size: 10)).foregroundColor(ink.opacity(0.5)).lineLimit(1)
          Spacer()
          Text(e.hijri).font(.system(size: 10, weight: .semibold)).foregroundColor(brown).lineLimit(1)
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
      case .systemSmall: PrayerSmall(e: e).cardBack()
      case .systemMedium: PrayerWide(e: e).cardBack()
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
    completion(Timeline(entries: [CardEntry(date: Date())], policy: .after(Date().addingTimeInterval(3600))))
  }
}

struct KhatmaView: View {
  @Environment(\.widgetFamily) var family
  var body: some View {
    let done = Double(val("kh_done", "0")) ?? 0
    let total = Double(val("kh_total", "0")) ?? 0
    let has = total > 0
    let ring = ZStack {
      Circle().stroke(brown.opacity(0.15), lineWidth: 7)
      Circle().trim(from: 0, to: has ? done / total : 0).stroke(brown, style: StrokeStyle(lineWidth: 7, lineCap: .round)).rotationEffect(.degrees(-90))
      if has {
        Text("\(Int(done))/\(Int(total))").font(.system(size: 13, weight: .heavy)).foregroundColor(brown).minimumScaleFactor(0.6)
      } else {
        Image(systemName: "book.fill").foregroundColor(brown)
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
          Text(val("kh_name", "الختمة")).font(.system(size: 14, weight: .heavy)).foregroundColor(ink).lineLimit(1)
          Text(val("kh_m", "ابدأ ختمة من التطبيق")).font(.system(size: 11, weight: .semibold)).foregroundColor(brown).lineLimit(1).minimumScaleFactor(0.7)
          if !val("kh_s").isEmpty {
            Text(val("kh_s")).font(.system(size: 9.5)).foregroundColor(ink.opacity(0.55)).lineLimit(1).minimumScaleFactor(0.7)
          }
        }
        .environment(\.layoutDirection, .rightToLeft)
        .cardBack()
      }
    }
    .widgetURL(link(val("kh_u", "smartmushaf://open?to=kh")))
  }
}

struct KhatmaWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "KhatmaWidget", provider: CardProvider()) { _ in KhatmaView() }
      .configurationDisplayName("الختمة")
      .description("تقدّم ختمتك وورد اليوم")
      .supportedFamilies([.systemSmall, .accessoryCircular])
  }
}

struct AyahView: View {
  var body: some View {
    VStack(spacing: 6) {
      HStack {
        Image(systemName: "sun.max").foregroundColor(gold)
        Text("آية اليوم").font(.system(size: 12, weight: .heavy)).foregroundColor(ink)
        Spacer()
        Text(val("ay_s")).font(.system(size: 11, weight: .semibold)).foregroundColor(gold)
      }
      Text(val("ay_m", "افتح التطبيق")).font(.system(size: 16, weight: .medium)).foregroundColor(ink)
        .multilineTextAlignment(.center).lineLimit(4).minimumScaleFactor(0.6).frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    .environment(\.layoutDirection, .rightToLeft)
    .cardBack()
    .widgetURL(link(val("ay_u")))
  }
}

struct AyahWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "AyahWidget", provider: CardProvider()) { _ in AyahView() }
      .configurationDisplayName("آية اليوم")
      .description("آية كل يوم")
      .supportedFamilies([.systemMedium])
  }
}

struct ContinueView: View {
  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      Image(systemName: "book.pages.fill").font(.system(size: 22)).foregroundColor(brown)
      Spacer(minLength: 2)
      Text("أكمل القراءة").font(.system(size: 11, weight: .semibold)).foregroundColor(ink.opacity(0.55))
      Text(val("co_m", "المصحف")).font(.system(size: 17, weight: .heavy)).foregroundColor(ink).lineLimit(1).minimumScaleFactor(0.7)
      Text(val("co_s")).font(.system(size: 10)).foregroundColor(ink.opacity(0.55)).lineLimit(2)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .environment(\.layoutDirection, .rightToLeft)
    .cardBack()
    .widgetURL(link(val("co_u")))
  }
}

struct ContinueWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "ContinueWidget", provider: CardProvider()) { _ in ContinueView() }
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
  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      Text("الفواصل").font(.system(size: 12, weight: .heavy)).foregroundColor(ink)
      LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
        ForEach(0..<4, id: \.self) { i in
          Link(destination: link(val("fw\(i)_u", "smartmushaf://open?to=fw"))!) {
            HStack(spacing: 6) {
              Image(systemName: "bookmark.fill").foregroundColor(colors[i])
              Text(val("fw\(i)_m").isEmpty ? "—" : val("fw\(i)_m")).font(.system(size: 12, weight: .bold)).foregroundColor(ink).lineLimit(1).minimumScaleFactor(0.7)
              Spacer(minLength: 0)
            }
            .padding(.horizontal, 8).padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.7)))
          }
        }
      }
    }
    .environment(\.layoutDirection, .rightToLeft)
    .cardBack()
  }
}

struct MarksWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "FawasilWidget", provider: CardProvider()) { _ in MarksView() }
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
