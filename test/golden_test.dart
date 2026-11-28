import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:quran_app/radio/radio_controller.dart';
import 'package:quran_app/radio/radio_screen.dart';
import 'package:quran_app/radio/stations.dart';
import 'package:quran_app/theme.dart';

class FakeRadio extends ChangeNotifier implements RadioController {
  int idx = 0;
  @override
  AudioPlayer get player => throw UnimplementedError();
  @override
  void release() {}
  RadioStatus st = RadioStatus.playing;
  @override
  Station get station => kStations[idx];
  @override
  int get stationIndex => idx;
  @override
  RadioStatus get status => st;
  @override
  double get volume => 0.7;
  @override
  bool get isPlaying => st == RadioStatus.playing;
  @override
  bool get isWanted => st == RadioStatus.playing;
  @override
  bool get wantsPlaying => st == RadioStatus.playing || st == RadioStatus.loading;
  @override
  Future<void> selectStation(int i) async {
    idx = i % 2;
    notifyListeners();
  }
  @override
  Future<void> next() => selectStation(idx + 1);
  @override
  Future<void> previous() => selectStation(idx + 1);
  @override
  Future<void> toggle() async {
    st = isPlaying ? RadioStatus.paused : RadioStatus.playing;
    notifyListeners();
  }
  Duration? sleep;
  @override
  Duration? get sleepRemaining => sleep;
  @override
  void startSleepTimer(Duration d) {
    sleep = d;
    notifyListeners();
  }
  @override
  void cancelSleepTimer() {
    sleep = null;
    notifyListeners();
  }
  @override
  Future<void> play() async {}
  @override
  Future<void> pause() async {}
  @override
  Future<void> setVolume(double v) async {}
}

void main() {
  testWidgets('radio screen golden + interaction', (tester) async {
    final loader = FontLoader('NotoSansArabic');
    for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
      loader.addFont(Future.value(
          ByteData.view(File('assets/fonts/NotoSansArabic-$w.ttf').readAsBytesSync().buffer)));
    }
    await loader.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.view(File('/home/sandbox/sdk/flutter/bin/cache/dart-sdk/bin/resources/devtools/assets/fonts/MaterialIcons-Regular.otf').readAsBytesSync().buffer)));
    await icons.load();
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final c = FakeRadio();
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      builder: (ctx, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
      home: RadioScreen(controller: c, dateText: 'السبت ١٨ جمادى الآخرة ١٤٤٨\n٢٨ نوفمبر ٢٠٢٦'),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(find.byType(RadioScreen), matchesGoldenFile('radio_playing.png'));
    await tester.pump(const Duration(milliseconds: 350));
    await expectLater(find.byType(RadioScreen), matchesGoldenFile('radio_playing_b.png'));
    await tester.pump(const Duration(milliseconds: 350));
    await expectLater(find.byType(RadioScreen), matchesGoldenFile('radio_playing_c.png'));
    await tester.tap(find.text('السعودية').first);
    await tester.pump(const Duration(milliseconds: 400));
    expect(c.idx, 1);
    expect(find.textContaining('من السعودية'), findsOneWidget);
    c.st = RadioStatus.retrying;
    c.notifyListeners();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('جاري إعادة المحاولة'), findsOneWidget);
    // Sleep timer sheet.
    await tester.tap(find.bySemanticsLabel('مؤقت الإيقاف'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('٣٠ دقيقة'), findsOneWidget);
    await tester.tap(find.text('٣٠ دقيقة'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 600));
    expect(c.sleep, const Duration(minutes: 30));
    expect(find.textContaining('سيتوقف بعد'), findsOneWidget);
    await expectLater(find.byType(RadioScreen), matchesGoldenFile('radio_timer.png'));
    await tester.pumpWidget(const SizedBox());
  });
}
