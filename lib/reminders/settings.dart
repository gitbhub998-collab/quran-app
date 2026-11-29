import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Set by the emulator test copy only (never in the shipped app): adds a very
/// short interval option so the rotation can be watched in a few seconds.
const int kTestIntervalSeconds = int.fromEnvironment('TEST_INTERVAL_SECONDS');

/// Emulator test copy only: the second test verse loses its picture file after
/// it is scheduled, like a phone where the file is gone when the alarm fires.
const bool kTestBrokenPicture = bool.fromEnvironment('TEST_BROKEN_PICTURE');

String arDigits(Object v) => v.toString().replaceAllMapped(
    RegExp(r'[0-9]'), (m) => String.fromCharCode(0x0660 + int.parse(m[0]!)));

String clockAr(int minutes) {
  final h = (minutes ~/ 60) % 24;
  final m = minutes % 60;
  return arDigits('${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}');
}

String dayKey(DateTime d) => '${d.year}-${d.month}-${d.day}';

/// True when [t] (local time) falls inside the quiet period.
bool inQuiet(DateTime t, int startMin, int endMin) {
  final m = t.hour * 60 + t.minute;
  if (startMin == endMin) return false;
  if (startMin < endMin) return m >= startMin && m < endMin;
  return m >= startMin || m < endMin;
}

/// The first moment after [t] when the quiet period is over.
DateTime quietEnd(DateTime t, int endMin) {
  var c = DateTime(t.year, t.month, t.day, endMin ~/ 60, endMin % 60);
  if (!c.isAfter(t)) c = c.add(const Duration(days: 1));
  return c;
}

/// The times of the next [count] reminders: one every [intervalSec], none inside
/// the quiet period (a reminder that would land there waits for its end).
List<DateTime> buildSlots({
  required DateTime from,
  required int intervalSec,
  required bool quietOn,
  required int quietStart,
  required int quietEnd_,
  int count = 36,
}) {
  final out = <DateTime>[];
  var t = from.add(Duration(seconds: intervalSec));
  while (out.length < count) {
    if (quietOn && inQuiet(t, quietStart, quietEnd_)) {
      t = quietEnd(t, quietEnd_);
    }
    out.add(t);
    t = t.add(Duration(seconds: intervalSec));
  }
  return out;
}

/// Rotation: verse, then dhikr, then dua, then verse again. The background
/// photo moves on by one every time, over all 14 photos.
class RotationItem {
  const RotationItem(this.kind, this.index, this.photo);
  final int kind; // 0 verse, 1 dhikr, 2 dua
  final int index; // position in that kind's list (before the modulo)
  final int photo; // 0..13
}

RotationItem rotationFor(int seq) =>
    RotationItem(seq % 3, seq ~/ 3, seq % 14);

/// The reminder choices, saved on the phone.
class ReminderSettings extends ChangeNotifier {
  ReminderSettings._();
  static final ReminderSettings shared = ReminderSettings._();

  SharedPreferences? _p;
  bool loaded = false;

  bool enabled = true;
  int intervalSec = 3600;
  bool quietOn = true;
  int quietStart = 23 * 60;
  int quietEnd = 7 * 60;

  /// Which kinds are in the rotation: verse, dhikr, dua.
  List<bool> kinds = [true, true, true];

  bool waterOn = true;
  int waterGoal = 8;
  int waterIntervalMin = 90;
  int waterCount = 0;
  String waterDay = '';

  Future<void> load() async {
    final p = _p = await SharedPreferences.getInstance();
    await p.reload();
    enabled = p.getBool('rm_on') ?? true;
    intervalSec = p.getInt('rm_interval_sec') ?? 3600;
    quietOn = p.getBool('rm_quiet_on') ?? true;
    quietStart = p.getInt('rm_quiet_start') ?? 23 * 60;
    quietEnd = p.getInt('rm_quiet_end') ?? 7 * 60;
    kinds = [for (var i = 0; i < 3; i++) p.getBool('rm_kind_$i') ?? true];
    waterOn = p.getBool('rm_water_on') ?? true;
    waterGoal = p.getInt('rm_water_goal') ?? 8;
    waterIntervalMin = p.getInt('rm_water_interval') ?? 90;
    waterDay = p.getString('rm_water_day') ?? '';
    waterCount = p.getInt('rm_water_count') ?? 0;
    _rollDay();
    loaded = true;
    notifyListeners();
  }

  /// A new day starts with an empty count.
  void _rollDay() {
    final today = dayKey(DateTime.now());
    if (waterDay != today) {
      waterDay = today;
      waterCount = 0;
    }
  }

  int get todayCount {
    _rollDay();
    return waterCount;
  }

  Future<void> _save() async {
    final p = _p;
    if (p == null) return;
    await p.setBool('rm_on', enabled);
    await p.setInt('rm_interval_sec', intervalSec);
    await p.setBool('rm_quiet_on', quietOn);
    await p.setInt('rm_quiet_start', quietStart);
    await p.setInt('rm_quiet_end', quietEnd);
    for (var i = 0; i < 3; i++) {
      await p.setBool('rm_kind_$i', kinds[i]);
    }
    await p.setBool('rm_water_on', waterOn);
    await p.setInt('rm_water_goal', waterGoal);
    await p.setInt('rm_water_interval', waterIntervalMin);
    await p.setString('rm_water_day', waterDay);
    await p.setInt('rm_water_count', waterCount);
  }

  Future<void> update(void Function(ReminderSettings s) change) async {
    change(this);
    _rollDay();
    if (waterGoal < 1) waterGoal = 1;
    if (waterCount < 0) waterCount = 0;
    notifyListeners();
    await _save();
  }
}
