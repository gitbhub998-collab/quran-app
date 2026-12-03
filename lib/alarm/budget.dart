import '../diagnostics/error_log.dart';

/// Android lets one app keep about 500 alarms scheduled at once. The app plans
/// for at most this many, which leaves room for the notifications it sends
/// at other times.
const int kPendingCap = 480;

/// The kinds of scheduled reminder, each with its own share of the cap.
enum ScheduleKind { prayer, alarm, rotation, water, eye }

/// Share of the cap per kind. Prayer alerts come first and get the most: 21
/// days, 5 prayers, each with a 10-minute warning. Alarms come next, then the
/// rotating verses and dhikr, then water and eye rest. The shares add up to
/// the cap, so one kind can never push another out.
const Map<ScheduleKind, int> kShares = {
  ScheduleKind.prayer: 210,
  ScheduleKind.alarm: 110,
  ScheduleKind.rotation: 60,
  ScheduleKind.water: 60,
  ScheduleKind.eye: 40,
};

/// How many of [requested] items of [kind] may be scheduled, given [used]
/// items already planned from that share.
int grantedCount(ScheduleKind kind, int requested, {int used = 0}) {
  final left = kShares[kind]! - used;
  if (left <= 0 || requested <= 0) return 0;
  return requested < left ? requested : left;
}

/// Writes one line to the error log when items were dropped, so trimming is
/// visible when someone looks at the log.
void logTrimmed(ScheduleKind kind, int dropped) {
  if (dropped <= 0) return;
  ErrorLog.record(
      'Dropped $dropped ${kind.name} reminders to stay under the $kPendingCap limit',
      null,
      context: 'alarm budget');
}
