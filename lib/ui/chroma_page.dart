import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart' hide Icon;

import 'sf.dart';
import 'common.dart' show GlassAppBar;
import 'package:gal/gal.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';

import '../services/tr.dart';

/// «القرآن كروما» as a page of this app: the editor's own site shown in a web view, so it adds almost nothing to
/// the app's size, and joined to the app by a small bridge. Through the bridge the editor takes the recitations
/// already downloaded here (and what it fetches is kept in the same place, so nothing is downloaded twice), and
/// hands back the finished video to be saved in Photos or shared.
class ChromaPage extends StatefulWidget {
  final Uri url;
  const ChromaPage({super.key, required this.url});
  @override
  State<ChromaPage> createState() => _ChromaPageState();
}

class _ChromaPageState extends State<ChromaPage> {
  late final WebViewController _c;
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
    late final PlatformWebViewControllerCreationParams params;
    if (WebViewPlatform.instance is WebKitWebViewPlatform) {
      params = WebKitWebViewControllerCreationParams(
          allowsInlineMediaPlayback: true, mediaTypesRequiringUserAction: const <PlaybackMediaTypes>{});
    } else {
      params = const PlatformWebViewControllerCreationParams();
    }
    _c = WebViewController.fromPlatformCreationParams(params)
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel('TibyanHost', onMessageReceived: (m) => _onMessage(m.message))
      ..setNavigationDelegate(NavigationDelegate(
        onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
        onWebResourceError: (e) {
          if (e.isForMainFrame == true && mounted) setState(() => _failed = true);
        },
        onNavigationRequest: (r) {
          if (!r.isMainFrame) return NavigationDecision.navigate;
          final u = Uri.tryParse(r.url);
          if (u == null || u.scheme == 'about' || u.host.endsWith('chromaquran.com')) return NavigationDecision.navigate;
          launchUrl(u, mode: LaunchMode.externalApplication);
          return NavigationDecision.prevent;
        },
      ));
    final p = _c.platform;
    if (p is AndroidWebViewController) p.setMediaPlaybackRequiresUserGesture(false);
    _c.loadRequest(widget.url);
  }

  @override
  void dispose() {
    _sink?.close();
    super.dispose();
  }

  void _reply(Object? id, Object? value) {
    if (!mounted) return;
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
        case 'apple':
          _reply(id, {'error': 'unsupported'});
        default:
          _reply(id, false);
      }
    } catch (_) {
      _reply(id, false);
    }
  }

  /// One ayah of a reciter: from this app's downloads when it is there; otherwise fetched once and kept in the
  /// same place, where this app's own player finds it too. Returns the file as base64, or '' to let the editor
  /// fetch it itself.
  Future<String> _audio(String url) async {
    final m = _ayahUrl.firstMatch(url);
    if (m == null || _docs.isEmpty) return '';
    final folder = 'ea:${m.group(1)}'.replaceAll(RegExp(r'[^A-Za-z0-9_\-]'), '_');
    final f = File('$_docs/audio/$folder/${m.group(2)}.mp3');
    try {
      if (f.existsSync() && f.lengthSync() > 1000) return base64Encode(await f.readAsBytes());
      final r = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 25));
      if (r.statusCode != 200 || r.bodyBytes.length < 1000) return '';
      await f.parent.create(recursive: true);
      final tmp = File('${f.path}.part');
      await tmp.writeAsBytes(r.bodyBytes, flush: true);
      await tmp.rename(f.path);
      return base64Encode(r.bodyBytes);
    } catch (_) {
      return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: GlassAppBar(
        toolbarHeight: 44,
        title: Text(tr('القرآن كروما'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        centerTitle: true,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(2),
          child: _progress < 100 && !_failed
              ? LinearProgressIndicator(value: _progress / 100, minHeight: 2, color: cs.primary, backgroundColor: Colors.transparent)
              : const SizedBox(height: 2),
        ),
      ),
      body: _failed
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Sf.wifi_off_rounded, size: 44, color: cs.onSurfaceVariant),
                  const SizedBox(height: 12),
                  Text(tr('تعذّر فتح المحرر. تحقّق من الاتصال بالإنترنت ثم أعد المحاولة.'),
                      textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant, height: 1.6)),
                  const SizedBox(height: 14),
                  FilledButton(
                      onPressed: () {
                        setState(() {
                          _failed = false;
                          _progress = 0;
                        });
                        _c.loadRequest(widget.url);
                      },
                      child: Text(tr('إعادة المحاولة'))),
                ]),
              ),
            )
          : WebViewWidget(controller: _c),
    );
  }
}
