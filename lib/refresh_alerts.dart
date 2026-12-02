
import 'package:shared_preferences/shared_preferences.dart';

import 'alarm/alarm.dart';
import 'clock_watch.dart';
import 'reminders/service.dart';

const String kLastRefreshKey = 'wq_last_refresh_ms';
const Duration kRefreshEvery = Duration(hours: 3);

/// Tops up the reminders and the prayer alerts. It runs when the app opens or
/// comes back to the front, and it does the work at most every three hours,
/// or at once when the clock or the time zone changed. The time of the last
/// run is kept on the phone, so a cold start does not draw the cards again.
Future<void> refreshAlertsIfDue() async {
  final clockChanged = await ClockWatch.changedSinceLastCheck();
  final prefs = await SharedPreferences.getInstance();
  final now = DateTime.now();
  final last = DateTime.fromMillisecondsSinceEpoch(prefs.getInt(kLastRefreshKey) ?? 0);
  final age = now.difference(last);
  // A clock that went backwards counts as due, so the alerts are never stuck.
  final fresh = age >= Duration.zero && age < kRefreshEvery;
  if (!clockChanged && fresh) return;
  if (clockChanged) await ClockWatch.rebuildPrayerAlerts();
  // The time is saved only when the work has finished, so an app closed in the
  // middle is repaired on the next open instead of waiting three hours.
  await ReminderService.shared.reschedule();
  await AlarmService.rescheduleAll();
  await prefs.setInt(kLastRefreshKey, DateTime.now().millisecondsSinceEpoch);
}
