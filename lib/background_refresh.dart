import 'package:workmanager/workmanager.dart';

import 'diagnostics/error_log.dart';
import 'refresh_alerts.dart';

const String kPeriodicRefreshName = 'wq_periodic_refresh';

/// Entry point the system calls in a background engine, even when the app is
/// closed. It tops up the reminders and prayer alerts with the same check the
/// app runs on open. It must stay a top-level function.
@pragma('vm:entry-point')
void refreshDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    try {
      await refreshAlertsIfDue().timeout(const Duration(minutes: 5));
      return true;
    } catch (e, s) {
      try {
        ErrorLog.record(e, s, context: 'background refresh');
      } catch (_) {}
      return false;
    }
  });
}

/// Asks the system to run the refresh about every six hours, with no network
/// or charging condition. An existing schedule is kept, so opening the app
/// does not push the next run back.
Future<void> startBackgroundRefresh() async {
  await Workmanager().initialize(refreshDispatcher);
  await Workmanager().registerPeriodicTask(
    kPeriodicRefreshName,
    kPeriodicRefreshName,
    frequency: const Duration(hours: 6),
    existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
    constraints: Constraints(networkType: NetworkType.notRequired),
  );
}
