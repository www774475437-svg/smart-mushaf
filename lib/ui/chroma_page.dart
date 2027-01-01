import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart' hide Icon;

import 'sf.dart';
import 'package:flutter/services.dart' show HapticFeedback, MethodChannel;
import 'common.dart' show GlassAppBar, keepBarAway, accentOf, isDark, Pulse, SoftButton, Glass, TopMorph, kTopH, toast;
import '../services/cloud.dart';
import '../services/settings.dart';
import 'durar_account.dart' show durarSignIn;
import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:gal/gal.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart' show ImagePicker, ImageSource;
import 'package:path_provider/path_provider.dart';
import '../services/err_log.dart';
import '../services/share.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';

import '../services/tr.dart';

/// «القرآن كروما» as a page of this app: the editor's own site shown in a web view, so it adds almost nothing to
/// the app's size, and joined to the app by a small bridge. Through the bridge the editor takes the recitations
/// already downloaded here (and what it fetches is kept in the same place, so nothing is downloaded twice), and
/// hands back the finished video to be saved in Photos or shared.
/// «القرآن كروما» has its own app in the stores. Inside this app it is a small guest for a month: the
/// reader is told how many days are left and where the full app is, and after the month its button
/// opens the store page instead.
const kChromaIos = 'https://apps.apple.com/app/id6840540132';

/// Its page in Google Play. The app is not public there yet, so the store itself is asked (once in half a day, as
/// «تطبيقاتنا» does): until it says yes the download mark on Android answers «قريبًا» and the guest editor keeps
/// working; the day it is there the mark opens its page, with no new version of this app.
const kChromaPlay = 'https://play.google.com/store/apps/details?id=com.fawaid.quranchroma';
const kChromaGuestDays = 30;

bool get _droid => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

/// Whether the full app is in Google Play, as last heard from the store.
bool chromaOnPlay() => AppSettings.I.numOf('chromaPlayAt', 0) > 0;

bool _askingPlay = false;
Future<void> askChromaPlay() async {
  if (!_droid || _askingPlay || chromaOnPlay()) return;
  final st = AppSettings.I;
  if (_nowSec() - st.numOf('chromaPlayAsked', 0) < 12 * 3600) return;
  _askingPlay = true;
  try {
    final r = await http.get(Uri.parse(kChromaPlay)).timeout(const Duration(seconds: 12));
    // only a plain yes or a plain no of the store changes what is known
    if (r.statusCode == 200 || r.statusCode == 404) {
      st.setNum('chromaPlayAsked', _nowSec());
      if (r.statusCode == 200) st.setNum('chromaPlayAt', _nowSec());
    }
  } catch (_) {}
  _askingPlay = false;
}

String? chromaStoreUrl() {
  if (kIsWeb) return null;
  if (defaultTargetPlatform == TargetPlatform.iOS) return kChromaIos;
  if (_droid && chromaOnPlay()) return kChromaPlay;
  return null;
}

String chromaStoreName() => defaultTargetPlatform == TargetPlatform.iOS ? 'متجر أبل' : 'متجر جوجل';

int _nowSec() => DateTime.now().millisecondsSinceEpoch ~/ 1000;

/// Whole days since the editor was first opened here (0 on the first day).
int chromaDaysUsed() {
  var first = AppSettings.I.numOf('chromaFirst', 0);
  if (first <= 0) return 0;
  // on Android the guest's month begins the day the full app reached the store, not before it
  if (_droid) {
    final at = AppSettings.I.numOf('chromaPlayAt', 0);
    if (at > first) first = at;
  }
  return ((_nowSec() - first) / 86400).floor().clamp(0, 100000);
}

int chromaDaysLeft() => (kChromaGuestDays - chromaDaysUsed()).clamp(0, kChromaGuestDays);

bool chromaExpired() => chromaStoreUrl() != null && AppSettings.I.numOf('chromaFirst', 0) > 0 && chromaDaysLeft() <= 0;

