import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart' hide Icon, showModalBottomSheet;
import 'package:mobile_scanner/mobile_scanner.dart';

import '../services/settings.dart';
import 'common.dart';
import 'glass_sheet.dart';
import 'permissions.dart';

/// The number of a certificate in what its code says: the link printed in the code (…cert.html?n=TQ…),
/// or the number itself.
String? certNoIn(String raw) {
  final s = raw.trim();
  final u = Uri.tryParse(s);
  final n = u?.queryParameters['n'];
  if (n != null && n.isNotEmpty) return n.toUpperCase();
  final m = RegExp(r'TQ\d{4,}', caseSensitive: false).firstMatch(s);
  return m?.group(0)?.toUpperCase();
}

/// «تحقق من شهادة»: the camera opens straight on the certificate's code and checks it by itself; a
/// switch at the top, like «استماع | مشاهدة», turns to typing the number instead.
Future<String?> askCertNo(BuildContext context) => showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _CertAsk(),
    );

class _CertAsk extends StatefulWidget {
  const _CertAsk();
  @override
  State<_CertAsk> createState() => _CertAskState();
}

class _CertAskState extends State<_CertAsk> {
  // 0: the camera, 1: the number
  int tab = kIsWeb ? 1 : 0;
  bool _ready = kIsWeb;
  bool _done = false;
  final _no = TextEditingController();
  MobileScannerController? _cam;

  @override
  void initState() {
    super.initState();
    if (!kIsWeb) {
      // the word before the camera is a sheet of its own: it is opened once this page stands
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _askCamera();
      });
    }
  }

  /// The camera is asked for once, after a word on why; refused, the sheet turns to the number.
  Future<void> _askCamera() async {
    final st = AppSettings.I;
    if (st.numOf('camAsked') != 1) {
      st.setNum('camAsked', 1);
      final go = await explainPermission(context,
          icon: Sf.qr_code_scanner_rounded,
          title: tr('تصوير رمز الشهادة'),
          body: tr('تُستخدم الكاميرا لقراءة الرمز المطبوع على الشهادة فقط، ولا يُحفظ شيء مما تراه.'),
          go: tr('متابعة'));
      if (!go) {
        if (mounted) setState(() => tab = 1);
        return;
      }
    }
    if (!mounted) return;
    setState(() {
      _cam = MobileScannerController(formats: const [BarcodeFormat.qrCode], detectionSpeed: DetectionSpeed.noDuplicates);
      _ready = true;
    });
  }

  @override
  void dispose() {
    _cam?.dispose();
    _no.dispose();
    super.dispose();
  }

  void _found(BarcodeCapture cap) {
    if (_done) return;
    for (final b in cap.barcodes) {
      final n = certNoIn(b.rawValue ?? '');
      if (n != null) {
        _done = true;
        Navigator.of(context).pop(n);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ink = isDark(context) ? Colors.white : const Color(0xFF1F1B14);
    final soft = ink.withValues(alpha: 0.55);
    final brown = Theme.of(context).colorScheme.primary;
    final room = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: room),
      child: SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          SheetHeader(title: tr('تحقق من شهادة')),
          if (!kIsWeb)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: SizedBox(
                width: 260,
                child: LensTabs(
                  items: [(null, tr('تصوير الرمز')), (null, tr('إدخال الرقم'))],
                  selected: tab,
                  onChanged: (i) {
                    setState(() => tab = i);
                    if (i == 0 && _cam == null) _askCamera();
                  },
                ),
              ),
            ),
          // a short phone, or one with its keyboard up: this part is drawn up by the finger, nothing is cut
          Flexible(
            child: SingleChildScrollView(
              child: AnimatedSize(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  child: tab == 0 ? _camera(brown, soft) : _number(brown, soft),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _camera(Color brown, Color soft) => Padding(
        key: const ValueKey('cam'),
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: AspectRatio(
              aspectRatio: 1,
              child: Stack(fit: StackFit.expand, children: [
                if (_ready && _cam != null)
                  MobileScanner(
                    controller: _cam,
                    onDetect: _found,
                    // the camera refused (or none): the number instead
                    errorBuilder: (c, e) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted && tab == 0) setState(() => tab = 1);
                      });
                      return Container(color: Colors.black);
                    },
                  )
                else
                  Container(color: Colors.black, child: const Center(child: CircularProgressIndicator(color: Colors.white))),
                // the frame to hold the code in
                IgnorePointer(
                  child: Center(
                    child: Container(
                      width: 190,
                      height: 190,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.9), width: 2.5),
                      ),
                    ),
                  ),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 12),
          Text(tr('وجّه الكاميرا إلى الرمز المطبوع على الشهادة، فتُفحص وحدها.'), textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: soft, height: 1.6)),
        ]),
      );

  Widget _number(Color brown, Color soft) => Padding(
        key: const ValueKey('no'),
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: Column(children: [
          TextField(
            controller: _no,
            autofocus: true,
            textAlign: TextAlign.center,
            textDirection: TextDirection.ltr,
            textCapitalization: TextCapitalization.characters,
            style: const TextStyle(fontSize: 20, letterSpacing: 1.5, fontWeight: FontWeight.w600),
            decoration: InputDecoration(
              hintText: 'TQ00000000',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(18)),
            ),
            onSubmitted: (v) => Navigator.of(context).pop(certNoIn(v) ?? v.trim().toUpperCase()),
          ),
          const SizedBox(height: 8),
          Text(tr('الرقم مكتوب أسفل الشهادة.'), style: TextStyle(fontSize: 12.5, color: soft)),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: FilledButton(
              style: FilledButton.styleFrom(shape: const StadiumBorder()),
              onPressed: () => Navigator.of(context).pop(certNoIn(_no.text) ?? _no.text.trim().toUpperCase()),
              child: Text(tr('تحقق'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            ),
          ),
        ]),
      );
}
