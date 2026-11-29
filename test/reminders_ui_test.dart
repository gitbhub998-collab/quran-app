import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/reminders/reminders_ui.dart';
import 'package:quran_app/reminders/settings.dart';
import 'package:quran_app/theme.dart';

void main() {
  testWidgets('reminders screen: controls change the settings', (tester) async {
    final l = FontLoader('NotoSansArabic');
    for (final f in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
      l.addFont(Future.value(
          ByteData.view(File('assets/fonts/NotoSansArabic-$f.ttf').readAsBytesSync().buffer)));
    }
    await l.load();
    final root = Platform.environment['FLUTTER_ROOT'] ?? '${Platform.environment['HOME']}/sdk/flutter';
    final mi = File('$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    if (mi.existsSync()) {
      final m = FontLoader('MaterialIcons')
        ..addFont(Future.value(ByteData.view(mi.readAsBytesSync().buffer)));
      await m.load();
    }
    tester.view.physicalSize = const Size(720, 3000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      builder: (ctx, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
      home: RepaintBoundary(key: key, child: const RemindersScreen(autoStart: false)),
    ));
    await tester.pump();
    final s = ReminderSettings.shared;
    expect(s.intervalSec, 3600);
    await tester.tap(find.bySemanticsLabel('ساعتان').first);
    await tester.pump();
    expect(s.intervalSec, 7200);
    await tester.tap(find.bySemanticsLabel('زيادة المدة'));
    await tester.pump();
    expect(s.intervalSec, 8100);
    await tester.tap(find.bySemanticsLabel('إنقاص المدة'));
    await tester.tap(find.bySemanticsLabel('إنقاص المدة'));
    await tester.pump();
    expect(s.intervalSec, 6300);
    expect(find.textContaining('دقيقة'), findsWidgets);
    expect(s.quietOn, isTrue);
    await tester.tap(find.byType(Switch).at(1));
    await tester.pump();
    expect(s.quietOn, isFalse);
    await tester.tap(find.bySemanticsLabel('شربت كوب'));
    await tester.tap(find.bySemanticsLabel('شربت كوب'));
    await tester.pump();
    expect(s.todayCount, 2);
    await tester.tap(find.bySemanticsLabel('تراجع'));
    await tester.pump();
    expect(s.todayCount, 1);
    await tester.tap(find.bySemanticsLabel('زيادة الهدف'));
    await tester.pump();
    expect(s.waterGoal, 9);
    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 1);
      final d = await img.toByteData(format: ui.ImageByteFormat.png);
      Directory('build/ui').createSync(recursive: true);
      File('build/ui/reminders.png').writeAsBytesSync(d!.buffer.asUint8List());
    });
  });
}
