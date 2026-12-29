import 'dart:io';
import 'dart:typed_data';

import 'package:ajwiba/widgets/share_card.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('الفتوى الطويلة تُوزّع على صور متساوية المقاس، لا تزيد على أربع', (t) async {
    await t.runAsync(() async {
      for (final n in ['Amiri-Regular', 'Amiri-Bold']) {
        await (FontLoader('Amiri')..addFont(Future.value(ByteData.sublistView(File('assets/fonts/$n.ttf').readAsBytesSync())))).load();
      }
      // المقاس مكتوب في رأس ملف PNG
      int tall(Uint8List b) => ByteData.sublistView(b).getUint32(20);
      final p = 'هذا جواب طويل فيه تفصيل المسألة وأقوال أهل العلم فيها مع الأدلة. ' * 5;
      final f = {'id': 1001, 'title': 'عنوان الفتوى', 'question': 'ما حكم كذا وكذا؟', 'summary': '', 'sheikh': 'سلمان', 'sheikh_title': 'الشيخ'};
      final one = await fatwaPictures({...f, 'answer': 'يجوز.'}), many = await fatwaPictures({...f, 'answer': List.filled(17, p).join('\n')});
      expect(one.length, 1);
      expect(many.length, inInclusiveRange(3, 4));
      expect(many.map(tall).toSet().length, 1);
    });
  });
}
