import 'dart:math' as math;

import 'package:hijri/hijri_calendar.dart';

/// Prayer time calculation, offline. Standard solar geometry: the sun's
/// declination and the equation of time give solar noon; the other times are
/// the moments the sun reaches a given altitude below or above the horizon.
enum Prayer { fajr, sunrise, dhuhr, asr, maghrib, isha }

class CalcMethod {
  const CalcMethod(
    this.id,
    this.nameAr, {
    required this.fajr,
    this.isha,
    this.ishaMinutes,
    this.ishaRamadanMinutes,
  });

  final String id;
  final String nameAr;

  /// Sun angle below the horizon at Fajr, in degrees.
  final double fajr;

  /// Sun angle at Isha, or null when Isha is a fixed time after Maghrib.
  final double? isha;
  final int? ishaMinutes;
  final int? ishaRamadanMinutes;
}

const kMethods = <CalcMethod>[
  CalcMethod('egypt', 'الهيئة المصرية العامة للمساحة', fajr: 19.5, isha: 17.5),
  CalcMethod('makkah', 'أم القرى، مكة المكرمة',
      fajr: 18.5, ishaMinutes: 90, ishaRamadanMinutes: 120),
  CalcMethod('mwl', 'رابطة العالم الإسلامي', fajr: 18, isha: 17),
  CalcMethod('isna', 'أمريكا الشمالية', fajr: 15, isha: 15),
  CalcMethod('karachi', 'جامعة العلوم الإسلامية بكراتشي', fajr: 18, isha: 18),
  CalcMethod('gulf', 'دول الخليج', fajr: 19.5, ishaMinutes: 90),
  CalcMethod('kuwait', 'الكويت', fajr: 18, isha: 17.5),
  CalcMethod('qatar', 'قطر', fajr: 18, ishaMinutes: 90),
  CalcMethod('turkey', 'تركيا، رئاسة الشؤون الدينية', fajr: 18, isha: 17),
  CalcMethod('morocco', 'المغرب', fajr: 19, isha: 17),
];

CalcMethod methodById(String id) =>
    kMethods.firstWhere((m) => m.id == id, orElse: () => kMethods.first);

/// A sensible default for a place, from its coordinates only (no network).
CalcMethod defaultMethodFor(double lat, double lon) {
  if (lat >= 21.9 && lat <= 31.7 && lon >= 24.6 && lon <= 36.9) {
    return methodById('egypt');
  }
  if (lat >= 16 && lat <= 32.2 && lon >= 34.5 && lon <= 55.7) {
    return methodById('makkah');
  }
  if (lat >= 24 && lat <= 50 && lon >= -170 && lon <= -50) {
    return methodById('isna');
  }
  if (lat >= 23 && lat <= 37 && lon >= 60 && lon <= 78) {
    return methodById('karachi');
  }
  if (lat >= 36 && lat <= 42 && lon >= 26 && lon <= 45) {
    return methodById('turkey');
  }
  return methodById('mwl');
}

double _rad(double d) => d * math.pi / 180;
double _deg(double r) => r * 180 / math.pi;
double _sin(double d) => math.sin(_rad(d));
double _cos(double d) => math.cos(_rad(d));
double _fix(double v, double m) => v - m * (v / m).floor();

class _Sun {
  _Sun(this.decl, this.eqt);
  final double decl; // degrees
  final double eqt; // hours
}

_Sun _sunAt(double jd) {
  final d = jd - 2451545.0;
  final g = _fix(357.529 + 0.98560028 * d, 360);
  final q = _fix(280.459 + 0.98564736 * d, 360);
  final l = _fix(q + 1.915 * _sin(g) + 0.020 * _sin(2 * g), 360);
  final e = 23.439 - 0.00000036 * d;
  final ra = _fix(_deg(math.atan2(_cos(e) * _sin(l), _cos(l))), 360) / 15;
  final eqt = q / 15 - _fix(ra, 24);
  final decl = _deg(math.asin(_sin(e) * _sin(l)));
  return _Sun(decl, eqt > 12 ? eqt - 24 : (eqt < -12 ? eqt + 24 : eqt));
}

double _julian(int y, int m, int d) {
  if (m <= 2) {
    y -= 1;
    m += 12;
  }
  final a = (y / 100).floor();
  final b = 2 - a + (a / 4).floor();
  return (365.25 * (y + 4716)).floor() +
      (30.6001 * (m + 1)).floor() +
      d +
      b -
      1524.5;
}