Future<void> openChromaStore() async {
  final u = chromaStoreUrl();
  if (u != null) await launchUrl(Uri.parse(u), mode: LaunchMode.externalApplication);
}

/// The page's name as the editor itself writes it: heavy, the second word in the app's colour.
class ChromaName extends StatelessWidget {
  final double size;
  const ChromaName({super.key, this.size = 22});
  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    return Text.rich(
      TextSpan(children: [
        TextSpan(text: 'القرآن ', style: TextStyle(color: dark ? Colors.white : const Color(0xFF1B1711))),
        TextSpan(text: 'كروما', style: TextStyle(color: accentOf(dark))),
      ]),
      style: TextStyle(fontSize: size, fontWeight: FontWeight.w900, height: 1.2),
    );
  }
}

/// The door to the full app: a pill in the colour of the word «كروما», lighter at one end.
class _StorePill extends StatelessWidget {
  const _StorePill();
  @override
  Widget build(BuildContext context) {
    final c = accentOf(false);
    return Pulse(
      child: GestureDetector(
        onTap: () {
          if (chromaStoreUrl() == null) {
            // not in Google Play yet: the mark stands, and says so
            toast(context, tr('سيتوفر قريبًا بإذن الله'));
            askChromaPlay();
            return;
          }
          openChromaStore();
        },
        child: Container(
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(19),
            gradient: LinearGradient(
              begin: AlignmentDirectional.centerStart,
              end: AlignmentDirectional.centerEnd,
              colors: [Color.lerp(c, Colors.white, 0.30)!, c, Color.lerp(c, Colors.black, 0.22)!],
            ),
            boxShadow: [BoxShadow(color: c.withValues(alpha: 0.30), blurRadius: 12, offset: const Offset(0, 4))],
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Sf.download_rounded, size: 17, color: Colors.white),
            const SizedBox(width: 6),
            Text(tr('حمّل التطبيق'), style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w800)),
          ]),
        ),
      ),
    );
  }
}

String _daysWord(int n) => n == 1 ? 'يوم واحد' : (n == 2 ? 'يومان' : (n <= 10 ? '$n أيام' : '$n يومًا'));

/// Asks, with a way to close it, to take the full app from the store; says how many days are left.
Future<void> _askForStore(BuildContext context) async {
  final left = chromaDaysLeft();
  await showDialog<void>(
    context: context,
    barrierColor: Colors.black38,
    builder: (ctx) {
      final cs = Theme.of(ctx).colorScheme;
      return Dialog(
        backgroundColor: cs.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: IconButton(tooltip: tr('إغلاق'), onPressed: () => Navigator.pop(ctx), icon: Icon(Sf.close_rounded, color: cs.onSurfaceVariant)),
            ),
            Image.asset('assets/images/chroma_frame.png', width: 76, height: 76),
            const SizedBox(height: 12),
            const ChromaName(size: 24),
            const SizedBox(height: 10),
            Text('${tr('هذه نسخة مصغّرة داخل «تبيان القرآن»، تنتهي بعد')} ${_daysWord(left)}.\n${tr('نزّل التطبيق الكامل من')} ${tr(chromaStoreName())}.',
                textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant, height: 1.7, fontSize: 14.5)),
            const SizedBox(height: 16),
            SoftButton(
                label: '${tr('نزّله من')} ${tr(chromaStoreName())}',
                icon: Sf.download_rounded,
                onTap: () {
                  Navigator.pop(ctx);
                  openChromaStore();
                }),
          ]),
        ),
      );
    },
  );
}

class ChromaPage extends StatefulWidget {
  final Uri url;
  const ChromaPage({super.key, required this.url});
  @override
  State<ChromaPage> createState() => _ChromaPageState();
}

class _ChromaPageState extends State<ChromaPage> {
  late WebViewController _c;

  // Leaving the editor does not throw its page away: the page is kept as he left it and only made silent,
  // and the next opening finds it there. One page is kept, and it is let go when the phone asks for memory.
  static WebViewController? _kept;
  static Uri? _keptUrl;
  static int? _keptWebId;

