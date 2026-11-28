import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/prayer/calc.dart';

// Reference times from an independent public prayer-times service (aladhan.com),
// fetched for 28 Nov 2026 and 28 Jun 2026. Local time = UTC + offset.
const _cases = <(String, double, double, String, int, int, Map<String, String>)>[
  ('cairo', 30.0444, 31.2357, 'egypt', 11, 2, {"Fajr": "04:59", "Sunrise": "06:31", "Dhuhr": "11:43", "Asr": "14:36", "Maghrib": "16:55", "Isha": "18:17"}),
  ('cairo', 30.0444, 31.2357, 'egypt', 6, 3, {"Fajr": "04:10", "Sunrise": "05:56", "Dhuhr": "12:58", "Asr": "16:34", "Maghrib": "20:00", "Isha": "21:34"}),
  ('makkah', 21.4225, 39.8262, 'makkah', 11, 3, {"Fajr": "05:19", "Sunrise": "06:40", "Dhuhr": "12:09", "Asr": "15:16", "Maghrib": "17:37", "Isha": "19:07"}),
  ('makkah', 21.4225, 39.8262, 'makkah', 6, 3, {"Fajr": "04:13", "Sunrise": "05:41", "Dhuhr": "12:24", "Asr": "15:43", "Maghrib": "19:07", "Isha": "20:37"}),
  ('london', 51.5074, -0.1278, 'mwl', 11, 0, {"Fajr": "05:39", "Sunrise": "07:39", "Dhuhr": "11:48", "Asr": "13:39", "Maghrib": "15:57", "Isha": "17:51"}),
  ('london', 51.5074, -0.1278, 'mwl', 6, 1, {"Fajr": "02:33", "Sunrise": "04:46", "Dhuhr": "13:04", "Asr": "17:26", "Maghrib": "21:22", "Isha": "23:28"}),
  ('nyc', 40.7128, -74.006, 'isna', 11, -5, {"Fajr": "05:37", "Sunrise": "06:58", "Dhuhr": "11:44", "Asr": "14:12", "Maghrib": "16:30", "Isha": "17:51"}),
  ('nyc', 40.7128, -74.006, 'isna', 6, -4, {"Fajr": "03:48", "Sunrise": "05:27", "Dhuhr": "12:59", "Asr": "17:00", "Maghrib": "20:31", "Isha": "22:11"}),
  ('karachi', 24.8607, 67.0011, 'karachi', 11, 5, {"Fajr": "05:37", "Sunrise": "06:57", "Dhuhr": "12:20", "Asr": "15:22", "Maghrib": "17:42", "Isha": "19:02"}),
  ('karachi', 24.8607, 67.0011, 'karachi', 6, 5, {"Fajr": "04:16", "Sunrise": "05:45", "Dhuhr": "12:35", "Asr": "15:57", "Maghrib": "19:25", "Isha": "20:54"}),
];

void main() {
  test('prayer times match the independent reference within one minute', () {
    final names = {
      'Fajr': Prayer.fajr,
      'Sunrise': Prayer.sunrise,
      'Dhuhr': Prayer.dhuhr,
      'Asr': Prayer.asr,
      'Maghrib': Prayer.maghrib,
      'Isha': Prayer.isha,
    };
    for (final c in _cases) {
      final p = calculatePrayerTimes(
          y: 2026, m: c.$5, d: 28, lat: c.$2, lon: c.$3, method: methodById(c.$4));
      names.forEach((k, pr) {
        final parts = c.$7[k]!.split(':');
        final ref = int.parse(parts[0]) * 60 + int.parse(parts[1]);
        final t = p.times[pr]!.add(Duration(hours: c.$6));
        final diff = t.hour * 60 + t.minute - ref;
        expect(diff.abs() <= 1, isTrue, reason: '${c.$1} ${c.$5}/28 $k diff $diff');
      });
    }
  });

  test('default method by place', () {
    expect(defaultMethodFor(30.04, 31.23).id, 'egypt');
    expect(defaultMethodFor(21.42, 39.82).id, 'makkah');
    expect(defaultMethodFor(51.5, -0.12).id, 'mwl');
  });

  test('makkah isha is 120 minutes after maghrib in Ramadan', () {
    // 10 Mar 2025 is in Ramadan 1446.
    final p = calculatePrayerTimes(
        y: 2025, m: 3, d: 10, lat: 21.4225, lon: 39.8262, method: methodById('makkah'));
    expect(p.isRamadan, isTrue);
    expect(p[Prayer.isha].difference(p[Prayer.maghrib]).inMinutes, 120);
  });
}
