import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'calc.dart';

/// The user's place and prayer-time choices, saved on the phone.
class PrayerSettings extends ChangeNotifier {
  PrayerSettings._();
  static final PrayerSettings shared = PrayerSettings._();

  SharedPreferences? _p;
  bool loaded = false;

  double? lat;
  double? lon;
  String placeName = '';
  bool fromGps = false;

  /// null means automatic by place.
  String? methodId;
  bool hanafi = false;

  /// Alert at the prayer time, per prayer.
  final Map<Prayer, bool> alertOn = {
    Prayer.fajr: true,
    Prayer.dhuhr: true,
    Prayer.asr: true,
    Prayer.maghrib: true,
    Prayer.isha: true,
  };

  /// Also remind 10 minutes before.
  bool preAlert = true;

  bool get hasPlace => lat != null && lon != null;

  CalcMethod get method => methodId != null
      ? methodById(methodId!)
      : (hasPlace ? defaultMethodFor(lat!, lon!) : methodById('egypt'));

  Future<void> load() async {
    final p = _p = await SharedPreferences.getInstance();
    lat = p.getDouble('pt_lat');
    lon = p.getDouble('pt_lon');
    placeName = p.getString('pt_place') ?? '';
    fromGps = p.getBool('pt_gps') ?? false;
    methodId = p.getString('pt_method');
    hanafi = false; // Asr always follows the majority (Jumhur) calculation
    preAlert = p.getBool('pt_pre') ?? true;
    for (final k in alertOn.keys) {
      alertOn[k] = p.getBool('pt_alert_${k.name}') ?? true;
    }
    loaded = true;
    notifyListeners();
  }

  Future<void> setPlace(double la, double lo, String name, {required bool gps}) async {
    lat = la;
    lon = lo;
    placeName = name;
    fromGps = gps;
    final p = _p;
    if (p != null) {
      await p.setDouble('pt_lat', la);
      await p.setDouble('pt_lon', lo);
      await p.setString('pt_place', name);
      await p.setBool('pt_gps', gps);
    }
    notifyListeners();
  }

  Future<void> setMethod(String? id) async {
    methodId = id;
    final p = _p;
    if (p != null) {
      if (id == null) {
        await p.remove('pt_method');
      } else {
        await p.setString('pt_method', id);
      }
    }
    notifyListeners();
  }

  Future<void> setHanafi(bool v) async {
    hanafi = v;
    await _p?.setBool('pt_hanafi', v);
    notifyListeners();
  }

  Future<void> setPreAlert(bool v) async {
    preAlert = v;
    await _p?.setBool('pt_pre', v);
    notifyListeners();
  }

  Future<void> setAlert(Prayer pr, bool v) async {
    alertOn[pr] = v;
    await _p?.setBool('pt_alert_${pr.name}', v);
    notifyListeners();
  }
}
