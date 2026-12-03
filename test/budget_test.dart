import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/alarm/budget.dart';

void main() {
  test('the shares of all kinds fit under the cap', () {
    final total = kShares.values.fold<int>(0, (a, b) => a + b);
    expect(total, lessThanOrEqualTo(kPendingCap));
    expect(kShares.length, ScheduleKind.values.length);
  });

  test('prayer alerts can use their whole share: 21 days, 5 prayers, 2 alerts each', () {
    expect(21 * 5 * 2, kShares[ScheduleKind.prayer]);
    expect(grantedCount(ScheduleKind.prayer, 21 * 5 * 2), 210);
  });

  test('a request above the share is cut to the share', () {
    expect(grantedCount(ScheduleKind.rotation, 500), 60);
    expect(grantedCount(ScheduleKind.eye, 40), 40);
    expect(grantedCount(ScheduleKind.water, 72), 60);
  });

  test('items already planned use up the share first', () {
    // 30 qiyam alarms are planned; my reminders get the rest of the alarm share
    expect(grantedCount(ScheduleKind.alarm, 200, used: 30), 80);
    expect(grantedCount(ScheduleKind.alarm, 200, used: 110), 0);
    expect(grantedCount(ScheduleKind.alarm, 200, used: 150), 0);
  });

  test('nothing requested gives nothing', () {
    expect(grantedCount(ScheduleKind.water, 0), 0);
    expect(grantedCount(ScheduleKind.water, -4), 0);
  });

  test('one kind never takes another kind share', () {
    final before = grantedCount(ScheduleKind.rotation, 60);
    grantedCount(ScheduleKind.alarm, 500);
    expect(grantedCount(ScheduleKind.rotation, 60), before);
  });
}
