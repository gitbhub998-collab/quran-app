import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter/services.dart';
import 'package:just_audio_background/just_audio_background.dart';

import 'background_refresh.dart';
import 'diagnostics/error_log.dart';
import 'radio/radio_controller.dart';
import 'reciters/quran_controller.dart';
import 'refresh_alerts.dart';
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
  runZonedGuarded(() async {
    WidgetsFlutterBinding.ensureInitialized();
    ErrorLog.install();
    await JustAudioBackground.init(
      androidNotificationChannelId: 'com.belal.quran_app.audio',
      androidNotificationChannelName: 'التشغيل',
      androidNotificationOngoing: true,
      androidNotificationIcon: 'drawable/ic_stat_radio',
    );
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: AppColors.emeraldDark,
      systemNavigationBarIconBrightness: Brightness.light,
    ));
    runApp(const QuranApp());
    // Heavy work waits until the first frame is on screen.
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_startInBackground()));
  }, (error, stack) => ErrorLog.record(error, stack, context: 'zone'));
}

/// Work that is not needed to show the first screen: the media picture and the
/// rebuild of the reminders, which renders the cards. It runs a moment after
/// the first frame, so the app opens without waiting for it.
Future<void> _startInBackground() async {
  await Future<void>.delayed(const Duration(milliseconds: 800));
  try {
    final dir = await getApplicationSupportDirectory();
    final f = File('${dir.path}/notification_art.png');
    await f.writeAsBytes(await buildMediaArt(), flush: true);
    RadioController.artUri = Uri.file(f.path);
    QuranController.artUri = Uri.file(f.path);
  } catch (e, s) {
    ErrorLog.record(e, s, context: 'media art');
  }
  // Keep the reminders scheduled (also after the app was closed for days).
  // Done at most every three hours, see refreshAlertsIfDue.
  try {
    await refreshAlertsIfDue();
  } catch (e, s) {
    ErrorLog.record(e, s, context: 'refresh');
  }
  // The same check also runs in the background about every six hours, so the
  // reminders stay topped up when the app is not opened for days.
  try {
    await startBackgroundRefresh();
  } catch (e, s) {
    ErrorLog.record(e, s, context: 'background schedule');
  }
}

class QuranApp extends StatelessWidget {
  const QuranApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'واستقم',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      builder: (context, child) => UiScale(child: Directionality(textDirection: TextDirection.rtl, child: child!)),
      home: const AppShell(),
    );
  }
}

/// Draws the whole app a little smaller than the system default, so the
/// elements and the text are not oversized on phones. The app lays itself out
/// in a slightly bigger space and is then scaled down, so every size keeps its
/// proportions. The system font size is honoured, kept between these limits so
/// large phone font settings stay readable without breaking the layouts.
const double kUiScale = 0.8;
const double kMinTextScale = 0.85;
const double kMaxTextScale = 1.3;

class UiScale extends StatelessWidget {
  const UiScale({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    const s = kUiScale;
    final sys = mq.textScaler.scale(10) / 10;
    final data = mq.copyWith(
      size: mq.size / s,
      padding: mq.padding / s,
      viewPadding: mq.viewPadding / s,
      viewInsets: mq.viewInsets / s,
      systemGestureInsets: mq.systemGestureInsets / s,
      textScaler: TextScaler.linear(sys.clamp(kMinTextScale, kMaxTextScale).toDouble()),
    );
    // The outer box keeps the real screen size and lets the bigger layout
    // overflow it; the scaled layout is what receives the touches, so the
    // touch point is mapped back before it is tested against it.
    return ClipRect(
      child: OverflowBox(
        alignment: Alignment.topLeft,
        minWidth: data.size.width,
        maxWidth: data.size.width,
        minHeight: data.size.height,
        maxHeight: data.size.height,
        child: Transform.scale(
          scale: s,
          alignment: Alignment.topLeft,
          child: MediaQuery(data: data, child: child),
        ),
      ),
    );
  }
}
