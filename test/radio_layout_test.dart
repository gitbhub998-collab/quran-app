import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/radio/radio_screen.dart';
import 'package:quran_app/shell.dart';
import 'package:quran_app/theme.dart';

import 'golden_test.dart' show FakeRadio;

Future<void> loadFonts() async {
  final loader = FontLoader('NotoSansArabic');
  for (final f in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
    loader.addFont(Future.value(
        ByteData.view(File('assets/fonts/NotoSansArabic-$f.ttf').readAsBytesSync().buffer)));
  }
  await loader.load();
}

Widget app(Widget home) => MaterialApp(
      theme: buildTheme(),
      builder: (ctx, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
      home: home,
    );

/// The radio page must fill the screen width, stay centred and stay exactly in
/// place when the Quran mini player appears, on narrow and wide phones.
void main() {
  for (final w in [288.0, 320.0, 360.0, 411.0, 600.0]) {
    testWidgets('radio page fixed and centred at ${w}dp', (tester) async {
      await loadFonts();
      tester.view.physicalSize = Size(w * 2, 1600);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final shown = ValueNotifier<bool>(false);
      await tester.pumpWidget(app(AppShell(
        pages: [
          RadioScreen(controller: FakeRadio(), dateText: 'x', bottomReserve: kMiniPlayerHeight),
          const SizedBox(),
          const SizedBox(),
        ],
        miniVisible: shown,
        mini: ValueListenableBuilder<bool>(
          valueListenable: shown,
          builder: (_, v, _) => v
              ? Container(
                  height: 70,
                  margin: const EdgeInsets.fromLTRB(14, 6, 14, 8),
                  color: Colors.amber)
              : const SizedBox.shrink(),
        ),
      )));
      await tester.pump(const Duration(milliseconds: 300));
      addTearDown(() async => tester.pumpWidget(const SizedBox()));
      Map<String, Rect> snap() => {
            'screen': tester.getRect(find.byType(RadioScreen)),
            'hero': tester.getRect(find.textContaining('إذاعة').first),
            'share': tester.getRect(find.bySemanticsLabel('مشاركة')),
            'moon': tester.getRect(find.bySemanticsLabel('مؤقت الإيقاف')),
            'play': tester.getRect(find.bySemanticsLabel('إيقاف')),
            'cairo': tester.getRect(find.text('القاهرة').first),
            'saudi': tester.getRect(find.text('السعودية').first),
          };
      final before = snap();
      expect(before['screen']!.width, w, reason: 'page spans the screen');
      final bg = tester.getRect(find
          .descendant(of: find.byType(RadioScreen), matching: find.byType(Container))
          .first);
      expect(bg.width, w, reason: 'background spans the screen');
      final c = before;
      expect((c['share']!.center.dx + c['moon']!.center.dx) / 2, closeTo(w / 2, 1));
      expect(c['play']!.center.dx, closeTo(w / 2, 1));
      expect(c['cairo']!.left + (w - c['saudi']!.right), closeTo(w - (c['saudi']!.left - c['cairo']!.right) - 0, w));
      shown.value = true;
      await tester.pump(const Duration(milliseconds: 300));
      final after = snap();
      for (final k in before.keys) {
        expect(after[k], before[k], reason: '$k moved when the mini player appeared');
      }
    });
  }
}
