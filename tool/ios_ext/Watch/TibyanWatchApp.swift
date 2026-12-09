import SwiftUI
import WatchConnectivity
import WatchKit

let demoW = ProcessInfo.processInfo.environment["DEMO"] == "1"
let demoPage = Int(ProcessInfo.processInfo.environment["PAGE"] ?? "") ?? 0
let wGold = Color(red: 0.82, green: 0.70, blue: 0.48)
let prayerNamesW = ["الفجر", "الشروق", "الظهر", "العصر", "المغرب", "العشاء", "الفجر"]

/// What the phone sends: the prayer times, the city, the reciter and whether he is playing.
/// What the watch sends back: play, pause, next, previous.
final class WatchLink: NSObject, ObservableObject, WCSessionDelegate {
  static let I = WatchLink()
  @Published var times: [Date] = []
  @Published var city = ""
  @Published var hijri = ""
  @Published var reciter = ""
  @Published var title = ""
  @Published var playing = false

  override init() {
    super.init()
    load(UserDefaults.standard.dictionary(forKey: "ctx") ?? [:])
    if demoW { fillDemo() }
    if WCSession.isSupported() {
      WCSession.default.delegate = self
      WCSession.default.activate()
    }
  }

  /// Store pictures only (started by the simulator with DEMO=1): sample times and a playing recitation.
  func fillDemo() {
    let day = Calendar.current.startOfDay(for: Date())
    let m = [312, 393, 738, 938, 1078, 1168, 312 + 1440]
    times = m.map { day.addingTimeInterval(Double($0) * 60) }
    reciter = "ماهر المعيقلي"
    title = "سورة الكهف"
    playing = true
  }

  func load(_ c: [String: Any]) {
    if let t = c["times"] as? [Double], t.count >= 7 { times = t.map { Date(timeIntervalSince1970: $0 / 1000) } }
    city = c["city"] as? String ?? city
    hijri = c["hijri"] as? String ?? hijri
    reciter = c["reciter"] as? String ?? reciter
    title = c["title"] as? String ?? title
    playing = c["playing"] as? Bool ?? playing
  }

  func session(_ s: WCSession, activationDidCompleteWith st: WCSessionActivationState, error: Error?) {
    let c = s.receivedApplicationContext
    if !c.isEmpty { DispatchQueue.main.async { self.take(c) } }
  }

  func session(_ s: WCSession, didReceiveApplicationContext c: [String: Any]) {
    DispatchQueue.main.async { self.take(c) }
  }

  func take(_ c: [String: Any]) {
    load(c)
    var keep = UserDefaults.standard.dictionary(forKey: "ctx") ?? [:]
    for (k, v) in c { keep[k] = v }
    UserDefaults.standard.set(keep, forKey: "ctx")
  }

  func send(_ cmd: String) {
    WKInterfaceDevice.current().play(.click)
    guard WCSession.default.activationState == .activated else { return }
    WCSession.default.sendMessage(["cmd": cmd], replyHandler: nil, errorHandler: nil)
    if cmd == "toggle" { playing.toggle() }
  }
}

func clockW(_ d: Date) -> String {
  let f = DateFormatter()
  f.locale = Locale(identifier: "en_US_POSIX")
  f.dateFormat = "h:mm"
  return f.string(from: d)
}

struct PrayerPage: View {
  @ObservedObject var l = WatchLink.I
  var body: some View {
    TimelineView(.periodic(from: .now, by: 30)) { ctx in
      if l.times.count < 7 {
        VStack(spacing: 8) {
          Image(systemName: "location.circle").font(.title2).foregroundColor(wGold)
          Text("افتح التطبيق على الآيفون ليصل وقت الصلاة").font(.footnote).multilineTextAlignment(.center)
        }
      } else {
        let n = l.times.indices.first { $0 != 1 && l.times[$0] > ctx.date } ?? 6
        ScrollView {
          VStack(spacing: 6) {
            Text("الصلاة القادمة").font(.caption2).foregroundColor(.secondary)
            Text(prayerNamesW[n]).font(.title2.bold())
            Text(l.times[n], style: .timer).font(.title3.monospacedDigit()).foregroundColor(wGold)
            Text(clockW(l.times[n])).font(.footnote).foregroundColor(.secondary)
            Divider()
            ForEach([0, 1, 2, 3, 4, 5], id: \.self) { i in
              HStack {
                Text(prayerNamesW[i]).font(.footnote.weight(i == n ? .bold : .regular))
                Spacer()
                Text(clockW(l.times[i])).font(.footnote.monospacedDigit().weight(i == n ? .bold : .regular))
              }
              .foregroundColor(i == n || (n == 6 && i == 0) ? wGold : .primary)
            }
            if !l.hijri.isEmpty { Text(l.hijri).font(.caption2).foregroundColor(.secondary).padding(.top, 4) }
            if !l.city.isEmpty { Text(l.city).font(.caption2).foregroundColor(.secondary) }
          }
        }
      }
    }
    .environment(\.layoutDirection, .rightToLeft)
  }
}

