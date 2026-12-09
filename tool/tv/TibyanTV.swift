// تبيان القرآن على Apple TV: استماع إلى القرآن بأصوات كبار القرّاء، سورة بعد سورة.
import SwiftUI
import AVFoundation
import MediaPlayer

let kSurahs: [String] = ["الفاتحة", "البقرة", "آل عمران", "النساء", "المائدة", "الأنعام", "الأعراف", "الأنفال", "التوبة", "يونس", "هود", "يوسف", "الرعد", "إبراهيم", "الحجر", "النحل", "الإسراء", "الكهف", "مريم", "طه", "الأنبياء", "الحج", "المؤمنون", "النور", "الفرقان", "الشعراء", "النمل", "القصص", "العنكبوت", "الروم", "لقمان", "السجدة", "الأحزاب", "سبأ", "فاطر", "يس", "الصافات", "ص", "الزمر", "غافر", "فصلت", "الشورى", "الزخرف", "الدخان", "الجاثية", "الأحقاف", "محمد", "الفتح", "الحجرات", "ق", "الذاريات", "الطور", "النجم", "القمر", "الرحمن", "الواقعة", "الحديد", "المجادلة", "الحشر", "الممتحنة", "الصف", "الجمعة", "المنافقون", "التغابن", "الطلاق", "التحريم", "الملك", "القلم", "الحاقة", "المعارج", "نوح", "الجن", "المزمل", "المدثر", "القيامة", "الإنسان", "المرسلات", "النبأ", "النازعات", "عبس", "التكوير", "الانفطار", "المطففين", "الانشقاق", "البروج", "الطارق", "الأعلى", "الغاشية", "الفجر", "البلد", "الشمس", "الليل", "الضحى", "الشرح", "التين", "العلق", "القدر", "البينة", "الزلزلة", "العاديات", "القارعة", "التكاثر", "العصر", "الهمزة", "الفيل", "قريش", "الماعون", "الكوثر", "الكافرون", "النصر", "المسد", "الإخلاص", "الفلق", "الناس"]

struct Reciter: Identifiable, Hashable {
  let id: String
  let name: String
  let style: String
  let base: String
  func url(_ s: Int) -> URL { URL(string: base + String(format: "%03d.mp3", s))! }
}

let kReciters: [Reciter] = [
  Reciter(id: "maher", name: "ماهر المعيقلي", style: "مجوّد", base: "https://cdn.mp3quran.net/audio/maher-muaiqly/r3/"),
  Reciter(id: "yasser", name: "ياسر الدوسري", style: "مرتّل", base: "https://server11.mp3quran.net/yasser/"),
  Reciter(id: "fares", name: "فارس عباد", style: "مرتّل", base: "https://server8.mp3quran.net/frs_a/"),
  Reciter(id: "sudais", name: "عبدالرحمن السديس", style: "مرتّل", base: "https://server11.mp3quran.net/sds/"),
  Reciter(id: "shuraim", name: "سعود الشريم", style: "مرتّل", base: "https://server7.mp3quran.net/shur/"),
  Reciter(id: "husary", name: "محمود خليل الحصري", style: "مرتّل", base: "https://cdn.mp3quran.net/audio/mahmoud-husary/r1/"),
  Reciter(id: "minshawi", name: "محمد صديق المنشاوي", style: "مرتّل", base: "https://cdn.mp3quran.net/audio/muhammad-minshawi/r1/"),
  Reciter(id: "abdulbasit", name: "عبدالباسط عبدالصمد", style: "مرتّل", base: "https://cdn.mp3quran.net/audio/abdulbasit-abdulsamad/r3/"),
]

extension Color {
  static let ink = Color(red: 0.07, green: 0.06, blue: 0.05)
  static let card = Color(red: 0.13, green: 0.11, blue: 0.09)
  static let gold = Color(red: 0.84, green: 0.67, blue: 0.36)
  static let cream = Color(red: 0.96, green: 0.92, blue: 0.84)
}

final class Player: ObservableObject {
  static let shared = Player()
  @Published var reciter: Reciter? = nil
  @Published var surah: Int = 0
  @Published var playing = false
  @Published var progress: Double = 0
  @Published var elapsed: Double = 0
  @Published var duration: Double = 0
  private let p = AVPlayer()
  private var tick: Any?
  private var end: NSObjectProtocol?

