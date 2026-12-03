import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../diagnostics/error_log.dart';
import '../reminders/hub.dart';
import '../reminders/settings.dart';
import '../schedule_lock.dart';
import 'budget.dart';

/// Notification ids: my reminders 4000-4499 (two per reminder), qiyam 4500-4599,
/// eye rest 4600-4699, alarm test 4790. A snoozed alarm uses kSnoozeBase plus
/// the id of the alarm it came from, so the ids never collide.
const int kUserBase = 4000, kQiyamBase = 4500, kEyeBase = 4600, kRingTestId = 4790;
const int kSnoozeBase = 5000;
const String kRingPhone = 'wq_alarm_phone_v1';
const String kRingQiyam = 'wq_alarm_qiyam_v1';
const String kUserChannel = 'wastaqim_user_v1';
const String kEyeChannel = 'wastaqim_eye_v1';
const String kRingStop = 'ring_stop', kRingSnooze = 'ring_snooze';

/// Emulator test copy only: the "pick a tone" button makes a short beep file
/// instead of opening the file picker, so the import can be tested unattended.
const bool kTestTone = bool.fromEnvironment('TEST_TONE');

/// Set when the user taps a ringing alarm (or the phone opens the app on it).
final ValueNotifier<String?> kRingTap = ValueNotifier<String?>(null);

/// How one alarm rings: sound, and how long a snooze lasts.
class RingConfig {
  RingConfig({this.ring = true, this.tone = 'phone', this.uri = '', this.toneName = '', this.snoozeMin = 10});
  bool ring;
  String tone; // phone | qiyam | file
  String uri; // content address of the file tone
  String toneName;
  int snoozeMin;

  Map<String, dynamic> toJson() =>
      {'ring': ring, 'tone': tone, 'uri': uri, 'name': toneName, 'snooze': snoozeMin};

  factory RingConfig.fromJson(Map m) => RingConfig(
        ring: (m['ring'] as bool?) ?? true,
        tone: (m['tone'] as String?) ?? 'phone',
        uri: (m['uri'] as String?) ?? '',
        toneName: (m['name'] as String?) ?? '',
        snoozeMin: (m['snooze'] as int?) ?? 10,
      );

  RingConfig copy() =>
      RingConfig(ring: ring, tone: tone, uri: uri, toneName: toneName, snoozeMin: snoozeMin);
}

class UserReminder {
  UserReminder({required this.id, required this.title, required this.whenMs, this.advanceMin = 0, RingConfig? ring})
      : ring = ring ?? RingConfig(ring: false);
  String id;
  String title;
  int whenMs;
  int advanceMin; // 0 means none
  RingConfig ring;

  DateTime get when => DateTime.fromMillisecondsSinceEpoch(whenMs);

  Map<String, dynamic> toJson() =>
      {'id': id, 'title': title, 'when': whenMs, 'adv': advanceMin, 'ring': ring.toJson()};

  factory UserReminder.fromJson(Map m) => UserReminder(
        id: m['id'] as String,
        title: m['title'] as String,
        whenMs: m['when'] as int,
        advanceMin: (m['adv'] as int?) ?? 0,
        ring: RingConfig.fromJson((m['ring'] as Map?) ?? const {}),
      );
}

/// What a ringing notification carries, so stop and snooze work even when the
/// app is closed.
class RingInfo {
  RingInfo(this.id, this.title, this.body, this.cfg, {int? origin}) : origin = origin ?? id;
  final int id;
  // The id of the original alarm; a snooze of a snooze keeps it.
  final int origin;
  final String title, body;
  final RingConfig cfg;

  String encode() =>
      'ring:${jsonEncode({'id': id, 'o': origin, 't': title, 'b': body, 'c': cfg.toJson()})}';

  static RingInfo? parse(String? payload) {
    if (payload == null || !payload.startsWith('ring:')) return null;
    try {
      final m = jsonDecode(payload.substring(5)) as Map;
      final id = m['id'] as int;
      return RingInfo(id, m['t'] as String, m['b'] as String,
          RingConfig.fromJson((m['c'] as Map?) ?? const {}), origin: (m['o'] as int?) ?? id);
    } catch (_) {
      return null;
    }
  }
}

