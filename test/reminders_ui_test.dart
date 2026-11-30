import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/reminders/reminders_ui.dart';
import 'package:quran_app/reminders/settings.dart';
import 'package:quran_app/setup_screen.dart';
import 'package:quran_app/theme.dart';

Future<void> loadFonts() async {
  final l = FontLoader('NotoSansArabic');
  for (final f in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
    l.addFont(Future.value(
        ByteData.view(File('assets/fonts/NotoSansArabic-$f.ttf').readAsBytesSync().buffer)));
  }
  await l.load();
  final k = FontLoader('NotoKufi')
    ..addFont(Future.value(ByteData.view(File('assets/fonts/NotoKufiArabic-Bold.ttf').readAsBytesSync().buffer)));
  await k.load();
  final root = Platform.environment['FLUTTER_ROOT'] ?? '${Platform.environment['HOME']}/sdk/flutter';
  final mi = File('$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (mi.existsSync()) {
    final m = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.view(mi.readAsBytesSync().buffer)));
    await m.load();
  }
}

void main() {
  testWidgets('reminders tab: water buttons work, no settings left in it', (tester) async {
    await loadFonts();
    tester.view.physicalSize = const Size(780, 3400);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      builder: (ctx, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
      home: RepaintBoundary(key: key, child: const RemindersScreen(autoStart: false)),
    ));
    await tester.pump();
    expect(find.text('آية اليوم'), findsOneWidget);
    expect(find.text('الصلاة القادمة'), findsOneWidget);
    final s = ReminderSettings.shared;
    final before = s.todayCount;
    await tester.tap(find.bySemanticsLabel('شربت كوب'));
    await tester.tap(find.bySemanticsLabel('شربت كوب'));
    await tester.pump();
    expect(s.todayCount, before + 2);
    await tester.tap(find.bySemanticsLabel('تراجع'));
    await tester.pump();
    expect(s.todayCount, before + 1);
    // each setting lives in the Settings tab only
    expect(find.bySemanticsLabel('زيادة المدة'), findsNothing);
    expect(find.bySemanticsLabel('زيادة الهدف'), findsNothing);
    expect(find.textContaining('ساعات الهدوء'), findsNothing);
    expect(find.bySemanticsLabel('جرّب المنبه'), findsOneWidget);
    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 1);
      final d = await img.toByteData(format: ui.ImageByteFormat.png);
      Directory('build/cards').createSync(recursive: true);
      File('build/cards/ui_reminders.png').writeAsBytesSync(d!.buffer.asUint8List());
    });
    // reset: cancel keeps the count, confirm clears it, undo still floors at 0
    final n = s.todayCount;
    expect(n, greaterThan(0));
    await tester.tap(find.bySemanticsLabel('إعادة ضبط'));
    await tester.pumpAndSettle();
    expect(find.text('إعادة ضبط العداد'), findsOneWidget);
    await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.bySemanticsLabel('إلغاء')));
    await tester.pumpAndSettle();
    expect(s.todayCount, n);
    await tester.tap(find.bySemanticsLabel('إعادة ضبط'));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.bySemanticsLabel('إعادة ضبط')));
    await tester.pumpAndSettle();
    expect(s.todayCount, 0);
    expect(find.bySemanticsLabel('إعادة ضبط'), findsNothing);
    await tester.tap(find.bySemanticsLabel('تراجع'));
    await tester.pump();
    expect(s.todayCount, 0);
    // past the goal: still counts, shows the goal state, reset works
    for (var i = 0; i < s.waterGoal + 2; i++) {
      await tester.tap(find.bySemanticsLabel('شربت كوب'));
    }
    await tester.pump();
    expect(s.todayCount, s.waterGoal + 2);
    expect(find.text('وصلت لهدفك اليوم'), findsOneWidget);
    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 1);
      final d2 = await img.toByteData(format: ui.ImageByteFormat.png);
      File('build/cards/ui_reminders_goal.png').writeAsBytesSync(d2!.buffer.asUint8List());
    });
  });

  testWidgets('first-run setup screen: three permissions, skip button', (tester) async {
    await loadFonts();
    tester.view.physicalSize = const Size(780, 1500);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      builder: (ctx, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
      home: RepaintBoundary(key: key, child: const SetupScreen(preview: true)),
    ));
    await tester.pump();
    expect(find.text('تجهيز التذكيرات'), findsOneWidget);
    expect(find.text('الإشعارات'), findsOneWidget);
    expect(find.text('تنبيه في الوقت بالضبط'), findsOneWidget);
    expect(find.text('استثناء البطارية'), findsOneWidget);
    expect(find.bySemanticsLabel('السماح بالإشعارات'), findsOneWidget);
    expect(find.bySemanticsLabel('تخطي الآن'), findsOneWidget);
    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 1);
      final d = await img.toByteData(format: ui.ImageByteFormat.png);
      Directory('build/cards').createSync(recursive: true);
      File('build/cards/ui_setup.png').writeAsBytesSync(d!.buffer.asUint8List());
    });
  });
}
