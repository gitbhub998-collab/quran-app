import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/reminders/card_renderer.dart';
import 'package:quran_app/reminders/content.dart';
import 'package:quran_app/reminders/service.dart';
import 'package:quran_app/reminders/settings.dart';

void main() {
  test('quiet hours across midnight', () {
    bool q(int h, [int m = 0]) => inQuiet(DateTime(2026, 11, 29, h, m), 23 * 60, 7 * 60);
    expect(q(23), isTrue);
    expect(q(2), isTrue);
    expect(q(6, 59), isTrue);
    expect(q(7), isFalse);
    expect(q(12), isFalse);
    expect(q(22, 59), isFalse);
  });

  test('slots every interval, none in quiet hours', () {
    final from = DateTime(2026, 11, 29, 20, 0);
    final s = buildSlots(
        from: from, intervalSec: 3600, quietOn: true, quietStart: 1380, quietEnd_: 420, count: 8);
    // 21:00, 22:00, then 23:00 waits for 07:00, 08:00 ...
    expect(s[0], DateTime(2026, 11, 29, 21));
    expect(s[1], DateTime(2026, 11, 29, 22));
    expect(s[2], DateTime(2026, 11, 30, 7));
    expect(s[3], DateTime(2026, 11, 30, 8));
    for (final t in s) {
      expect(inQuiet(t, 1380, 420), isFalse);
    }
    final all = buildSlots(
        from: from, intervalSec: 1800, quietOn: false, quietStart: 1380, quietEnd_: 420, count: 6);
    expect(all[2], DateTime(2026, 11, 29, 21, 30));
    expect(all[5], DateTime(2026, 11, 29, 23));
  });

  test('rotation: verse, dhikr, dua, and the photo moves on every time', () {
    final kinds = [for (var i = 0; i < 9; i++) rotationFor(i).kind];
    expect(kinds, [0, 1, 2, 0, 1, 2, 0, 1, 2]);
    expect([for (var i = 0; i < 4; i++) rotationFor(i * 3).index], [0, 1, 2, 3]);
    final photos = [for (var i = 0; i < 28; i++) rotationFor(i).photo];
    expect(photos.take(14).toSet().length, 14);
    expect(photos[14], photos[0]);
    // the same kind never shows the same photo twice in a row
    for (var i = 3; i < 60; i++) {
      expect(rotationFor(i).photo, isNot(rotationFor(i - 3).photo));
    }
    // every entry exists
    for (var i = 0; i < 200; i++) {
      expect(entryFor(rotationFor(i)).text.isNotEmpty, isTrue);
    }
  });

  test('content sizes', () {
    expect(kVerses.length, 57);
    expect(kDhikr.length, 33);
    expect(kDuas.length, 46);
    expect(kVerses.first.source, 'الرعد ٢٨');
    expect(kVerses.every((e) => e.quran), isTrue);
    expect(ayahDisplay(kVerses.first.text).contains('\u06DD٢٨'), isTrue);
  });

  test('digits and clock', () {
    expect(arDigits(1234), '١٢٣٤');
    expect(clockAr(23 * 60 + 30), '٢٣:٣٠');
  });

  testWidgets('cards render with real photos (written to build/cards)', (tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    for (final (fam, files) in [
      ('NotoSansArabic', ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']),
    ]) {
      final l = FontLoader(fam);
      for (final f in files) {
        l.addFont(Future.value(
            ByteData.view(File('assets/fonts/NotoSansArabic-$f.ttf').readAsBytesSync().buffer)));
      }
      await l.load();
    }
    final a = FontLoader('KFGQPCHafs')
      ..addFont(Future.value(ByteData.view(File('assets/fonts/KFGQPC-Hafs-V30.ttf').readAsBytesSync().buffer)));
    await a.load();
    await tester.runAsync(() async {
      Directory('build/cards').createSync(recursive: true);
      for (var seq = 0; seq < 14; seq++) {
        final r = rotationFor(seq);
        final e = entryFor(r);
        final png = await CardRenderer.text(
            look: kLooks[r.photo], title: kKindTitles[r.kind], body: e.text, source: e.source, quran: e.quran);
        File('build/cards/seq$seq.png').writeAsBytesSync(png);
        expect(png.length, greaterThan(20000));
      }
      File('build/cards/water_remind.png').writeAsBytesSync(await CardRenderer.water(
          look: kLooks[0], title: 'وقت كوب ماء', line: 'هدفك اليوم ٨ أكواب'));
      File('build/cards/water_3.png').writeAsBytesSync(await CardRenderer.water(
          look: kLooks[0], title: 'تم تسجيل كوب', line: 'من ٨ أكواب', count: 3, goal: 8));
      File('build/cards/water_goal.png').writeAsBytesSync(await CardRenderer.water(
          look: kLooks[0], title: 'وصلت لهدفك اليوم', line: 'من ٨ أكواب', count: 8, goal: 8));
    });
    final codec = await tester.runAsync(
        () => ui.instantiateImageCodec(File('build/cards/seq0.png').readAsBytesSync()));
    final f = await tester.runAsync(() => codec!.getNextFrame());
    expect(f!.image.width, kOutW.toInt());
    expect(f.image.height, kTextOutH.toInt());
  });
}