  /// The page of the editor that is on the screen now: what the editor says goes to it.
  static _ChromaPageState? _live;
  static final _ChromaMemory _memory = _ChromaMemory();
  static bool _memoryOn = false;

  /// Remembers every sound the editor starts, so that leaving can hush them all (a sound made in the
  /// page's script is not in the page itself, and could not be found otherwise).
  static const _jsWatch = '''(function(){try{if(window.__tbM)return;window.__tbM=[];window.__tbA=[];
var P=HTMLMediaElement.prototype,p=P.play;P.play=function(){try{if(window.__tbM.indexOf(this)<0)window.__tbM.push(this)}catch(e){}return p.apply(this,arguments)};
var C=window.AudioContext||window.webkitAudioContext;if(C&&C.prototype){['createBufferSource','createGain','createMediaElementSource','decodeAudioData'].forEach(function(n){var f=C.prototype[n];if(!f)return;C.prototype[n]=function(){try{if(window.__tbA.indexOf(this)<0)window.__tbA.push(this)}catch(e){}return f.apply(this,arguments)}})}
}catch(e){}})()''';

  /// Every sound that is heard stops; nothing else of the page changes.
  static const _jsLeave = '''(function(){try{(window.__tbM||[]).concat([].slice.call(document.querySelectorAll('audio,video'))).forEach(function(m){try{if(!m.paused&&!m.muted&&m.volume>0)m.pause()}catch(e){}});
window.__tbS=window.__tbS||[];(window.__tbA||[]).forEach(function(a){try{if(a.state==='running'){window.__tbS.push(a);a.suspend()}}catch(e){}})}catch(e){}})()''';

  /// Back in the editor: its sound is free again (nothing starts by itself).
  static const _jsBack = '''(function(){try{(window.__tbS||[]).forEach(function(a){try{a.resume()}catch(e){}});window.__tbS=[]}catch(e){}})()''';

  static void _drop() {
    final c = _kept;
    _kept = null;
    _keptUrl = null;
    _keptWebId = null;
    try {
      c?.loadRequest(Uri.parse('about:blank'));
    } catch (_) {}
  }

  bool _hushed = false;

  /// On the way out: the editor falls silent at once.
  void _hush() {
    if (_hushed) return;
    _hushed = true;
    try {
      _c.runJavaScript(_jsLeave).catchError((_) {});
    } catch (_) {}
  }
  // the editor's own process ended (the phone's memory was full, mostly): how many times, and when last
  static const _guard = MethodChannel('tibyan/web');
  int _gone = 0, _goneAt = 0;
  int? _webId;
  bool _full = false;
  int _progress = 0;
  bool _failed = false;
  String _docs = '';
  File? _out;
  IOSink? _sink;

  static final _ayahUrl = RegExp(r'^https://everyayah\.com/data/([A-Za-z0-9_.\-]+)/(\d{6})\.mp3$');

