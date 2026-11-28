import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter/services.dart';
import 'package:just_audio_background/just_audio_background.dart';

import 'radio/radio_controller.dart';
import 'reciters/quran_controller.dart';
import 'shell.dart';
import 'theme.dart';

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
    final f = File('${dir.path}/notification_logo.png');
    final data = await rootBundle.load('assets/art/logo.jpg');
    await f.writeAsBytes(data.buffer.asUint8List(), flush: true);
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
}

class QuranApp extends StatelessWidget {
  const QuranApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'واستقم',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [
        DefaultMaterialLocalizations.delegate,
        DefaultWidgetsLocalizations.delegate,
      ],
      builder: (context, child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
      home: const AppShell(),
    );
  }
}
