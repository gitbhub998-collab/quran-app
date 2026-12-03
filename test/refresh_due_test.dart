import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/refresh_alerts.dart';

void main() {
  final now = DateTime(2026, 12, 3, 12);

  test('a recent run is not due again', () {
    expect(
        refreshIsDue(clockChanged: false, last: now.subtract(const Duration(hours: 1)), now: now),
        isFalse);
  });

  test('a run older than the interval is due', () {
    expect(
        refreshIsDue(
            clockChanged: false,
            last: now.subtract(kRefreshEvery + const Duration(minutes: 1)),
            now: now),
        isTrue);
  });

  test('a clock change makes it due at once', () {
    expect(refreshIsDue(clockChanged: true, last: now, now: now), isTrue);
  });

  test('a clock that went backwards counts as due', () {
    expect(
        refreshIsDue(clockChanged: false, last: now.add(const Duration(hours: 2)), now: now),
        isTrue);
  });

  test('a run never made before is due', () {
    expect(
        refreshIsDue(
            clockChanged: false, last: DateTime.fromMillisecondsSinceEpoch(0), now: now),
        isTrue);
  });
}
