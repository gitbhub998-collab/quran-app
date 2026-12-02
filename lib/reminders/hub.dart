import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Color;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

import '../alarm/alarm.dart';
import 'settings.dart';

/// Notification ids: prayer 1000-1999, water 2000-2499, water progress 2500,
/// verse/dhikr/dua 3000-3999.
const int kWaterBase = 2000, kWaterProgressId = 2500, kRotationBase = 3000;
const String kVerseChannel = 'wastaqim_rotation_v1';
const String kWaterChannel = 'wastaqim_water_v1';
const String kActionDrink = 'drink', kActionSnooze = 'snooze';

/// One plugin object shared by prayer, rotation and water, with one set of
/// callbacks (a second initialize would replace the first one's).
class NotificationHub {
  static final FlutterLocalNotificationsPlugin plugin = FlutterLocalNotificationsPlugin();
  // One shared start-up. Two callers at the same time (for example the app
  // start and a reschedule) wait for the same future instead of initialising
  // the plugin twice. A failed start is forgotten so the next call tries again.
  static Future<void>? _initFuture;

  static Future<void> init() {
    return _initFuture ??= _init().catchError((Object e) {
      _initFuture = null;
      throw e;
    });
  }

  static Future<void> _init() async {
    await plugin.initialize(
      const InitializationSettings(android: AndroidInitializationSettings('ic_stat_radio')),
      onDidReceiveNotificationResponse: onNotificationResponse,
      onDidReceiveBackgroundNotificationResponse: onNotificationResponse,
    );
    final a = plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await a?.createNotificationChannel(const AndroidNotificationChannel(
      kVerseChannel,
      'آية وذكر ودعاء',
      description: 'تذكير بالتناوب: آية ثم ذكر ثم دعاء',
      importance: Importance.high,
    ));
    await a?.createNotificationChannel(const AndroidNotificationChannel(
      kWaterChannel,
      'شرب الماء',
      description: 'تذكير بشرب الماء',
      importance: Importance.high,
    ));
  }

  /// The card picture only when its file is really there and not empty. Without
  /// it the notification falls back to plain text that holds the whole message.
  static String? okPic(String? p) {
    if (p == null) return null;
    try {
      final f = File(p);
      return f.existsSync() && f.lengthSync() > 0 ? p : null;
    } catch (_) {
      return null;
    }
  }

  /// The picture is always passed by file path: passing the picture bytes made
  /// the scheduling call too big for Android (TransactionTooLarge), so [inline]
  /// is kept only so the callers stay as they are and is ignored.
  static AndroidBitmap<Object> _bitmap(String path, bool inline) => FilePathAndroidBitmap(path);

  static Future<AndroidScheduleMode> scheduleMode({bool alarm = false}) async {
    final a = plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    final exact = await a?.canScheduleExactNotifications() ?? false;
    if (exact && alarm) return AndroidScheduleMode.alarmClock;
    return exact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;
  }

  static NotificationDetails rotationDetails(String? pic, String title, String body, String source,
      {bool inline = false}) {
    final shown = okPic(pic);
    return NotificationDetails(
      android: AndroidNotificationDetails(
        kVerseChannel,
        'آية وذكر ودعاء',
        channelDescription: 'تذكير بالتناوب: آية ثم ذكر ثم دعاء',
        importance: Importance.high,
        priority: Priority.high,
        icon: 'ic_stat_radio',
        color: const Color(0xFF0F6A50),
        styleInformation: shown == null
            ? BigTextStyleInformation(body, contentTitle: title, summaryText: source)
            : BigPictureStyleInformation(
                _bitmap(shown, inline),
                hideExpandedLargeIcon: true,
                contentTitle: title,
                summaryText: source,
              ),
      ),
    );
  }

  static NotificationDetails waterDetails(String? pic, String title, String body,
      {bool actions = true, bool quiet = false, bool inline = false}) {
    final shown = okPic(pic);
    return NotificationDetails(
      android: AndroidNotificationDetails(
        kWaterChannel,
        'شرب الماء',
        channelDescription: 'تذكير بشرب الماء',
        importance: Importance.high,
        priority: Priority.high,
        icon: 'ic_stat_radio',
        color: const Color(0xFF0F6A50),
        onlyAlertOnce: quiet,
        playSound: !quiet,
        enableVibration: !quiet,
        styleInformation: shown == null
            ? BigTextStyleInformation(body, contentTitle: title)
            : BigPictureStyleInformation(
                _bitmap(shown, inline),
                hideExpandedLargeIcon: true,
                contentTitle: title,
                summaryText: body,
              ),
        actions: actions
            ? const [
                AndroidNotificationAction(kActionDrink, 'شربت', showsUserInterface: false, cancelNotification: true),
                AndroidNotificationAction(kActionSnooze, 'ذكّرني بعد ١٥ دقيقة',
                    showsUserInterface: false, cancelNotification: true),
              ]
            : null,
      ),
    );
  }