struct Dhikr: Identifiable {
  let id: Int
  let text: String
  let count: Int
}

let adhkar: [Dhikr] = [
  Dhikr(id: 0, text: "سبحان الله", count: 33),
  Dhikr(id: 1, text: "الحمد لله", count: 33),
  Dhikr(id: 2, text: "الله أكبر", count: 34),
  Dhikr(id: 3, text: "لا إله إلا الله وحده لا شريك له، له الملك وله الحمد وهو على كل شيء قدير", count: 10),
  Dhikr(id: 4, text: "سبحان الله وبحمده", count: 100),
  Dhikr(id: 5, text: "أستغفر الله وأتوب إليه", count: 100),
  Dhikr(id: 6, text: "اللهم صلِّ وسلِّم على نبينا محمد", count: 10),
  Dhikr(id: 7, text: "لا حول ولا قوة إلا بالله", count: 33),
]

struct Counter: View {
  let d: Dhikr
  @State private var n: Int
  init(d: Dhikr, start: Int = 0) { self.d = d; _n = State(initialValue: start) }
  var body: some View {
    VStack(spacing: 6) {
      Text(d.text).font(.footnote).multilineTextAlignment(.center).lineLimit(4).minimumScaleFactor(0.7)
      Button {
        if n < d.count {
          n += 1
          WKInterfaceDevice.current().play(n == d.count ? .success : .click)
        }
      } label: {
        ZStack {
          Circle().stroke(wGold.opacity(0.25), lineWidth: 6)
          Circle().trim(from: 0, to: CGFloat(n) / CGFloat(max(d.count, 1))).stroke(wGold, style: StrokeStyle(lineWidth: 6, lineCap: .round)).rotationEffect(.degrees(-90))
          VStack(spacing: 0) {
            Text("\(n)").font(.title.bold().monospacedDigit())
            Text("من \(d.count)").font(.caption2).foregroundColor(.secondary)
          }
        }
        .frame(width: 96, height: 96)
      }
      .buttonStyle(.plain)
      Button("من جديد") { n = 0 }.font(.caption2).buttonStyle(.borderless).foregroundColor(.secondary)
    }
    .environment(\.layoutDirection, .rightToLeft)
  }
}

struct AdhkarPage: View {
  var body: some View {
    List(adhkar) { d in
      NavigationLink(destination: Counter(d: d)) {
        HStack {
          Text(d.text).font(.footnote).lineLimit(2)
          Spacer()
          Text("\(d.count)").font(.caption2).foregroundColor(wGold)
        }
      }
    }
    .navigationTitle("الأذكار")
    .environment(\.layoutDirection, .rightToLeft)
  }
}

struct PlayerPage: View {
  @ObservedObject var l = WatchLink.I
  var body: some View {
    VStack(spacing: 8) {
      Text(l.title.isEmpty ? "التلاوة" : l.title).font(.footnote.bold()).lineLimit(2).multilineTextAlignment(.center)
      Text(l.reciter).font(.caption2).foregroundColor(.secondary).lineLimit(1)
      HStack(spacing: 14) {
        Button { l.send("next") } label: { Image(systemName: "backward.end.fill") }.buttonStyle(.plain)
        Button { l.send("toggle") } label: {
          Image(systemName: l.playing ? "pause.circle.fill" : "play.circle.fill").font(.system(size: 44)).foregroundColor(wGold)
        }.buttonStyle(.plain)
        Button { l.send("previous") } label: { Image(systemName: "forward.end.fill") }.buttonStyle(.plain)
      }
      Text("يتحكم في التلاوة على الآيفون").font(.system(size: 10)).foregroundColor(.secondary)
    }
  }
}

@main
struct TibyanWatchApp: App {
  @State private var page = demoW ? min(demoPage, 2) : 0
  var body: some Scene {
    WindowGroup {
      NavigationStack {
        if demoW && demoPage == 3 {
          Counter(d: adhkar[0], start: 21)
        } else {
          TabView(selection: $page) {
            PrayerPage().tag(0)
            AdhkarPage().tag(1)
            PlayerPage().tag(2)
          }
          .tabViewStyle(.verticalPage)
        }
      }
      .onAppear { _ = WatchLink.I }
    }
  }
}