/// Everything about my reminders, qiyam and eye rest, saved on the phone.
class AlarmStore extends ChangeNotifier {
  AlarmStore._();
  static final AlarmStore shared = AlarmStore._();

  SharedPreferences? _p;
  bool loaded = false;

  List<UserReminder> reminders = [];
  bool qiyamOn = false;
  int qiyamMin = 3 * 60 + 30;
  RingConfig qiyamRing = RingConfig(tone: 'qiyam');
  bool eyeOn = false;

  Future<void> load() async {
    final p = _p = await SharedPreferences.getInstance();
    await p.reload();
    try {
      final list = jsonDecode(p.getString('wq_user_rm') ?? '[]') as List;
      // One damaged entry is skipped on its own; the other reminders are kept.
      reminders = [];
      for (final m in list) {
        try {
          reminders.add(UserReminder.fromJson(m as Map));
        } catch (_) {}
      }
    } catch (_) {
      reminders = [];
    }
    qiyamOn = p.getBool('wq_qiyam_on') ?? false;
    qiyamMin = p.getInt('wq_qiyam_min') ?? 3 * 60 + 30;
    try {
      final q = p.getString('wq_qiyam_ring');
      qiyamRing = q == null ? RingConfig(tone: 'qiyam') : RingConfig.fromJson(jsonDecode(q) as Map);
    } catch (_) {
      qiyamRing = RingConfig(tone: 'qiyam');
    }
    qiyamRing.ring = true;
    eyeOn = p.getBool('wq_eye_on') ?? false;
    loaded = true;
    notifyListeners();
  }

  Future<void> _save() async {
    final p = _p;
    if (p == null) return;
    await p.setString('wq_user_rm', jsonEncode([for (final r in reminders) r.toJson()]));
    await p.setBool('wq_qiyam_on', qiyamOn);
    await p.setInt('wq_qiyam_min', qiyamMin);
    await p.setString('wq_qiyam_ring', jsonEncode(qiyamRing.toJson()));
    await p.setBool('wq_eye_on', eyeOn);
  }

  Future<void> update(void Function(AlarmStore s) change) async {
    change(this);
    notifyListeners();
    await _save();
  }
}

/// Channels, scheduling and the stop / snooze buttons of the alarms.
class AlarmService {
  static String channelFor(RingConfig c) {
    if (c.tone == 'qiyam') return kRingQiyam;
    if (c.tone == 'file' && c.uri.isNotEmpty) return 'wq_alarm_f_${c.uri.hashCode.toUnsigned(32)}';
    return kRingPhone;
  }

  static AndroidNotificationSound? _soundFor(RingConfig c) {
    if (c.tone == 'qiyam') return const RawResourceAndroidNotificationSound('qiyam');
    if (c.tone == 'file' && c.uri.isNotEmpty) return UriAndroidNotificationSound(c.uri);
    return const UriAndroidNotificationSound('content://settings/system/alarm_alert');
  }

  /// A channel keeps the sound it was made with, so every tone has its own.
  static Future<void> ensureChannel(RingConfig c) async {
    await NotificationHub.init();
    final a = NotificationHub.plugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    await a?.createNotificationChannel(AndroidNotificationChannel(
      channelFor(c),
      c.tone == 'qiyam' ? 'منبه قيام الليل' : (c.tone == 'file' ? 'منبه بنغمتك' : 'منبه بنغمة الهاتف'),
      description: 'ينبّهك كالمنبه حتى لو كان الهاتف صامتًا',
      importance: Importance.max,
      playSound: true,
      sound: _soundFor(c),
      enableVibration: true,
      audioAttributesUsage: AudioAttributesUsage.alarm,
    ));
  }

  static Future<void> ensureBasicChannels() async {
    await NotificationHub.init();
    final a = NotificationHub.plugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    await a?.createNotificationChannel(const AndroidNotificationChannel(
      kUserChannel,
      'تذكيراتي',
      description: 'تذكيرات كتبتها بنفسك',
      importance: Importance.high,
    ));
    await a?.createNotificationChannel(const AndroidNotificationChannel(
      kEyeChannel,
      'راحة العين',
      description: 'تذكير بإراحة عينيك',
      importance: Importance.high,
    ));
  }

