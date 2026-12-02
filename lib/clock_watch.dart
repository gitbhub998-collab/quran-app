import 'package:shared_preferences/shared_preferences.dart';

import 'prayer/service.dart';
import 'prayer/settings.dart';

/// Notices when the phone's time zone or daylight saving offset changed since
/// the alerts were last built. The alert times are stored as exact moments, so
/// after such a change they must be built again.
class ClockWatch {
  ClockWatch._();

  static const String _key = 'wq_utc_offset_minutes';

  /// Returns true when the UTC offset differs from the one seen last time, and
  /// stores the current offset for the next check.
  static Future<bool> changedSinceLastCheck() async {
    final now = DateTime.now().timeZoneOffset.inMinutes;
    final prefs = await SharedPreferences.getInstance();
    final last = prefs.getInt(_key);
    await prefs.setInt(_key, now);
    return last != null && last != now;
  }

  /// Builds the prayer alerts again for the saved place, if one is set.
  static Future<void> rebuildPrayerAlerts() async {
    await PrayerSettings.shared.load();
    if (!PrayerSettings.shared.hasPlace) return;
    await PrayerService.shared.init();
    await PrayerService.shared.scheduleAll(PrayerSettings.shared);
  }
}
