

// ---------------- «يا سيري، شغّل سورة الملك في تبيان القرآن» ----------------
class SayChannel: NSObject, FlutterPlugin {
  static var ch: FlutterMethodChannel?
  static var pending: [String: Any]?
  static var ready = false

  static func register(with registrar: FlutterPluginRegistrar) {
    let c = FlutterMethodChannel(name: "tibyan/say", binaryMessenger: registrar.messenger())
    ch = c
    registrar.addMethodCallDelegate(SayChannel(), channel: c)
    if #available(iOS 17.0, *) { TibyanShortcuts.updateAppShortcutParameters() }
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard call.method == "take" else {
      result(FlutterMethodNotImplemented)
      return
    }
    SayChannel.ready = true
    let p = SayChannel.pending
    SayChannel.pending = nil
    result(p)
  }

  // asks the open app (it may be away, or the phone locked); false when it has not opened yet
  @MainActor static func ask(_ m: [String: Any]) async -> Bool {
    guard ready, let c = ch else { return false }
    return await withCheckedContinuation { (k: CheckedContinuation<Bool, Never>) in
      var told = false
      func tell(_ v: Bool) {
        if told { return }
        told = true
        k.resume(returning: v)
      }
      c.invokeMethod("say", arguments: m) { r in tell((r as? Bool) ?? false) }
      DispatchQueue.main.asyncAfter(deadline: .now() + 9) { tell(false) }
    }
  }
}

@available(iOS 17.0, *)
struct SurahEntity: AppEntity {
  static var typeDisplayRepresentation: TypeDisplayRepresentation = "Surah"
  static var defaultQuery = SurahQuery()
  var id: Int

  static let ar: [String] = [__AR__]
  static let en: [String] = [__EN__]
  static var arabic: Bool { (Locale.preferredLanguages.first ?? "ar").hasPrefix("ar") }
  static var all: [SurahEntity] { (1...114).map { SurahEntity(id: $0) } }

  var name: String { SurahEntity.arabic ? SurahEntity.ar[id - 1] : SurahEntity.en[id - 1] }
  var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }
}

@available(iOS 17.0, *)
struct SurahQuery: EntityStringQuery {
  func entities(for identifiers: [Int]) async throws -> [SurahEntity] {
    identifiers.filter { $0 >= 1 && $0 <= 114 }.map { SurahEntity(id: $0) }
  }

  private func flat(_ s: String) -> String {
    var t = s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
    for (a, b) in [("أ", "ا"), ("إ", "ا"), ("آ", "ا"), ("ة", "ه"), ("ى", "ي"), ("-", " ")] { t = t.replacingOccurrences(of: a, with: b) }
    for w in ["سوره ", "surah ", "surat "] where t.hasPrefix(w) { t = String(t.dropFirst(w.count)) }
    return t.trimmingCharacters(in: .whitespaces)
  }

  func entities(matching string: String) async throws -> [SurahEntity] {
    let q = flat(string)
    let same = SurahEntity.all.filter { flat(SurahEntity.ar[$0.id - 1]) == q || flat(SurahEntity.en[$0.id - 1]) == q }
    if !same.isEmpty { return same }
    return SurahEntity.all.filter { flat(SurahEntity.ar[$0.id - 1]).contains(q) || flat(SurahEntity.en[$0.id - 1]).contains(q) }
  }

  func suggestedEntities() async throws -> [SurahEntity] { SurahEntity.all }
}

@available(iOS 17.0, *)
struct PlaySurahIntent: AudioPlaybackIntent, ForegroundContinuableIntent {
  static var title: LocalizedStringResource = "Play a surah"
  static var description = IntentDescription("Recites the surah you name, with the reciter you chose.")

  @Parameter(title: "Surah") var surah: SurahEntity

  init() {}

  @MainActor func perform() async throws -> some IntentResult {
    let m: [String: Any] = ["s": surah.id]
    if await SayChannel.ask(m) { return .result() }
    if !SayChannel.ready { SayChannel.pending = m }
    throw needsToContinueInForegroundError()
  }
}

@available(iOS 17.0, *)
struct GoOnIntent: AudioPlaybackIntent, ForegroundContinuableIntent {
  static var title: LocalizedStringResource = "Continue the Quran"
  static var description = IntentDescription("Recites from where you stopped.")

  init() {}

  @MainActor func perform() async throws -> some IntentResult {
    let m: [String: Any] = ["go": 1]
    if await SayChannel.ask(m) { return .result() }
    if !SayChannel.ready { SayChannel.pending = m }
    throw needsToContinueInForegroundError()
  }
}

@available(iOS 17.0, *)
struct TibyanShortcuts: AppShortcutsProvider {
  static var appShortcuts: [AppShortcut] {
    AppShortcut(
      intent: PlaySurahIntent(),
      phrases: [
        "Play \(\.$surah) in \(.applicationName)",
        "Play surah \(\.$surah) in \(.applicationName)",
        "Recite \(\.$surah) in \(.applicationName)",
        "Recite surah \(\.$surah) in \(.applicationName)",
        "Play surah \(\.$surah) \(.applicationName)",
        "Play a surah in \(.applicationName)",
      ],
      shortTitle: "Play a surah", systemImageName: "book")
    AppShortcut(
      intent: GoOnIntent(),
      phrases: [
        "Continue in \(.applicationName)",
        "Play \(.applicationName)",
        "Continue the Quran in \(.applicationName)",
      ],
      shortTitle: "Continue the Quran", systemImageName: "play.fill")
  }
}
