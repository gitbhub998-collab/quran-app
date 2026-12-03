import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../alarm/alarm.dart';
import '../alarm/budget.dart';
import '../schedule_lock.dart';
import 'card_renderer.dart';
import 'content.dart';
import 'hub.dart';
import 'rotation.dart';
import 'settings.dart';

const List<String> kKindTitles = ['آية اليوم', 'ذكر', 'دعاء'];

Entry entryFor(RotationItem r) {
  final list = r.kind == 0 ? kVerses : (r.kind == 1 ? kDhikr : kDuas);
  return list[r.index % list.length];
}

/// One verse / dhikr / dua reminder whose picture is already made.
class _Planned {
  _Planned(this.seq, this.title, this.text, this.source, this.pic, this.at);
  final int seq;
  final String title;
  final String text;
  final String source;
  final String pic;
  final DateTime at;
}

/// Schedules the verse / dhikr / dua rotation and the water reminders.
class ReminderService {
  ReminderService._();
  static final ReminderService shared = ReminderService._();

  // About three days of verses and five of water at the usual intervals. The
  // app refills them whenever it opens; this only has to bridge days of not
  // opening it. Test builds keep the short batch so the emulator run is fast.
  static int get _slots => kTestIntervalSeconds > 0 ? 36 : 60;
  static int get _waterSlots => kTestIntervalSeconds > 0 ? 24 : 60;
  static const _version = 'v2';
  bool _busy = false;
  bool _again = false;

  Future<Directory> _dir() async {
    final base = await getApplicationSupportDirectory();
    final d = Directory('${base.path}/rm_cards_$_version');
    if (!d.existsSync()) d.createSync(recursive: true);
    _removeOldVersions(base);
    return d;
  }

  /// Folders of card pictures from earlier versions are never read again. They
  /// used to stay on the phone after every update, so they are removed here.
  void _removeOldVersions(Directory base) {
    try {
      for (final e in base.listSync()) {
        final n = e.path.split('/').last;
        if (e is Directory && n.startsWith('rm_cards_') && n != 'rm_cards_$_version') {
          e.deleteSync(recursive: true);
        }
      }
    } catch (_) {
      // Cleaning up is best effort; a folder that cannot be removed waits.
    }
  }

  /// Writes a card picture once. It is written to a temporary file first and
  /// then renamed, so a half-written file (app closed mid-write) is never used,
  /// and an empty file left behind is made again.
  Future<String> _write(Directory d, String name, Future<Uint8List> Function() make) async {
    final f = File('${d.path}/$name');
    if (f.existsSync() && f.lengthSync() > 0) return f.path;
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsBytes(await make(), flush: true);
    await tmp.rename(f.path);
    return f.path;
  }

  Future<bool> askPermission() async {
    await NotificationHub.init();
    final a = NotificationHub.plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    return await a?.requestNotificationsPermission() ?? true;
  }

  /// Rebuilds everything that is scheduled. Safe to call at any time.
  Future<void> reschedule() async {
    if (_busy) {
      _again = true;
      return;
    }
    _busy = true;
    try {
      final lock = await ScheduleLock.named('reminders');
      await lock.run(() async {
        do {
          _again = false;
          await _rescheduleOnce();
        } while (_again);
      });
    } catch (e) {
      debugPrint('reminder reschedule failed: $e');
    } finally {
      _busy = false;
    }
  }

  Future<void> _cancelRange(int from, int to) async {
    final pending = await NotificationHub.plugin.pendingNotificationRequests();
    for (final p in pending) {
      if (p.id >= from && p.id <= to) await NotificationHub.plugin.cancel(p.id);
    }
  }