  @override
  void initState() {
    super.initState();
    getApplicationDocumentsDirectory().then((d) => _docs = d.path).catchError((_) => '');
    // the app's bar stands aside, so every tab of the editor shows whole, its own «القرآن» tab too; the way
    // back to the app is at the top, with the app's own icon
    keepBarAway(context);
    final st = AppSettings.I;
    if (st.numOf('chromaFirst', 0) <= 0) st.setNum('chromaFirst', _nowSec());
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeAsk());
    askChromaPlay().then((_) {
      if (mounted) setState(() {});
    });
    _live = this;
    if (!_memoryOn) {
      _memoryOn = true;
      WidgetsBinding.instance.addObserver(_memory);
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      // the handler stays after the page is left: a kept page that ends while he is away is let go
      _guard.setMethodCallHandler((m) async {
        if (m.method != 'gone') return;
        final id = (m.arguments as Map?)?['id'];
        final s = _live;
        if (s != null && id == s._webId) {
          s._ended();
        } else if (id != null && id == _keptWebId) {
          _drop();
        }
      });
    }
    final kept = _kept;
    if (kept != null && _keptUrl == widget.url) {
      // the page he left, as he left it
      _c = kept;
      _webId = _keptWebId;
      _progress = 100;
      _wake(kept);
    } else {
      if (kept != null) _drop();
      _open();
    }
  }

  /// The kept page must answer; one that does not (the phone took it back while he was away) opens anew.
  Future<void> _wake(WebViewController c) async {
    var alive = false;
    try {
      await c.runJavaScriptReturningResult('1+1').timeout(const Duration(seconds: 3));
      alive = true;
    } catch (_) {}
    if (!mounted || !identical(c, _c)) return;
    if (alive) {
      c.runJavaScript(_jsWatch).catchError((_) {});
      c.runJavaScript(_jsBack).catchError((_) {});
      // he may have signed in or out here since he left the page
      c.runJavaScript('window.qcTbSync&&window.qcTbSync()').catchError((_) {});
    } else {
      setState(() {
        _progress = 0;
        _open();
      });
    }
  }

  /// The page of the editor ended by itself: once, it opens again; a second time soon after, the reader is told
  /// and opens it himself, so it never turns round and round.
  void _ended() {
    if (!mounted) return;
    _sink?.close();
    _sink = null;
    ErrLog.note('توقفت صفحة المحرر وحدها وبقي التطبيق', null);
    final now = _nowSec();
    _gone = now - _goneAt < 180 ? _gone + 1 : 1;
    _goneAt = now;
    if (_gone > 1) {
      setState(() => _full = true);
      return;
    }
    setState(() {
      _progress = 0;
      _open();
    });
    toast(context, tr('توقّف المحرر وفُتح من جديد'));
  }

  void _open() {
    late final PlatformWebViewControllerCreationParams params;
    if (WebViewPlatform.instance is WebKitWebViewPlatform) {
      params = WebKitWebViewControllerCreationParams(
          allowsInlineMediaPlayback: true, mediaTypesRequiringUserAction: const <PlaybackMediaTypes>{});
    } else {
      params = const PlatformWebViewControllerCreationParams();
    }
    _c = WebViewController.fromPlatformCreationParams(params)
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel('TibyanHost', onMessageReceived: (m) => _live?._onMessage(m.message))
      ..setNavigationDelegate(NavigationDelegate(
        onPageStarted: (_) => _kept?.runJavaScript(_jsWatch).catchError((_) {}),
        onPageFinished: (_) => _kept?.runJavaScript(_jsWatch).catchError((_) {}),
        onProgress: (p) {
          final s = _live;
          if (s != null && s.mounted) s.setState(() => s._progress = p);
        },
        onWebResourceError: (e) {
          final s = _live;
          if (e.errorType == WebResourceErrorType.webContentProcessTerminated) {
            // ended while he was away: let go, and the next opening is a new page
            return s == null ? _drop() : s._ended();
          }
          if (e.isForMainFrame == true && s != null && s.mounted) s.setState(() => s._failed = true);
        },
        onNavigationRequest: (r) {
          if (!r.isMainFrame) return NavigationDecision.navigate;
          final u = Uri.tryParse(r.url);
          if (u == null || u.scheme == 'about' || u.host.endsWith('chromaquran.com')) return NavigationDecision.navigate;
          launchUrl(u, mode: LaunchMode.externalApplication);
          return NavigationDecision.prevent;
        },
      ));
    _kept = _c;
    _keptUrl = widget.url;
    _keptWebId = null;
    final p = _c.platform;
    if (p is AndroidWebViewController) {
      p.setMediaPlaybackRequiresUserGesture(false);
      p.setOnShowFileSelector(_pickForPage);
      final id = _webId = _keptWebId = p.webViewIdentifier;
      // the page's end must not be the app's end: the guard stands before the page opens
      final c = _c;
      () async {
        try {
          await _guard.invokeMethod<bool>('guard', id).timeout(const Duration(seconds: 3));
        } catch (_) {}
        if (mounted && identical(c, _c)) c.loadRequest(widget.url);
      }();
      return;
    }
    _c.loadRequest(widget.url);
  }

  /// On Android the page's own «choose a picture» opens nothing unless the app answers it (the iPhone
  /// opens its own window): the phone's picker is opened here, and what he chose is handed to the page.
  /// Pictures and videos; a page that asks for another kind of file gets nothing, as before.
  Future<List<String>> _pickForPage(FileSelectorParams q) async {
    try {
      final want = q.acceptTypes.join(',').toLowerCase();
      final image = want.contains('image');
      final video = want.contains('video') && !want.contains('audio');
      if (!image && !video) return const [];
      final many = q.mode == FileSelectorMode.openMultiple;
      final pk = ImagePicker();
      final got = <XFile>[];
      if (image && video) {
        if (many) {
          got.addAll(await pk.pickMultipleMedia());
        } else {
          final x = await pk.pickMedia();
          if (x != null) got.add(x);
        }
      } else if (video) {
        final x = await pk.pickVideo(source: ImageSource.gallery);
        if (x != null) got.add(x);
      } else if (many) {
        got.addAll(await pk.pickMultiImage());
      } else {
        final x = await pk.pickImage(source: ImageSource.gallery);
        if (x != null) got.add(x);
      }
      return [for (final x in got) Uri.file(x.path).toString()];
    } catch (e, st) {
      ErrLog.note('chroma pick: $e', st);
      return const [];
    }
  }

  /// After a day, after three days, and from the tenth day once every day.
  void _maybeAsk() {
    if (!mounted || chromaStoreUrl() == null) return;
    final st = AppSettings.I;
    final days = chromaDaysUsed();
    final stage = st.numOf('chromaAsked', 0);
    final today = _nowSec() ~/ 86400;
    var ask = false;
    if (days >= 10) {
      if (st.numOf('chromaAskDay', 0) != today) ask = true;
    } else if (days >= 3 && stage < 2) {
      ask = true;
      st.setNum('chromaAsked', 2);
    } else if (days >= 1 && stage < 1) {
      ask = true;
      st.setNum('chromaAsked', 1);
    }
    if (!ask) return;
    st.setNum('chromaAskDay', today);
    _askForStore(context);
  }

  @override
  void dispose() {
    _hush();
    // a page that failed is not worth keeping
    if ((_failed || _full) && identical(_kept, _c)) _drop();
    if (identical(_live, this)) _live = null;
    _sink?.close();
    super.dispose();
  }

  void _reply(Object? id, Object? value) {
    if (!mounted || _hushed && !identical(_live, this)) return;
    _c.runJavaScript('window.__tbR&&window.__tbR(${jsonEncode(id)},${jsonEncode(value)})');
  }

  Future<void> _onMessage(String raw) async {
    Object? id;
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      id = m['id'];
      switch (m['op']) {
        case 'audio':
          _reply(id, await _audio('${m['url']}'));
        case 'begin':
          await _sink?.close();
          final mime = '${m['mime'] ?? 'video/mp4'}';
          final ext = mime.contains('webm') ? 'webm' : (mime.contains('quicktime') ? 'mov' : 'mp4');
          final dir = await getTemporaryDirectory();
          _out = File('${dir.path}/quran-chroma-${DateTime.now().millisecondsSinceEpoch}.$ext');
          _sink = _out!.openWrite();
          _reply(id, true);
        case 'chunk':
          final s = _sink;
          if (s == null) {
            _reply(id, false);
          } else {
            s.add(base64Decode('${m['data']}'));
            _reply(id, true);
          }
        case 'finish':
          await _sink?.flush();
          await _sink?.close();
          _sink = null;
          final f = _out;
          if (f == null) {
            _reply(id, '');
          } else {
            try {
              await Gal.putVideo(f.path);
              _reply(id, 'في تطبيق الصور');
            } catch (_) {
              _reply(id, '');
            }
          }
        case 'share':
          final f = _out;
          if (f == null || !mounted) {
            _reply(id, false);
          } else {
            final box = context.findRenderObject() as RenderBox?;
            final at = box == null ? null : Rect.fromLTWH(box.size.width / 2, box.size.height / 2, 1, 1);
            Share.shareXFiles([XFile(f.path)], sharePositionOrigin: at);
            _reply(id, true);
          }
        case 'account':
          // the page asks by itself: whoever is signed in here is signed in there, and nothing is shown
          _reply(id, await Cloud.I.chromaEntry(have: '${m['have'] ?? ''}'));
        case 'login':
          // he pressed «ادخل بحساب تبيان القرآن»: this app's own sheet, once, for both
          final have = '${m['have'] ?? ''}';
          var e = await Cloud.I.chromaEntry(have: have);
          if (e['out'] == true && mounted) {
            await durarSignIn(context, line: tr('ادخل مرة واحدة لتبيان القرآن والقرآن كروما معًا.'));
            if (Cloud.I.signedIn) e = await Cloud.I.chromaEntry(have: have);
          }
          _reply(id, e);
        case 'apple':
          _reply(id, {'error': 'unsupported'});
        default:
          _reply(id, false);
      }
    } catch (_) {
      _reply(id, false);
    }
  }

  /// One ayah of a reciter: from this app's downloads when it is there; otherwise fetched once and kept among the
  /// temporary files, which leave by themselves: he did not ask for it to be downloaded. Returns the file as base64, or '' to let the editor
  /// fetch it itself.
  Future<String> _audio(String url) async {
    final m = _ayahUrl.firstMatch(url);
    if (m == null || _docs.isEmpty) return '';
    final folder = 'ea:${m.group(1)}'.replaceAll(RegExp(r'[^A-Za-z0-9_\-]'), '_');
    final f = File('$_docs/audio/$folder/${m.group(2)}.mp3');
    try {
      if (f.existsSync() && f.lengthSync() > 1000) return base64Encode(await f.readAsBytes());
      final k = File('${(await getTemporaryDirectory()).path}/chroma_ayat/$folder/${m.group(2)}.mp3');
      if (k.existsSync() && k.lengthSync() > 1000) return base64Encode(await k.readAsBytes());
      final r = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 25));
      if (r.statusCode != 200 || r.bodyBytes.length < 1000) return '';
      await k.parent.create(recursive: true);
      final tmp = File('${k.path}.part');
      await tmp.writeAsBytes(r.bodyBytes, flush: true);
      await tmp.rename(k.path);
      return base64Encode(r.bodyBytes);
    } catch (_) {
      return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final store = chromaStoreUrl() != null;
    final left = chromaDaysLeft();
    return PopScope(
      onPopInvokedWithResult: (did, _) {
        if (did) _hush();
      },
      child: _page(context, cs, store, left),
    );
  }

  Widget _page(BuildContext context, ColorScheme cs, bool store, int left) {
    return Scaffold(
      appBar: GlassAppBar(
        toolbarHeight: 56,
        leadingWidth: 118,
        leading: const _BackToApp(),
        title: const ChromaName(),
        centerTitle: true,
        actions: [if (store || _droid) const Padding(padding: EdgeInsetsDirectional.only(end: 14), child: Center(child: _StorePill()))],
        bottom: PreferredSize(
          preferredSize: Size.fromHeight(store ? 22 : 2),
          child: store
              ? SizedBox(
                  height: 22,
                  child: Text('${tr('تنتهي النسخة المصغّرة هنا بعد')} ${_daysWord(left)}',
                      textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant, fontWeight: FontWeight.w600)),
                )
              : const SizedBox(height: 2),
        ),
      ),
      body: _failed || _full
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(_full ? Sf.info_outline_rounded : Sf.wifi_off_rounded, size: 44, color: cs.onSurfaceVariant),
                  const SizedBox(height: 12),
                  Text(tr(_full ? 'توقّف المحرر، والغالب أن ذاكرة الهاتف امتلأت. أغلق التطبيقات المفتوحة، واختر مقطعًا أقصر، ثم افتحه من جديد.' : 'تعذّر فتح المحرر. تحقّق من الاتصال بالإنترنت ثم أعد المحاولة.'),
                      textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant, height: 1.6)),
                  const SizedBox(height: 14),
                  FilledButton(
                      onPressed: () {
                        final again = _full;
                        setState(() {
                          _failed = _full = false;
                          _progress = 0;
                          if (again) _open();
                        });
                        if (!again) _c.loadRequest(widget.url);
                      },
                      child: Text(tr('إعادة المحاولة'))),
                ]),
              ),
            )
          : Stack(children: [
              // on Android the page runs to the very edge of the screen, and the editor does not know of the phone's
              // own buttons under it: its bottom bar is kept above them
              Padding(padding: EdgeInsets.only(bottom: _droid ? MediaQuery.viewPaddingOf(context).bottom : 0), child: WebViewWidget(controller: _c)),
              // while the editor loads: its mark rises with a ring that fills round it
              if (_progress < 100)
                Positioned.fill(
                  child: ColoredBox(
                    color: Theme.of(context).scaffoldBackgroundColor,
                    child: Center(
                      child: TweenAnimationBuilder<double>(
                        tween: Tween<double>(begin: 0.6, end: 1),
                        duration: const Duration(milliseconds: 520),
                        curve: Curves.easeOutBack,
                        builder: (_, t, child) => Transform.scale(scale: t, child: child),
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          SizedBox(
                            width: 104,
                            height: 104,
                            child: Stack(alignment: Alignment.center, children: [
                              SizedBox(
                                width: 104,
                                height: 104,
                                child: CircularProgressIndicator(
                                    value: (_progress / 100).clamp(0.03, 1.0), strokeWidth: 3.5, strokeCap: StrokeCap.round, color: accentOf(isDark(context)), backgroundColor: cs.onSurface.withValues(alpha: 0.08)),
                              ),
                              Image.asset('assets/images/chroma_frame.png', width: 70, height: 70),
                            ]),
                          ),
                          const SizedBox(height: 14),
                          Text('$_progress / 100', style: TextStyle(color: cs.onSurfaceVariant, fontWeight: FontWeight.w700, fontSize: 13)),
                        ]),
                      ),
                    ),
                  ),
                ),
            ]),
    );
  }
}