  static NotificationDetails ringDetails(RingConfig c) => NotificationDetails(
        android: AndroidNotificationDetails(
          channelFor(c),
          'منبه',
          channelDescription: 'ينبّهك كالمنبه حتى لو كان الهاتف صامتًا',
          importance: Importance.max,
          priority: Priority.max,
          category: AndroidNotificationCategory.alarm,
          fullScreenIntent: true,
          audioAttributesUsage: AudioAttributesUsage.alarm,
          // 4 = insistent: the sound repeats until the notification is dismissed.
          additionalFlags: Int32List.fromList(<int>[4]),
          ongoing: true,
          autoCancel: false,
          timeoutAfter: 180000,
          visibility: NotificationVisibility.public,
          icon: 'ic_stat_radio',
          actions: [
            const AndroidNotificationAction(kRingStop, 'إيقاف',
                showsUserInterface: false, cancelNotification: true),
            AndroidNotificationAction(kRingSnooze, 'غفوة ${arDigits(c.snoozeMin)} دقائق',
                showsUserInterface: false, cancelNotification: true),
          ],
        ),
      );

  static NotificationDetails plainDetails(String channel, String name) => NotificationDetails(
        android: AndroidNotificationDetails(
          channel,
          name,
          importance: Importance.high,
          priority: Priority.high,
          icon: 'ic_stat_radio',
        ),
      );

  static Future<void> _cancelRange(int from, int to) async {
    final pending = await NotificationHub.plugin.pendingNotificationRequests();
    for (final p in pending) {
      if (p.id >= from && p.id <= to) await NotificationHub.plugin.cancel(p.id);
    }
  }

  static String adviceText(int min) {
    if (min >= 1440) return 'بعد ${min == 1440 ? 'يوم' : '${arDigits(min ~/ 1440)} أيام'}';
    if (min >= 60) return min == 60 ? 'بعد ساعة' : 'بعد ${arDigits(min ~/ 60)} ساعات';
    return 'بعد ${arDigits(min)} دقيقة';
  }

  /// The eye-rest times: every 45 minutes between 9 and 22.
  static List<DateTime> eyeSlots(DateTime from, {int count = 40}) {
    final out = <DateTime>[];
    var t = from.add(const Duration(minutes: 45));
    while (out.length < count) {
      if (t.hour < 9) {
        t = DateTime(t.year, t.month, t.day, 9, 0);
      } else if (t.hour >= 22) {
        t = DateTime(t.year, t.month, t.day + 1, 9, 0);
      }
      out.add(t);
      t = t.add(const Duration(minutes: 45));
    }
    return out;
  }

  /// Rebuilds everything scheduled by this part. Safe to call at any time.
  static Future<void> rescheduleAll() async {
    try {
      final lock = await ScheduleLock.named('alarms');
      await lock.run(_rescheduleAll);
    } catch (e, s) {
      ErrorLog.record(e, s, context: 'alarm reschedule');
    }
  }

