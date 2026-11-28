import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/prayer/prayer_ui.dart';
import 'package:quran_app/prayer/settings.dart';
import 'package:quran_app/theme.dart';

void main() {
  testWidgets('city sheet opens like the real app', (tester) async {
    tester.view.physicalSize = const Size(780, 1500);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      builder: (context, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
      home: const Scaffold(body: PrayerScreen(autoStart: false)),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.bySemanticsLabel('اختر مدينة'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('القاهرة'), findsWidgets);
    await tester.pumpWidget(const SizedBox());
  });
}