  static Future<void> zoned(int id, String title, String body, DateTime when,
      NotificationDetails d, {String? payload, bool alarm = false}) async {
    final mode = await scheduleMode(alarm: alarm);
    await plugin.zonedSchedule(
      id,
      title,
      body,
      tz.TZDateTime.from(when.toUtc(), tz.UTC),
      d,
      androidScheduleMode: mode,
      payload: payload,
    );
  }
}

/// Runs for taps and for the "drank" and "remind me later" buttons, also when
/// the app is closed (a separate isolate, so it only uses saved settings).
@pragma('vm:entry-point')
Future<void> onNotificationResponse(NotificationResponse r) async {
  // ignore: avoid_print
  print('wq_action start: ${r.actionId} ${r.notificationResponseType}');
  try {
    if (r.actionId == kActionDrink) {
      final n = await WaterActions.drink();
      // ignore: avoid_print
      print('wq_action drink ok: $n');
    } else if (r.actionId == kActionSnooze) {
      await WaterActions.snooze(r.payload);
      // ignore: avoid_print
      print('wq_action snooze ok');
    } else if (r.actionId == kRingSnooze) {
      await AlarmActions.snooze(r.payload);
      // ignore: avoid_print
      print('wq_action ring snooze ok');
    } else if (r.actionId == kRingStop) {
      // ignore: avoid_print
      print('wq_action ring stop ok');
    } else if ((r.actionId ?? '').isEmpty && (r.payload ?? '').startsWith('ring:')) {
      kRingTap.value = r.payload;
    }
  } catch (e, st) {
    // ignore: avoid_print
    print('wq_action error: $e $st');
  }
}

class WaterActions {
  /// Files made at scheduling time: key -> path, saved as JSON.
  static Future<Map<String, dynamic>> _files(SharedPreferences p) async =>
      (jsonDecode(p.getString('rm_water_files') ?? '{}') as Map).cast<String, dynamic>();

  /// Adds a cup (also used by the in-app button through [ReminderSettings]).
  static Future<int> drink() async {
    await NotificationHub.init();
    final p = await SharedPreferences.getInstance();
    await p.reload();
    final today = dayKey(DateTime.now());
    var count = p.getInt('rm_water_count') ?? 0;
    if ((p.getString('rm_water_day') ?? '') != today) count = 0;
    final goal = p.getInt('rm_water_goal') ?? 8;
    count += 1;
    await p.setString('rm_water_day', today);
    await p.setInt('rm_water_count', count);
    await postProgress(count, goal, p);
    return count;
  }

  static Future<void> postProgress(int count, int goal, SharedPreferences p) async {
    final files = await _files(p);
    final reached = count >= goal;
    final key = reached ? 'goal' : 'n$count';
    final pic = files[key] as String?;
    final ok = pic != null && File(pic).existsSync();
    final title = reached ? 'وصلت لهدفك اليوم' : 'تم تسجيل كوب';
    final body = '${arDigits(count)} من ${arDigits(goal)} أكواب';
    await NotificationHub.plugin.show(
      kWaterProgressId,
      title,
      body,
      NotificationHub.waterDetails(ok ? pic : null, title, body, actions: false, quiet: true),
    );
    if (reached) {
      // Goal done: no more reminders today.
      final pending = await NotificationHub.plugin.pendingNotificationRequests();
      final slots = (jsonDecode(p.getString('rm_water_slots') ?? '[]') as List).cast<List>();
      final todayLocal = DateTime.now();
      for (final s in slots) {
        final id = s[0] as int;
        final when = DateTime.fromMillisecondsSinceEpoch(s[1] as int);
        if (dayKey(when) == dayKey(todayLocal) && pending.any((x) => x.id == id)) {
          await NotificationHub.plugin.cancel(id);
        }
      }
    }
  }

  /// Another reminder in 15 minutes, with the same picture.
  static Future<void> snooze(String? pic) async {
    await NotificationHub.init();
    const title = 'وقت كوب ماء';
    const body = 'تذكير بعد تأجيل قصير';
    final ok = pic != null && pic.isNotEmpty && File(pic).existsSync();
    await NotificationHub.zoned(
      kWaterProgressId + 1,
      title,
      body,
      DateTime.now().add(Duration(seconds: kTestIntervalSeconds > 0 ? 20 : 900)),
      NotificationHub.waterDetails(ok ? pic : null, title, body),
      payload: pic,
    );
  }
}
