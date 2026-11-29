import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/alarm/alarm.dart';
import 'package:quran_app/reminders/settings.dart';
import 'package:quran_app/settings/settings_screen.dart';
import 'package:quran_app/theme.dart';
import 'package:quran_app/ui_kit.dart';

import 'reminders_ui_test.dart' show loadFonts;

void main() {
  testWidgets('settings tab: every control changes its setting, text is Arabic and big', (tester) async {
    await loadFonts();
    tester.view.physicalSize = const Size(780, 9600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      builder: (ctx, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
      home: RepaintBoundary(key: key, child: const Scaffold(body: SettingsScreen(autoStart: false))),
    ));
    await tester.pump();
    final s = ReminderSettings.shared;
    final a = AlarmStore.shared;

    await tester.tap(find.bySemanticsLabel('ساعتان').first);
    await tester.pump();
    expect(s.intervalSec, 7200);
    await tester.tap(find.bySemanticsLabel('زيادة المدة'));
    await tester.pump();
    expect(s.intervalSec, 8100);
    await tester.tap(find.bySemanticsLabel('تذكير ذكر'));
    await tester.pump();
    expect(s.kinds, [true, false, true]);
    await tester.tap(find.byWidgetPredicate((w) => w is WqSwitch && w.label == 'ساعات الهدوء'));
    await tester.pump();
    expect(s.quietOn, isFalse);
    await tester.tap(find.bySemanticsLabel('زيادة الهدف'));
    await tester.pump();
    expect(s.waterGoal, 9);
    await tester.tap(find.byWidgetPredicate((w) => w is WqSwitch && w.label == 'تفعيل قيام الليل'));
    await tester.pump();
    expect(a.qiyamOn, isTrue);
    await tester.tap(find.byWidgetPredicate((w) => w is WqSwitch && w.label == 'تفعيل راحة العين'));
    await tester.pump();
    expect(a.eyeOn, isTrue);

    // all sections are there, in one place each
    for (final t in [
      'التذكيرات', 'ساعات الهدوء', 'شرب الماء', 'الصلاة', 'تذكيرات إضافية',
      'الإشعارات والتنبيهات', 'حول التطبيق', 'المطوّر', 'بلال محمد يسري',
    ]) {
      expect(find.text(t), findsWidgets, reason: t);
    }
    expect(find.textContaining('المنشاوي'), findsNothing);

    // Arabic digits and Arabic words only, nothing small
    final bad = <String>[];
    for (final w in tester.widgetList<Text>(find.byType(Text))) {
      final t = w.data ?? '';
      if (RegExp(r'[A-Za-z0-9]').hasMatch(t)) bad.add('latin: $t');
      final fs = w.style?.fontSize;
      if (fs != null && fs < 17) bad.add('small $fs: $t');
    }
    expect(bad, isEmpty);

    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 0.6);
      final d = await img.toByteData(format: ui.ImageByteFormat.png);
      Directory('build/ui').createSync(recursive: true);
      File('build/ui/settings.png').writeAsBytesSync(d!.buffer.asUint8List());
    });
  });
}