  init() {
    try? AVAudioSession.sharedInstance().setCategory(.playback)
    tick = p.addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.5, preferredTimescale: 10), queue: .main) { [weak self] t in
      guard let s = self, let d = s.p.currentItem?.duration.seconds, d.isFinite, d > 0 else { return }
      s.elapsed = t.seconds; s.duration = d; s.progress = t.seconds / d
      s.nowPlaying()
    }
    let c = MPRemoteCommandCenter.shared()
    c.playCommand.addTarget { [weak self] _ in self?.resume(); return .success }
    c.pauseCommand.addTarget { [weak self] _ in self?.pause(); return .success }
    c.togglePlayPauseCommand.addTarget { [weak self] _ in self?.toggle(); return .success }
    c.nextTrackCommand.addTarget { [weak self] _ in self?.next(); return .success }
    c.previousTrackCommand.addTarget { [weak self] _ in self?.previous(); return .success }
  }

  func play(_ r: Reciter, _ s: Int) {
    reciter = r; surah = s
    try? AVAudioSession.sharedInstance().setActive(true)
    let item = AVPlayerItem(url: r.url(s))
    if let e = end { NotificationCenter.default.removeObserver(e) }
    end = NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main) { [weak self] _ in self?.next() }
    p.replaceCurrentItem(with: item)
    p.play(); playing = true; progress = 0; elapsed = 0
    UserDefaults.standard.set(r.id, forKey: "lastReciter")
    UserDefaults.standard.set(s, forKey: "lastSurah")
    nowPlaying()
  }
  func toggle() { playing ? pause() : resume() }
  func pause() { p.pause(); playing = false; nowPlaying() }
  func resume() { if p.currentItem == nil, let r = reciter { play(r, max(surah, 1)) } else { p.play(); playing = true; nowPlaying() } }
  func next() { if let r = reciter, surah < 114 { play(r, surah + 1) } }
  func previous() { if let r = reciter, surah > 1 { play(r, surah - 1) } }

  private func nowPlaying() {
    guard let r = reciter, surah > 0 else { return }
    MPNowPlayingInfoCenter.default().nowPlayingInfo = [
      MPMediaItemPropertyTitle: "سورة " + kSurahs[surah - 1],
      MPMediaItemPropertyArtist: r.name,
      MPMediaItemPropertyAlbumTitle: "تبيان القرآن",
      MPMediaItemPropertyPlaybackDuration: duration,
      MPNowPlayingInfoPropertyElapsedPlaybackTime: elapsed,
      MPNowPlayingInfoPropertyPlaybackRate: playing ? 1.0 : 0.0,
    ]
  }
}

func clock(_ t: Double) -> String {
  guard t.isFinite, t >= 0 else { return "0:00" }
  let s = Int(t); return s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60) : String(format: "%d:%02d", s / 60, s % 60)
}

@main
struct TibyanTVApp: App {
  var body: some Scene {
    WindowGroup {
      Home().environment(\.layoutDirection, .rightToLeft).preferredColorScheme(.dark)
    }
  }
}

struct Home: View {
  @ObservedObject var pl = Player.shared
  @State private var path: [Reciter] = []
  var body: some View {
    NavigationStack(path: $path) {
      ScrollView {
        VStack(alignment: .leading, spacing: 46) {
          HStack(spacing: 28) {
            Image("Mark").resizable().frame(width: 110, height: 110).clipShape(RoundedRectangle(cornerRadius: 26))
            VStack(alignment: .leading, spacing: 8) {
              Text("تبيان القرآن").font(.system(size: 64, weight: .bold)).foregroundColor(.cream)
              Text("استمع إلى القرآن الكريم بأصوات كبار القرّاء").font(.system(size: 30)).foregroundColor(.gold)
            }
          }
          if let r = pl.reciter, pl.surah > 0 {
            NavigationLink(value: r) { NowCard() }.buttonStyle(.card)
          } else if let id = UserDefaults.standard.string(forKey: "lastReciter"), let r = kReciters.first(where: { $0.id == id }) {
            Button { pl.play(r, max(UserDefaults.standard.integer(forKey: "lastSurah"), 1)) } label: { ResumeCard(r: r) }.buttonStyle(.card)
          }
          Text("القرّاء").font(.system(size: 38, weight: .semibold)).foregroundColor(.cream)
          LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 40), count: 4), spacing: 40) {
            ForEach(kReciters) { r in
              NavigationLink(value: r) { ReciterTile(r: r) }.buttonStyle(.card)
            }
          }
        }
        .padding(.horizontal, 90).padding(.vertical, 60)
      }
      .background(LinearGradient(colors: [Color(red: 0.12, green: 0.09, blue: 0.06), .ink], startPoint: .top, endPoint: .bottom).ignoresSafeArea())
      .navigationDestination(for: Reciter.self) { SurahList(r: $0) }
    }
    .onAppear {
      // store pictures only: the simulator starts it with DEMO=1 to open a reciter's surahs
      if ProcessInfo.processInfo.environment["DEMO"] == "1" || UserDefaults.standard.integer(forKey: "demo") == 1 {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { path = [kReciters[0]] }
      }
    }
  }
}

