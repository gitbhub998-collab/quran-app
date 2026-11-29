import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'reminders/hub.dart';
import 'reminders/service.dart';
import 'ui_kit.dart';

const String kSetupSeenKey = 'setup_seen_v1';

/// True when the first-run setup has not been shown yet.
Future<bool> setupNeeded() async {
  final p = await SharedPreferences.getInstance();
  return !(p.getBool(kSetupSeenKey) ?? false);
}

/// One screen, shown once, that gets the three phone permissions the reminders
/// need. Everything stays available later in Settings.
class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key, this.preview = false});

  /// Tests: no platform calls, all three start as not allowed.
  final bool preview;

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> with WidgetsBindingObserver {
  bool? _notif, _exact, _batt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.preview) {
      _notif = false;
      _exact = false;
      _batt = false;
    } else {
      _check();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !widget.preview) _check();
  }

  AndroidFlutterLocalNotificationsPlugin? get _android => NotificationHub.plugin
      .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  Future<void> _check() async {
    try {
      await NotificationHub.init();
      final n = await _android?.areNotificationsEnabled() ?? true;
      final e = await _android?.canScheduleExactNotifications() ?? true;
      final b = await Permission.ignoreBatteryOptimizations.isGranted;
      if (mounted) {
        setState(() {
          _notif = n;
          _exact = e;
          _batt = b;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _notif = _exact = _batt = true);
    }
  }

  Future<void> _finish() async {
    if (!widget.preview) {
      final p = await SharedPreferences.getInstance();
      await p.setBool(kSetupSeenKey, true);
      ReminderService.shared.reschedule();
    }
    if (mounted) Navigator.of(context).pop();
  }

  Widget _state(bool? ok, String label, Future<void> Function() ask) {
    if (ok == null) return const SizedBox.shrink();
    if (ok) {
      return Row(mainAxisSize: MainAxisSize.min, children: const [
        Icon(Icons.check_rounded, color: Color(0xFF8DEBB4), size: 26),
        SizedBox(width: 6),
        Text('مسموح', style: TextStyle(color: Color(0xFF8DEBB4), fontSize: 20, fontWeight: FontWeight.w800)),
      ]);
    }
    return WqBtn(label, () async {
      if (widget.preview) return;
      await ask();
      await _check();
    }, shown: 'اسمح');
  }

  @override
  Widget build(BuildContext context) {
    final allOk = _notif == true && _exact == true && _batt == true;
    return Scaffold(
      body: WqBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 18, 22, 0),
                child: Text('تجهيز التذكيرات', style: kufi(34)),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(22, 6, 22, 0),
                child: Text('ثلاث موافقات تجعل التنبيهات تصلك في وقتها حتى لو التطبيق مغلق.',
                    style: TextStyle(color: kCream, fontSize: 20, height: 1.5)),
              ),
              WqCard(icon: Icons.shield_outlined, title: 'الموافقات', children: [
                WqRow(
                  first: true,
                  title: 'الإشعارات',
                  sub: 'لتصلك الأذكار والمنبّهات',
                  trailing: _state(_notif, 'السماح بالإشعارات', () async {
                    await ReminderService.shared.askPermission();
                  }),
                ),
                WqRow(
                  title: 'تنبيه في الوقت بالضبط',
                  sub: 'لقيام الليل والمنبّه',
                  trailing: _state(_exact, 'السماح بالتنبيه في الوقت بالضبط', () async {
                    await NotificationHub.init();
                    await _android?.requestExactAlarmsPermission();
                  }),
                ),
                WqRow(
                  title: 'استثناء البطارية',
                  sub: 'يمنع الهاتف من إيقاف التنبيهات',
                  trailing: _state(_batt, 'السماح باستثناء البطارية', () async {
                    await Permission.ignoreBatteryOptimizations.request();
                  }),
                ),
              ]),
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 22, 22, 0),
                child: WqBtn(allOk ? 'ابدأ' : 'تخطي الآن', _finish, filled: allOk, size: 24),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(22, 12, 22, 0),
                child: Text('تجدها لاحقًا في الإعدادات.', style: TextStyle(color: kCream, fontSize: 18)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