  static Future<void> _rescheduleAll() async {
    try {
      await NotificationHub.init();
      await ensureBasicChannels();
      final st = AlarmStore.shared;
      if (!st.loaded) await st.load();
      await _cancelRange(kUserBase, kEyeBase + 99);
      final now = DateTime.now();

      // Qiyam goes first in the alarm share (one per day), then my reminders
      // take what is left. Past reminders stay in the list but use no slots.
      final qiyam = <(int, DateTime)>[];
      if (st.qiyamOn) {
        for (var d = 0; d < 30; d++) {
          final t = DateTime(now.year, now.month, now.day + d, st.qiyamMin ~/ 60, st.qiyamMin % 60);
          if (t.isAfter(now)) qiyam.add((d, t));
        }
      }
      final qiyamCount = grantedCount(ScheduleKind.alarm, qiyam.length);
      logTrimmed(ScheduleKind.alarm, qiyam.length - qiyamCount);
      var left = kShares[ScheduleKind.alarm]! - qiyamCount;

      var slot = 0;
      var dropped = 0;
      for (final r in st.reminders) {
        if (!r.when.isAfter(now)) continue;
        final early = r.advanceMin > 0 ? r.when.subtract(Duration(minutes: r.advanceMin)) : null;
        final withEarly = early != null && early.isAfter(now);
        final need = withEarly ? 2 : 1;
        if (slot >= 200 || left < need) {
          dropped++;
          continue;
        }
        left -= need;
        final id = kUserBase + slot * 2;
        slot++;
        if (r.ring.ring) {
          await ensureChannel(r.ring);
          final info = RingInfo(id, r.title, 'حان موعد التذكير', r.ring);
          await NotificationHub.zoned(id, r.title, 'حان موعد التذكير', r.when, ringDetails(r.ring),
              payload: info.encode(), alarm: true);
        } else {
          await NotificationHub.zoned(
              id, r.title, 'حان موعد التذكير', r.when, plainDetails(kUserChannel, 'تذكيراتي'));
        }
        if (withEarly) {
          await NotificationHub.zoned(id + 1, r.title, 'تذكير ${adviceText(r.advanceMin)}', early!,
              plainDetails(kUserChannel, 'تذكيراتي'));
        }
      }
      logTrimmed(ScheduleKind.alarm, dropped);

      if (qiyamCount > 0) {
        await ensureChannel(st.qiyamRing);
        for (final (d, t) in qiyam.take(qiyamCount)) {
          final id = kQiyamBase + d;
          final info = RingInfo(id, 'قيام الليل', 'قم لتصلّي ما تيسّر لك', st.qiyamRing);
          await NotificationHub.zoned(id, 'قيام الليل', 'قم لتصلّي ما تيسّر لك', t, ringDetails(st.qiyamRing),
              payload: info.encode(), alarm: true);
        }
      }

      if (st.eyeOn) {
        final slots = eyeSlots(now);
        final eyeCount = grantedCount(ScheduleKind.eye, slots.length);
        logTrimmed(ScheduleKind.eye, slots.length - eyeCount);
        for (var i = 0; i < eyeCount; i++) {
          await NotificationHub.zoned(kEyeBase + i, 'راحة العين', 'انظر بعيدًا عشرين ثانية ثم أكمل',
              slots[i], plainDetails(kEyeChannel, 'راحة العين'));
        }
      }
    } catch (e) {
      debugPrint('alarm reschedule failed: $e');
    }
  }

  /// A real alarm a few seconds from now, with the qiyam alarm's sound choice.
  static Future<void> testRing({int seconds = 6}) async {
    await NotificationHub.init();
    final st = AlarmStore.shared;
    if (!st.loaded) await st.load();
    final cfg = st.qiyamRing.copy()..ring = true;
    await ensureChannel(cfg);
    final info = RingInfo(kRingTestId, 'منبه تجريبي', 'هكذا يرنّ المنبه', cfg);
    await NotificationHub.zoned(
        kRingTestId, 'منبه تجريبي', 'هكذا يرنّ المنبه', DateTime.now().add(Duration(seconds: seconds)),
        ringDetails(cfg),
        payload: info.encode(), alarm: true);
  }
}

/// The two buttons of a ringing alarm, also used when the app is closed.
class AlarmActions {
  /// Alarm ids are unique below 5000, so this is unique for every alarm.
  static int snoozeIdFor(int origin) => kSnoozeBase + origin;

  static Future<void> snooze(String? payload) async {
    final info = RingInfo.parse(payload);
    if (info == null) return;
    await NotificationHub.init();
    await AlarmService.ensureChannel(info.cfg);
    final id = AlarmActions.snoozeIdFor(info.origin);
    final secs = kTestIntervalSeconds > 0 ? 20 : info.cfg.snoozeMin * 60;
    final again = RingInfo(id, info.title, info.body, info.cfg, origin: info.origin);
    await NotificationHub.zoned(id, info.title, info.body, DateTime.now().add(Duration(seconds: secs)),
        AlarmService.ringDetails(info.cfg),
        payload: again.encode(), alarm: true);
  }

  static Future<void> stop(int id) async {
    await NotificationHub.init();
    await NotificationHub.plugin.cancel(id);
  }
}
