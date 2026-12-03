import 'dart:ui' show Color;
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:geolocator/geolocator.dart';
import 'package:timezone/timezone.dart' as tz;

import '../reminders/hub.dart';
import '../schedule_lock.dart';
import 'calc.dart';
import 'cities.dart';
import 'settings.dart';

const prayerNamesAr = {
  Prayer.fajr: 'الفجر',
  Prayer.sunrise: 'الشروق',
  Prayer.dhuhr: 'الظهر',
  Prayer.asr: 'العصر',
  Prayer.maghrib: 'المغرب',
  Prayer.isha: 'العشاء',
};

const _alertPrayers = [
  Prayer.fajr,
  Prayer.dhuhr,
  Prayer.asr,
  Prayer.maghrib,
  Prayer.isha,
];

/// "2:44 م" in the phone's time zone.
String clockText(DateTime utc) {
  final t = utc.toLocal();
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  final m = t.minute.toString().padLeft(2, '0');
  return '$h:$m ${t.hour < 12 ? 'ص' : 'م'}';
}

PrayerDay prayerDayFor(DateTime localDate, PrayerSettings s) {
  return calculatePrayerTimes(
    y: localDate.year,
    m: localDate.month,
    d: localDate.day,
    lat: s.lat ?? 30.0444,
    lon: s.lon ?? 31.2357,
    method: s.method,
    hanafi: s.hanafi,
  );
}

class NextPrayer {
  NextPrayer(this.prayer, this.time);
  final Prayer prayer;
  final DateTime time; // UTC
}

/// The first of Fajr, Dhuhr, Asr, Maghrib, Isha after [now].
NextPrayer nextPrayerAfter(DateTime now, PrayerSettings s) {
  final today = DateTime(now.year, now.month, now.day);
  for (var i = 0; i < 3; i++) {
    final day = prayerDayFor(today.add(Duration(days: i)), s);
    for (final p in _alertPrayers) {
      if (day[p].isAfter(now.toUtc())) return NextPrayer(p, day[p]);
    }
  }
  final day = prayerDayFor(today.add(const Duration(days: 3)), s);
  return NextPrayer(Prayer.fajr, day[Prayer.fajr]);
}

class PrayerService {
  PrayerService._();
  static final PrayerService shared = PrayerService._();

  final FlutterLocalNotificationsPlugin _n = NotificationHub.plugin;
  // Shared start-up: concurrent callers wait for the same future; a failed start
  // is forgotten so the next call tries again.
  Future<void>? _initFuture;
  static const _channelId = 'wastaqim_prayer_v1';
  // About three weeks ahead, so a phone that is not opened for a while still
  // gets its prayer alerts.
  static const _days = 21;

  Future<void> init() {
    return _initFuture ??= _init().catchError((Object e) {
      _initFuture = null;
      throw e;
    });
  }

  Future<void> _init() async {
    await NotificationHub.init();
    final a = _n.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await a?.createNotificationChannel(const AndroidNotificationChannel(
      _channelId,
      'أوقات الصلاة',
      description: 'تنبيه عند دخول وقت الصلاة وقبلها بعشر دقائق',
      importance: Importance.max,
      playSound: true,
      sound: RawResourceAndroidNotificationSound('chime'),
      enableVibration: true,
    ));
  }

  /// Asks for the notification permission (Android 13+). Returns whether allowed.
  Future<bool> askNotificationPermission() async {
    await init();
    final a = _n.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    return await a?.requestNotificationsPermission() ?? true;
  }

