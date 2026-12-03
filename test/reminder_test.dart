import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/reminders/card_renderer.dart';
import 'package:quran_app/reminders/content.dart';
import 'package:quran_app/reminders/rotation.dart';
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

  test('rotation: kinds in order, every entry reached in one pass, photos shuffled', () {
    final kinds = [for (var i = 0; i < 9; i++) rotationFor(i).kind];
    expect(kinds, [0, 1, 2, 0, 1, 2, 0, 1, 2]);
    // one full pass through the verses covers all 57 without repeats
    final verses = [for (var i = 0; i < kVerses.length; i++) rotationFor(i * 3).index];
    expect(verses.toSet().length, kVerses.length);
    expect(verses.every((x) => x >= 0 && x < kVerses.length), isTrue);
    // the order is shuffled, not 0, 1, 2 ...
    expect(verses.take(10).toList(), isNot([for (var i = 0; i < 10; i++) i]));
    // the next pass uses a different order
    final pass2 = [for (var i = 0; i < kVerses.length; i++) rotationFor((kVerses.length + i) * 3).index];
    expect(pass2, isNot(verses));
    // each block of 14 cards uses all 14 photos once
    for (var block = 0; block < 3; block++) {
      final photos = [for (var i = 0; i < kPhotoCount; i++) rotationFor(block * kPhotoCount + i).photo];
      expect(photos.toSet().length, kPhotoCount);
    }
    expect(kLooks.length, kPhotoCount);
    // the same seq always gives the same card
    expect(rotationFor(100).index, rotationFor(100).index);
    expect(rotationFor(100).photo, rotationFor(100).photo);
    // every entry exists and every index is in range
    for (var i = 0; i < 400; i++) {
      final r = rotationFor(i);
      expect(r.index, inInclusiveRange(0, kKindLengths[r.kind] - 1));
      expect(entryFor(r).text.isNotEmpty, isTrue);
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

  test('rotation position: saved start is kept, past cards move it on, future cards do not', () {
    // nothing saved yet: start at 0
    expect(nextRotationSeq(0, const [], 1000), 0);
    // future cards planned from 0 are planned again from 0 (same cards)
    expect(nextRotationSeq(0, const [[0, 5000], [1, 6000]], 1000), 0);
    // cards 0..2 are past: the next card to show is 3
    expect(nextRotationSeq(0, const [[0, 100], [1, 200], [2, 300], [3, 5000]], 1000), 3);
    // a stored position beyond every saved card is kept
    expect(nextRotationSeq(40, const [[10, 100]], 1000), 40);
    // a past card below the stored position does not move it back
    expect(nextRotationSeq(7, const [[2, 100]], 1000), 7);
    // the cards around the rotation never repeat when the position is saved and read back
    var pos = 0;
    final shown = <int>{};
    for (var round = 0; round < 5; round++) {
      final planned = [for (var i = 0; i < 4; i++) pos + i];
      // only the first two of this round are shown before the next refresh
      final saved = [for (final seq in planned) [seq, seq < pos + 2 ? 100 : 9000]];
      pos = nextRotationSeq(pos, saved, 1000);
      for (final seq in planned.take(2)) {
        expect(shown.add(seq), isTrue, reason: 'card $seq shown twice');
      }
    }
  });
}