/// Hours between solar noon and the sun reaching altitude [alt] (degrees).
/// Null when the sun never gets there that day (high latitudes).
double? _hoursTo(double alt, double decl, double lat) {
  final c = (_sin(alt) - _sin(lat) * _sin(decl)) / (_cos(lat) * _cos(decl));
  if (c < -1 || c > 1) return null;
  return _deg(math.acos(c)) / 15;
}

class PrayerDay {
  PrayerDay(this.date, this.times, this.imsak, this.isRamadan);

  /// The calendar day (local) these times belong to.
  final DateTime date;

  /// Instants (UTC) for each prayer.
  final Map<Prayer, DateTime> times;
  final DateTime imsak;
  final bool isRamadan;

  DateTime operator [](Prayer p) => times[p]!;
}

/// Times for the calendar day [y]-[m]-[d] at the place ([lat], [lon]).
/// [lon] is positive east. Every time is rounded to the nearest minute.
PrayerDay calculatePrayerTimes({
  required int y,
  required int m,
  required int d,
  required double lat,
  required double lon,
  required CalcMethod method,
  bool hanafi = false,
  double elevation = 0,
}) {
  final jd0 = _julian(y, m, d); // 0h UT
  final base = DateTime.utc(y, m, d);
  final hij = HijriCalendar.fromDate(DateTime(y, m, d));
  final ramadan = hij.hMonth == 9;

  // Solar noon in hours UT, refined once at the noon moment itself.
  double noon = 12 - lon / 15;
  noon = 12 - _sunAt(jd0 + noon / 24).eqt - lon / 15;
  noon = 12 - _sunAt(jd0 + noon / 24).eqt - lon / 15;

  // Offset (hours from noon) for a sun altitude, using the sun's position near
  // that moment. [before] is the side of noon the event is on.
  double? offset(double alt, {required bool before}) {
    var t = noon + (before ? -6 : 6);
    double? h;
    for (var i = 0; i < 3; i++) {
      final s = _sunAt(jd0 + t / 24);
      h = _hoursTo(alt, s.decl, lat);
      if (h == null) return null;
      t = noon + (before ? -h : h);
    }
    return h;
  }

  final sunAlt = -(0.833 + 0.0347 * math.sqrt(math.max(0, elevation)));
  final sNoon = _sunAt(jd0 + noon / 24);
  final asrFactor = hanafi ? 2.0 : 1.0;
  final asrAlt = _deg(math.atan(
      1 / (asrFactor + math.tan(_rad((lat - sNoon.decl).abs())))));

  final hSunrise = offset(sunAlt, before: true);
  final hSunset = offset(sunAlt, before: false);
  var hFajr = offset(-method.fajr, before: true);
  final hAsr = offset(asrAlt, before: false);
  double? hIsha =
      method.isha == null ? null : offset(-method.isha!, before: false);

  // Places where the sun does not reach the angle: the angle's share of the night
  // (angle / 60 of the night).
  final night = (hSunrise != null && hSunset != null)
      ? 24 - (hSunset + hSunrise)
      : 8.0;
  hFajr ??= (hSunrise ?? 6) + night * method.fajr / 60;
  final sunrise = noon - (hSunrise ?? 6);
  final sunset = noon + (hSunset ?? 6);
  final fajr = noon - hFajr;
  double isha;
  if (method.isha == null) {
    final mins = ramadan && method.ishaRamadanMinutes != null
        ? method.ishaRamadanMinutes!
        : (method.ishaMinutes ?? 90);
    isha = sunset + mins / 60;
  } else {
    isha = hIsha == null
        ? sunset + night * (method.isha ?? 18) / 60
        : noon + hIsha;
  }
  final asr = noon + (hAsr ?? 3);

  DateTime at(double hours) {
    final ms = (hours * 3600000).round();
    final t = base.add(Duration(milliseconds: ms));
    // nearest minute
    final r = (t.millisecondsSinceEpoch / 60000).round() * 60000;
    return DateTime.fromMillisecondsSinceEpoch(r, isUtc: true);
  }

  final times = <Prayer, DateTime>{
    Prayer.fajr: at(fajr),
    Prayer.sunrise: at(sunrise),
    Prayer.dhuhr: at(noon),
    Prayer.asr: at(asr),
    Prayer.maghrib: at(sunset),
    Prayer.isha: at(isha),
  };
  return PrayerDay(DateTime(y, m, d), times,
      times[Prayer.fajr]!.subtract(const Duration(minutes: 10)), ramadan);
}
