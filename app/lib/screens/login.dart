import 'package:flutter/material.dart' hide Icon;

import '../services/auth.dart';
import '../theme.dart';
import '../ui/cards.dart';
import '../ui/kit.dart';
import '../ui/sf.dart';
import '../widgets/fatwa.dart';

/// صفحة الدخول. تعود بـ true حين يدخل صاحبها.
class LoginScreen extends StatelessWidget {
  final String why;
  const LoginScreen({super.key, this.why = 'سجّل دخولك ليصلك الجواب هنا وعلى بريدك.'});
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('تسجيل الدخول')), body: ListView(padding: const EdgeInsets.all(16), children: [LoginBox(why: why, done: () => Navigator.pop(context, true))]));
}

Future<bool> needLogin(BuildContext c, [String why = 'سجّل دخولك ليصلك الجواب هنا وعلى بريدك.']) async => Auth.I.signedIn || (await pushPage<bool>(c, LoginScreen(why: why)) ?? false);

class LoginBox extends StatefulWidget {
  final String why;
  final VoidCallback? done;
  const LoginBox({super.key, required this.why, this.done});
  @override
  State<LoginBox> createState() => _LoginBoxState();
}

class _LoginBoxState extends State<LoginBox> {
  final _m = TextEditingController(), _p = TextEditingController();
  bool _busy = false, _mail = false, _fresh = false;
  @override
  void dispose() {
    _m.dispose();
    _p.dispose();
    super.dispose();
  }

  Future<void> _go(Future<String?> Function() f) async {
    setState(() => _busy = true);
    final e = await f();
    if (!mounted) return;
    setState(() => _busy = false);
    if (e == null) {
      for (var i = 0; i < 20 && !Auth.I.signedIn; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      widget.done?.call();
    } else if (e.isNotEmpty) {
      toast(context, e, bad: true);
    }
  }

  Widget _with(Widget mark, String t, VoidCallback f, {bool dark = false}) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
          color: dark ? (isDark(context) ? Colors.white : Colors.black) : (isDark(context) ? const Color(0xFF2A2A2D) : Colors.white),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: dark ? Colors.transparent : (isDark(context) ? Colors.white24 : const Color(0xFFD5D9DC)))),
          child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: _busy ? null : f,
              child: SizedBox(height: 52, child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [mark, const SizedBox(width: 10), Text(t, style: TextStyle(fontFamily: kUiFont, fontSize: 16, fontWeight: FontWeight.w700, color: dark ? (isDark(context) ? Colors.black : Colors.white) : inkOf(context)))])))));

  @override
  Widget build(BuildContext context) => SoftCard(
          child: AutofillGroup(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(widget.why, style: TextStyle(color: Pal.muted(context), height: 1.7)),
        const SizedBox(height: 16),
        _with(Icon(Icons.apple, size: 25, color: isDark(context) ? Colors.black : Colors.white), 'الدخول بحساب Apple', () => _go(Auth.I.apple), dark: true),
        _with(Image.asset('assets/images/google_g.png', width: 20, height: 20), 'الدخول بحساب Google', () => _go(Auth.I.google)),
        if (!_mail)
          TextButton(onPressed: () => setState(() => _mail = true), child: const Text('الدخول بالبريد وكلمة المرور'))
        else ...[
          const SizedBox(height: 10),
          Field('البريد', _m, ltr: true, type: TextInputType.emailAddress, fill: const [AutofillHints.email]),
          Field('كلمة المرور', _p, ltr: true, secret: true, note: _fresh ? 'ثمانية أحرف فأكثر' : null, fill: [_fresh ? AutofillHints.newPassword : AutofillHints.password]),
          SoftButton(
              label: _fresh ? 'إنشاء الحساب' : 'دخول',
              onTap: _busy
                  ? null
                  : () {
                      if (!_m.text.contains('@')) return toast(context, 'اكتب البريد صحيحًا', bad: true);
                      if (_p.text.length < 8) return toast(context, 'اكتب كلمة المرور (8 أحرف فأكثر)', bad: true);
                      _go(() => _fresh ? Auth.I.join(_m.text, _p.text) : Auth.I.enter(_m.text, _p.text));
                    }),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            TextButton(onPressed: () => setState(() => _fresh = !_fresh), child: Text(_fresh ? 'عندي حساب' : 'حساب جديد')),
            if (!_fresh)
              TextButton(
                  onPressed: () async {
                    if (!_m.text.contains('@')) return toast(context, 'اكتب بريدك أولًا', bad: true);
                    final e = await Auth.I.reset(_m.text);
                    if (context.mounted) toast(context, e ?? 'أرسلنا إلى بريدك رابط تغيير كلمة المرور', bad: e != null);
                  },
                  child: const Text('نسيت كلمة المرور')),
          ]),
        ],
        if (_busy) const Padding(padding: EdgeInsets.only(top: 12), child: Center(child: CircularProgressIndicator.adaptive())),
      ])));
}