  Future<void> _rescheduleOnce() async {
    await NotificationHub.init();
    final s = ReminderSettings.shared;
    if (!s.loaded) await s.load();
    final prefs = await SharedPreferences.getInstance();
    final dir = await _dir();
    final keep = <String>{};
    final now = DateTime.now();

    // ---- verse / dhikr / dua
    if (s.enabled && s.kinds.any((k) => k)) {
      var next = prefs.getInt('rm_next_seq') ?? 0;
      final old = (jsonDecode(prefs.getString('rm_slots') ?? '[]') as List).cast<List>();
      for (final o in old) {
        if (DateTime.fromMillisecondsSinceEpoch(o[1] as int).isBefore(now) && (o[0] as int) >= next) {
          next = (o[0] as int) + 1;
        }
      }
      final rotationCount = grantedCount(ScheduleKind.rotation, _slots);
      logTrimmed(ScheduleKind.rotation, _slots - rotationCount);
      final times = buildSlots(
        from: now,
        intervalSec: s.intervalSec,
        quietOn: s.quietOn,
        quietStart: s.quietStart,
        quietEnd_: s.quietEnd,
        count: rotationCount,
      );
      // Every picture is made first. Only when all of them are ready are the
      // old reminders removed, so a failed render never leaves the phone with
      // no reminders at all. A short pause between renders keeps the screen
      // responsive while the batch is built.
      final plan = <_Planned>[];
      var cursor = next;
      for (var i = 0; i < times.length; i++) {
        while (!s.kinds[cursor % 3]) {
          cursor++;
        }
        final seq = cursor;
        cursor++;
        final r = rotationFor(seq);
        final e = entryFor(r);
        final title = kKindTitles[r.kind];
        final name = 'card_$seq.png';
        keep.add(name);
        final pic = await _write(dir, name, () => CardRenderer.text(
            look: kLooks[r.photo], title: title, body: e.text, source: e.source, quran: e.quran));
        plan.add(_Planned(seq, title, e.text, e.source, pic, times[i]));
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }
      await _cancelRange(kRotationBase, kRotationBase + 999);
      final saved = <List<int>>[];
      for (var i = 0; i < plan.length; i++) {
        final p = plan[i];
        await NotificationHub.zoned(kRotationBase + (p.seq % 900), p.title, p.text, p.at,
            NotificationHub.rotationDetails(p.pic, p.title, p.text, p.source, inline: i < 4));
        saved.add([p.seq, p.at.millisecondsSinceEpoch]);
      }
      // The last thing in the batch: a plain note so the reminders never stop
      // silently. Opening the app renews everything.
      if (times.isNotEmpty && kTestIntervalSeconds == 0) {
        await AlarmService.ensureBasicChannels();
        await NotificationHub.zoned(
            kRotationBase + 950,
            'تجديد التذكيرات',
            'افتح واستقم مرة واحدة لتستمر التذكيرات',
            times.last.add(Duration(seconds: s.intervalSec)),
            AlarmService.plainDetails(kUserChannel, 'تذكيراتي'));
      }
      await prefs.setInt('rm_next_seq', next);
      await prefs.setString('rm_slots', jsonEncode(saved));
    } else {
      await _cancelRange(kRotationBase, kRotationBase + 999);
      await prefs.setString('rm_slots', '[]');
    }

    // ---- water
    if (s.waterOn) {
      final files = <String, String>{};
      const look = 0; // the sunset photo
      final goal = s.waterGoal;
      for (var n = 1; n < goal; n++) {
        files['n$n'] = await _write(dir, 'water_${goal}_$n.png', () => CardRenderer.water(
            look: kLooks[look],
            title: 'تم تسجيل كوب',
            line: 'من ${arDigits(goal)} أكواب',
            count: n,
            goal: goal));
        keep.add('water_${goal}_$n.png');
      }
      files['goal'] = await _write(dir, 'water_${goal}_goal.png', () => CardRenderer.water(
          look: kLooks[look],
          title: 'وصلت لهدفك اليوم',
          line: 'من ${arDigits(goal)} أكواب',
          count: goal,
          goal: goal));
      keep.add('water_${goal}_goal.png');
      final remind = await _write(dir, 'water_${goal}_remind.png', () => CardRenderer.water(
          look: kLooks[look],
          title: 'وقت كوب ماء',
          line: 'هدفك اليوم ${arDigits(goal)} أكواب'));
      keep.add('water_${goal}_remind.png');
      files['remind'] = remind;
      await prefs.setString('rm_water_files', jsonEncode(files));

      var from = now;
      if (s.todayCount >= goal) {
        final t = DateTime(now.year, now.month, now.day + 1);
        from = t.subtract(Duration(minutes: s.waterIntervalMin));
      }
      final secs = kTestIntervalSeconds > 0 && s.waterIntervalMin == 0
          ? kTestIntervalSeconds
          : s.waterIntervalMin * 60;
      final waterCount = grantedCount(ScheduleKind.water, _waterSlots);
      logTrimmed(ScheduleKind.water, _waterSlots - waterCount);
      final times = buildSlots(
        from: from,
        intervalSec: secs,
        quietOn: s.quietOn,
        quietStart: s.quietStart,
        quietEnd_: s.quietEnd,
        count: waterCount,
      );
      await _cancelRange(kWaterBase, kWaterBase + 499);
      final saved = <List<int>>[];
      for (var i = 0; i < times.length; i++) {
        await NotificationHub.zoned(
          kWaterBase + i,
          'وقت كوب ماء',
          'هدفك اليوم ${arDigits(goal)} أكواب',
          times[i],
          NotificationHub.waterDetails(remind, 'وقت كوب ماء', 'هدفك اليوم ${arDigits(goal)} أكواب',
              inline: i < 3),
          payload: remind,
        );
        saved.add([kWaterBase + i, times[i].millisecondsSinceEpoch]);
      }
      await prefs.setString('rm_water_slots', jsonEncode(saved));
    } else {
      await _cancelRange(kWaterBase, kWaterBase + 499);
      await prefs.setString('rm_water_slots', '[]');
    }

    // remove pictures nothing refers to any more
    for (final f in dir.listSync()) {
      final n = f.path.split('/').last;
      if (f is File && !keep.contains(n) && !n.startsWith('test_')) {
        // A picture a pending alarm may still need is never removed: only files
        // older than a day go.
        if (DateTime.now().difference(f.lastModifiedSync()).inHours >= 24) f.deleteSync();
      }
    }
  }