/// When the phone asks for memory and the editor is not on the screen, its kept page is let go.
class _ChromaMemory with WidgetsBindingObserver {
  @override
  void didHaveMemoryPressure() {
    if (_ChromaPageState._live == null) _ChromaPageState._drop();
  }
}

/// The way back to «تبيان القرآن» from the editor: the app's own icon with the arrow beside it, in one pane of
/// glass at the top, a little larger than the other top buttons.
class _BackToApp extends StatelessWidget {
  const _BackToApp();
  @override
  Widget build(BuildContext context) {
    final ink = isDark(context) ? Colors.white : const Color(0xFF1F1B14);
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Padding(
        padding: const EdgeInsetsDirectional.only(start: 12),
        child: Tooltip(
          message: 'تبيان القرآن',
          child: Pulse(
            low: 0.92,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                HapticFeedback.selectionClick();
                Navigator.of(context).maybePop();
              },
              child: TopMorph(
                side: 'lead',
                child: Glass(
                  radius: (kTopH + 4) / 2,
                  child: SizedBox(
                    height: kTopH + 4,
                    child: Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(5, 5, 8, 5),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.asset('assets/images/logo.png', width: kTopH - 6, height: kTopH - 6, fit: BoxFit.cover, filterQuality: FilterQuality.medium),
                        ),
                        const SizedBox(width: 4),
                        Icon(Directionality.of(context) == TextDirection.rtl ? Sf.chevron_right_rounded : Sf.chevron_left_rounded, size: 24, color: ink),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