struct ReciterTile: View {
  let r: Reciter
  var body: some View {
    VStack(spacing: 18) {
      ZStack {
        Circle().fill(LinearGradient(colors: [.gold, Color(red: 0.55, green: 0.40, blue: 0.18)], startPoint: .topLeading, endPoint: .bottomTrailing))
        Text(String(r.name.prefix(1))).font(.system(size: 64, weight: .bold)).foregroundColor(.ink)
      }.frame(width: 130, height: 130)
      Text(r.name).font(.system(size: 30, weight: .semibold)).foregroundColor(.cream).lineLimit(1).minimumScaleFactor(0.7)
      Text(r.style).font(.system(size: 24)).foregroundColor(.gold)
    }
    .frame(maxWidth: .infinity).padding(.vertical, 34).background(Color.card)
  }
}

struct ResumeCard: View {
  let r: Reciter
  var body: some View {
    HStack(spacing: 30) {
      Image(systemName: "play.fill").font(.system(size: 46)).foregroundColor(.ink).frame(width: 110, height: 110).background(Circle().fill(Color.gold))
      VStack(alignment: .leading, spacing: 8) {
        Text("أكمل الاستماع").font(.system(size: 26)).foregroundColor(.gold)
        Text("سورة " + kSurahs[max(UserDefaults.standard.integer(forKey: "lastSurah"), 1) - 1] + " · " + r.name).font(.system(size: 38, weight: .semibold)).foregroundColor(.cream)
      }
      Spacer()
    }.padding(36).background(Color.card)
  }
}

struct NowCard: View {
  @ObservedObject var pl = Player.shared
  var body: some View {
    HStack(spacing: 30) {
      Image(systemName: pl.playing ? "waveform" : "pause.fill").font(.system(size: 46)).foregroundColor(.ink).frame(width: 110, height: 110).background(Circle().fill(Color.gold))
      VStack(alignment: .leading, spacing: 10) {
        Text("يُتلى الآن").font(.system(size: 26)).foregroundColor(.gold)
        Text("سورة " + kSurahs[pl.surah - 1] + " · " + (pl.reciter?.name ?? "")).font(.system(size: 38, weight: .semibold)).foregroundColor(.cream)
        ProgressView(value: pl.progress).tint(.gold).frame(maxWidth: 700)
      }
      Spacer()
    }.padding(36).background(Color.card)
  }
}

struct SurahList: View {
  let r: Reciter
  @ObservedObject var pl = Player.shared
  var body: some View {
    HStack(alignment: .top, spacing: 60) {
      VStack(alignment: .leading, spacing: 26) {
        ZStack {
          Circle().fill(LinearGradient(colors: [.gold, Color(red: 0.55, green: 0.40, blue: 0.18)], startPoint: .topLeading, endPoint: .bottomTrailing))
          Text(String(r.name.prefix(1))).font(.system(size: 110, weight: .bold)).foregroundColor(.ink)
        }.frame(width: 240, height: 240)
        Text(r.name).font(.system(size: 50, weight: .bold)).foregroundColor(.cream)
        Text(r.style).font(.system(size: 30)).foregroundColor(.gold)
        if pl.reciter == r, pl.surah > 0 {
          VStack(alignment: .leading, spacing: 14) {
            Text("سورة " + kSurahs[pl.surah - 1]).font(.system(size: 40, weight: .semibold)).foregroundColor(.cream)
            ProgressView(value: pl.progress).tint(.gold)
            HStack { Text(clock(pl.elapsed)); Spacer(); Text(clock(pl.duration)) }.font(.system(size: 24)).foregroundColor(.gold)
            HStack(spacing: 30) {
              Button { pl.previous() } label: { Image(systemName: "forward.end.fill") }
              Button { pl.toggle() } label: { Image(systemName: pl.playing ? "pause.fill" : "play.fill") }
              Button { pl.next() } label: { Image(systemName: "backward.end.fill") }
            }.font(.system(size: 34))
          }.padding(.top, 20)
        }
        Spacer()
      }.frame(width: 440)
      ScrollView {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 26), count: 2), spacing: 26) {
          ForEach(1...114, id: \.self) { s in
            Button { pl.play(r, s) } label: {
              HStack(spacing: 18) {
                Text("\(s)").font(.system(size: 26, weight: .semibold)).foregroundColor(.ink).frame(width: 60, height: 60).background(Circle().fill(Color.gold))
                Text(kSurahs[s - 1]).font(.system(size: 32, weight: .semibold)).foregroundColor(.cream)
                  .lineLimit(1).minimumScaleFactor(0.6).fixedSize(horizontal: false, vertical: true)
                Spacer()
                if pl.reciter == r && pl.surah == s { Image(systemName: "waveform").foregroundColor(.gold) }
              }.padding(.horizontal, 26).padding(.vertical, 18).background(Color.card)
            }.buttonStyle(.card)
          }
        }.padding(.vertical, 30)
      }
    }
    .padding(.horizontal, 80).padding(.top, 50)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(LinearGradient(colors: [Color(red: 0.12, green: 0.09, blue: 0.06), .ink], startPoint: .top, endPoint: .bottom).ignoresSafeArea())
  }
}