  /// A real notification through the same scheduler, a few seconds from now.
  /// kind: 0 verse, 1 dhikr, 2 dua, 3 water.
  Future<void> testNow(int kind, {int seconds = 6}) async {
    await NotificationHub.init();
    final dir = await _dir();
    final when = DateTime.now().add(Duration(seconds: seconds));
    if (kind == 3) {
      final g = ReminderSettings.shared.waterGoal;
      final pic = await _write(dir, 'test_water.png', () => CardRenderer.water(
          look: kLooks[0], title: 'وقت كوب ماء', line: 'هدفك اليوم ${arDigits(g)} أكواب'));
      final files = <String, String>{'remind': pic};
      final prefs = await SharedPreferences.getInstance();
      // The buttons need the progress pictures: make sure they exist.
      if (prefs.getString('rm_water_files') == null) {
        await prefs.setString('rm_water_files', jsonEncode(files));
      }
      await NotificationHub.zoned(
        kWaterBase + 490,
        'وقت كوب ماء',
        'هدفك اليوم ${arDigits(g)} أكواب',
        when,
        NotificationHub.waterDetails(pic, 'وقت كوب ماء', 'هدفك اليوم ${arDigits(g)} أكواب'),
        payload: pic,
      );
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    final c = (prefs.getInt('rm_test_counter') ?? 0) + 1;
    await prefs.setInt('rm_test_counter', c);
    final r = RotationItem(kind, c, (c * 3 + kind) % 14);
    final e = entryFor(r);
    final title = kKindTitles[kind];
    final pic = await _write(dir, 'test_${kind}_$c.png', () => CardRenderer.text(
        look: kLooks[r.photo], title: title, body: e.text, source: e.source, quran: e.quran));
    await NotificationHub.zoned(kRotationBase + 990 + kind, title, e.text, when,
        NotificationHub.rotationDetails(pic, title, e.text, e.source, inline: true));
    if (kTestBrokenPicture && kind == 0) {
      final n = (prefs.getInt('rm_test_verse_n') ?? 0) + 1;
      await prefs.setInt('rm_test_verse_n', n);
      if (n == 2) {
        try {
          File(pic).deleteSync();
        } catch (_) {}
      }
    }
  }

  /// Adds a cup from inside the app.
  Future<void> drinkFromApp() async {
    final s = ReminderSettings.shared;
    await s.update((x) => x.waterCount = x.todayCount + 1);
    await reschedule();
  }
}
