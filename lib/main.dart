import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter/services.dart';
import 'package:just_audio_background/just_audio_background.dart';

import 'alarm/alarm.dart';
import 'radio/radio_controller.dart';
import 'reciters/quran_controller.dart';
import 'reminders/service.dart';
import 'shell.dart';
import 'theme.dart';

/// The picture the system shows with the media controls: the plain square
/// logo, nothing added, so the phone uses its own standard player layout.
Future<Uint8List> buildMediaArt() async {
  const w = 600.0, h = 600.0;
  final data = await rootBundle.load('assets/art/logo.jpg');
  final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
  final logo = (await codec.getNextFrame()).image;
  final rec = ui.PictureRecorder();
  final c = Canvas(rec, const Rect.fromLTWH(0, 0, w, h));
  c.drawImageRect(
    logo,
    Rect.fromLTWH(0, 0, logo.width.toDouble(), logo.height.toDouble()),
    const Rect.fromLTWH(0, 0, w, h),
    Paint()..filterQuality = FilterQuality.high,
  );
  final img = await rec.endRecording().toImage(w.toInt(), h.toInt());
  final png = await img.toByteData(format: ui.ImageByteFormat.png);
  return png!.buffer.asUint8List();
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await JustAudioBackground.init(
    androidNotificationChannelId: 'com.belal.quran_app.audio',
    androidNotificationChannelName: 'التشغيل',
    androidNotificationOngoing: true,
    androidNotificationIcon: 'drawable/ic_stat_radio',
  );
  try {
    final dir = await getApplicationSupportDirectory();
    final f = File('${dir.path}/notification_art.png');
    await f.writeAsBytes(await buildMediaArt(), flush: true);
    RadioController.artUri = Uri.file(f.path);
    QuranController.artUri = Uri.file(f.path);
  } catch (_) {}
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: AppColors.emeraldDark,
    systemNavigationBarIconBrightness: Brightness.light,
  ));
  runApp(const QuranApp());
  // Keep the reminders scheduled (also after the app was closed for days).
  unawaited(ReminderService.shared.reschedule());
  unawaited(AlarmService.rescheduleAll());
}

class QuranApp extends StatelessWidget {
  const QuranApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'واستقم',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      builder: (context, child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
      home: const AppShell(),
    );
  }
}