  NotificationDetails _detailsFor(String body) => NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          'أوقات الصلاة',
          channelDescription: 'تنبيه عند دخول وقت الصلاة وقبلها بعشر دقائق',
          importance: Importance.max,
          priority: Priority.high,
          icon: 'ic_stat_radio',
          category: AndroidNotificationCategory.alarm,
          playSound: true,
          sound: RawResourceAndroidNotificationSound('chime'),
          visibility: NotificationVisibility.public,
          color: const Color(0xFF0F6A50),
          ticker: 'واستقم',
          styleInformation: BigTextStyleInformation(body, summaryText: 'واستقم'),
        ),
      );

  /// Schedules the next three weeks of alerts. Safe to call again any time: it
  /// replaces everything it scheduled before.
  Future<int> scheduleAll(PrayerSettings s) async {
    var count = 0;
    final lock = await ScheduleLock.named('prayer');
    await lock.run(() async {
      count = await _scheduleAllLocked(s);
    });
    return count;
  }

  Future<int> _scheduleAllLocked(PrayerSettings s) async {
    await init();
    // Only the prayer alerts: the reminders and water use other ids.
    for (final p in await _n.pendingNotificationRequests()) {
      if (p.id >= 1000 && p.id < 2000) await _n.cancel(p.id);
    }
    if (!s.hasPlace) return 0;
    final a = _n.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    final exact = await a?.canScheduleExactNotifications() ?? false;
    final mode = exact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;
    final now = DateTime.now().toUtc();
    final today = DateTime.now();
    var count = 0;
    var id = 1000;
    for (var d = 0; d < _days; d++) {
      final day = prayerDayFor(DateTime(today.year, today.month, today.day + d), s);
      for (final p in _alertPrayers) {
        if (s.alertOn[p] != true) continue;
        final t = day[p];
        final name = prayerNamesAr[p]!;
        if (t.isAfter(now)) {
          await _zoned(id++, 'حان الآن وقت صلاة $name',
              '$name ${clockText(t)}${s.placeName.isEmpty ? '' : ' - ${s.placeName}'}', t, mode);
          count++;
        }
        final pre = t.subtract(const Duration(minutes: 10));
        if (s.preAlert && pre.isAfter(now)) {
          await _zoned(id++, 'بقي ١٠ دقائق على صلاة $name',
              clockText(t), pre, mode);
          count++;
        }
      }
    }
    return count;
  }

  Future<void> _zoned(int id, String title, String body, DateTime utc,
      AndroidScheduleMode mode) {
    return _n.zonedSchedule(
      id,
      title,
      body,
      tz.TZDateTime.from(utc, tz.UTC),
      _detailsFor(body),
      androidScheduleMode: mode,
    );
  }

  /// A real alert through the same channel and scheduler, [seconds] from now.
  Future<void> testAlert(PrayerSettings s, {int seconds = 10}) async {
    await init();
    final a = _n.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    final exact = await a?.canScheduleExactNotifications() ?? false;
    await _zoned(
      7,
      'تجربة التنبيه',
      'هكذا يصلك تنبيه الصلاة',
      DateTime.now().toUtc().add(Duration(seconds: seconds)),
      exact ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }

  /// Number of alerts waiting in the system.
  Future<int> pendingCount() async => (await _n.pendingNotificationRequests()).length;

  /// Current phone location. Throws a readable message when it cannot.
  Future<Position> locate() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw 'فعّل خدمة الموقع من إعدادات الهاتف';
    }
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
      throw 'لم يُسمح بالوصول إلى الموقع';
    }
    Position? last;
    try {
      last = await Geolocator.getLastKnownPosition();
    } catch (_) {}
    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.low),
      ).timeout(const Duration(seconds: 20));
    } catch (e) {
      if (last != null) return last;
      debugPrint('locate failed: $e');
      throw 'تعذّر تحديد الموقع، اختر مدينتك';
    }
  }

  /// Puts the phone's location into the settings. Returns an error text or null.
  Future<String?> useMyLocation(PrayerSettings s) async {
    try {
      final pos = await locate();
      final (c, km) = nearestCity(pos.latitude, pos.longitude);
      await s.setPlace(pos.latitude, pos.longitude, km <= 60 ? c.name : 'موقعك الحالي', gps: true);
      return null;
    } catch (e) {
      if (e is String) return e;
      final t = e.toString();
      if (e is LocationServiceDisabledException || t.contains('LOCATION_SERVICES_DISABLED')) {
        return 'فعّل خدمة الموقع من إعدادات الهاتف';
      }
      if (e is PermissionDeniedException || t.contains('PERMISSION')) {
        return 'لم يُسمح بالوصول إلى الموقع';
      }
      debugPrint('useMyLocation failed: $e');
      return 'تعذّر تحديد الموقع، اختر مدينتك';
    }
  }
}
