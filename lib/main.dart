import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter/services.dart';
import 'package:just_audio_background/just_audio_background.dart';

import 'radio/radio_controller.dart';
import 'reciters/quran_controller.dart';
import 'reminders/service.dart';
import 'shell.dart';
import 'theme.dart';

/// The picture the system shows behind the media controls: a plain emerald
/// field with the logo in the middle, so the card stays tidy.
Future<Uint8List> buildMediaArt() async {
  // Wide emerald field with the logo exactly in the middle: a square thumbnail
  // (crop from the middle) shows the whole logo centred, and a wide card shows it neat.
  const w = 1000.0, h = 625.0;
  final data = await rootBundle.load('assets/art/logo.jpg');
  final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
  final logo = (await codec.getNextFrame()).image;
  final rec = ui.PictureRecorder();
  final c = Canvas(rec, const Rect.fromLTWH(0, 0, w, h));
  c.drawRect(
    const Rect.fromLTWH(0, 0, w, h),
    Paint()
      ..shader = ui.Gradient.linear(const Offset(0, 0), const Offset(w, h), const [
        Color(0xFF0A3D31),
        Color(0xFF0F5A45),
      ]),
  );
  const side = 400.0;
  const dst = Rect.fromLTWH((w - side) / 2, (h - side) / 2, side, side);
  c.save();
  c.clipRRect(RRect.fromRectAndRadius(dst, const Radius.circular(72)));
  c.drawImageRect(
    logo,
    Rect.fromLTWH(0, 0, logo.width.toDouble(), logo.height.toDouble()),
    dst,
    Paint()..filterQuality = FilterQuality.high,
  );
  c.restore();
  c.drawRRect(
    RRect.fromRectAndRadius(dst, const Radius.circular(72)),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..color = const Color(0xFFE8C766),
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
