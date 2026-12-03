
import 'package:shared_preferences/shared_preferences.dart';

import 'alarm/alarm.dart';
import 'clock_watch.dart';
import 'reminders/service.dart';

const String kLastRefreshKey = 'wq_last_refresh_ms';
const Duration kRefreshEvery = Duration(hours: 3);

/// Decides whether the alerts must be topped up now. They are due when the
/// clock or the time zone changed, when the last run is older than
/// [kRefreshEvery], or when the clock went backwards (so they are never stuck).
bool refreshIsDue({required bool clockChanged, required DateTime last, required DateTime now}) {
  final age = now.difference(last);
  final fresh = age >= Duration.zero && age < kRefreshEvery;
  return clockChanged || !fresh;
}

/// Tops up the reminders and the prayer alerts. It runs when the app opens or
/// comes back to the front, and from the background job. It does the work at
/// most every three hours, or at once when the clock or the time zone changed.
/// The time of the last run is kept on the phone, so a cold start does not
/// draw the cards again.
Future<void> refreshAlertsIfDue() async {
  final clockChanged = await ClockWatch.changedSinceLastCheck();
  final prefs = await SharedPreferences.getInstance();
  final now = DateTime.now();
  final last = DateTime.fromMillisecondsSinceEpoch(prefs.getInt(kLastRefreshKey) ?? 0);
  if (!refreshIsDue(clockChanged: clockChanged, last: last, now: now)) return;
  // The prayer alerts cover 21 days. They used to be rebuilt only when the app
  // was opened or the clock changed, so a phone left unopened for a few weeks
  // lost them. Rebuilding them here keeps them topped up like the reminders.
  await ClockWatch.rebuildPrayerAlerts();
  // The time is saved only when the work has finished, so an app closed in the
  // middle is repaired on the next open instead of waiting three hours.
  await ReminderService.shared.reschedule();
  await AlarmService.rescheduleAll();
  await prefs.setInt(kLastRefreshKey, DateTime.now().millisecondsSinceEpoch);
}
