import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:share_plus/share_plus.dart';

import '../alarm/alarm.dart';
import '../diagnostics/error_log.dart';
import '../prayer/calc.dart';
import '../prayer/cities.dart';
import '../prayer/service.dart';
import '../prayer/settings.dart';
import '../reminders/hub.dart';
import '../reminders/service.dart';
import '../reminders/settings.dart';
import '../theme.dart';
import '../ui_kit.dart';
import 'ring_options.dart';
import 'user_reminders.dart';

const String kAppVersionAr = '١٫٤٫١';

/// "الإعدادات": every setting of the app, each in exactly one place.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, this.autoStart = true});

  /// Tests turn this off so no plugin is touched.
  final bool autoStart;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> with WidgetsBindingObserver {
  final _s = ReminderSettings.shared;
  final _p = PrayerSettings.shared;
  final _a = AlarmStore.shared;
  Timer? _debounce, _alarmDebounce;
  bool? _notifOk, _exactOk, _battOk;
  String? _prayerNote;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _s.addListener(_r);
    _p.addListener(_r);
    _a.addListener(_r);
    if (widget.autoStart) _start();
  }

  @override
  void dispose() {
    // A change made less than 700 ms before leaving the screen is applied now,
    // not thrown away (the new values are already held in memory).
    if (_debounce?.isActive ?? false) {
      _debounce!.cancel();
      ReminderService.shared.reschedule();
    }
    if (_alarmDebounce?.isActive ?? false) {
      _alarmDebounce!.cancel();
      AlarmService.rescheduleAll();
    }
    WidgetsBinding.instance.removeObserver(this);
    _s.removeListener(_r);
    _p.removeListener(_r);
    _a.removeListener(_r);
    super.dispose();
  }

  void _r() {
    if (mounted) setState(() {});
  }

  Future<void> _start() async {
    await _s.load();
    await _p.load();
    await _a.load();
    await _checkPerms();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && widget.autoStart) {
      _checkPerms();
    }
  }

  Future<void> _checkPerms() async {
    try {
      await NotificationHub.init();
      final a = NotificationHub.plugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      final n = await a?.areNotificationsEnabled() ?? true;
      final e = await a?.canScheduleExactNotifications() ?? true;
      final b = await Permission.ignoreBatteryOptimizations.isGranted;
      if (mounted) {
        setState(() {
          _notifOk = n;
          _exactOk = e;
          _battOk = b;
        });
      }
    } catch (_) {}
  }

  void _apply(void Function(ReminderSettings s) f) {
    _s.update(f);
    if (!widget.autoStart) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 700), () {
      ReminderService.shared.reschedule();
    });
  }

  void _applyAlarm(void Function(AlarmStore s) f) {
    _a.update(f);
    if (!widget.autoStart) return;
    _alarmDebounce?.cancel();
    _alarmDebounce = Timer(const Duration(milliseconds: 700), () {
      AlarmService.rescheduleAll();
    });
  }

  String _intervalText(int sec) {
    if (sec < 60) return '${arDigits(sec)} ثانية';
    final m = sec ~/ 60;
    if (m == 60) return 'ساعة';
    if (m == 120) return 'ساعتان';
    if (m % 60 == 0 && m <= 600) return '${arDigits(m ~/ 60)} ساعات';
    return '${arDigits(m)} دقيقة';
  }

  Future<void> _pickQuiet(bool start) async {
    final res = await pickClock(context, start ? _s.quietStart : _s.quietEnd,
        start ? 'بداية الهدوء' : 'نهاية الهدوء');
    if (res != null) _apply((s) => start ? s.quietStart = res : s.quietEnd = res);
  }

  // ------------------------------------------------------------ prayer pickers
  Future<void> _sheet(String title, List<Widget> Function(BuildContext ctx) items) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: kCardBottom,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: SizedBox(
          height: MediaQuery.of(ctx).size.height * 0.8,
          child: SafeArea(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 20, 22, 8),
                child: Text(title, style: kufi(26)),
              ),
              Expanded(
                child: ListView(padding: const EdgeInsets.fromLTRB(18, 0, 18, 24), children: items(ctx)),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _pickTile(String label, bool selected, VoidCallback tap, {String? sub}) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Semantics(
          button: true,
          selected: selected,
          label: label,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: tap,
            child: ExcludeSemantics(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: selected ? kGold.withValues(alpha: 0.18) : Colors.white.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: selected ? kGold : kGold.withValues(alpha: 0.25)),
                ),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(label, style: const TextStyle(color: kCream, fontSize: 21, fontWeight: FontWeight.w700)),
                      if (sub != null) Text(sub, style: const TextStyle(color: AppColors.muted, fontSize: 17)),
                    ]),
                  ),
                  if (selected) const Icon(Icons.check_circle_rounded, color: kGold, size: 28),
                ]),
              ),
            ),
          ),
        ),
      );

  Future<void> _pickCity() async {
    String? last;
    await _sheet('المدينة', (ctx) {
      final items = <Widget>[
        _pickTile('استخدام موقعي الحالي', _p.hasPlace && _p.fromGps, () async {
          Navigator.of(ctx).pop();
          if (!mounted) return;
          setState(() => _prayerNote = 'جارٍ تحديد الموقع');
          await PrayerService.shared.askNotificationPermission();
          final err = await PrayerService.shared.useMyLocation(_p);
          if (mounted) setState(() => _prayerNote = err ?? 'تم تحديث موقعك');
        }, sub: _p.hasPlace && _p.fromGps ? 'الحالي: ${_p.placeName}' : null),
      ];
      for (final c in kCities) {
        if (c.country != last) {
          items.add(Padding(
            padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
            child: Text(c.country, style: kufi(20)),
          ));
          last = c.country;
        }
        items.add(_pickTile(c.name, _p.hasPlace && !_p.fromGps && _p.placeName == c.name, () async {
          await _p.setPlace(c.lat, c.lon, c.name, gps: false);
          if (ctx.mounted) Navigator.of(ctx).pop();
        }));
      }
      return items;
    });
  }

  Future<void> _pickMethod() async {
    await _sheet('طريقة الحساب', (ctx) {
      return [
        _pickTile('تلقائي حسب الموقع', _p.methodId == null, () async {
          await _p.setMethod(null);
          if (ctx.mounted) Navigator.of(ctx).pop();
        }, sub: _p.hasPlace ? defaultMethodFor(_p.lat!, _p.lon!).nameAr : null),
        for (final m in kMethods)
          _pickTile(m.nameAr, _p.methodId == m.id, () async {
            await _p.setMethod(m.id);
            if (ctx.mounted) Navigator.of(ctx).pop();
          }),
      ];
    });
  }

  // ------------------------------------------------------------ qiyam sheet
  Future<void> _qiyamSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: kCardBottom,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: StatefulBuilder(
          builder: (ctx, set) => SizedBox(
            height: MediaQuery.of(ctx).size.height * 0.85,
            child: SafeArea(
              child: ListView(padding: const EdgeInsets.fromLTRB(18, 20, 18, 24), children: [
                Padding(padding: const EdgeInsets.fromLTRB(4, 0, 4, 6), child: Text('قيام الليل', style: kufi(26))),
                WqRow(
                  first: true,
                  title: 'وقت المنبه',
                  onTap: () async {
                    final res = await pickClock(ctx, _a.qiyamMin, 'وقت قيام الليل');
                    if (res != null) {
                      _applyAlarm((s) => s.qiyamMin = res);
                      set(() {});
                    }
                  },
                  trailing: Text(clock12Ar(_a.qiyamMin),
                      style: const TextStyle(color: kGold, fontSize: 26, fontWeight: FontWeight.w800)),
                ),
                RingOptions(
                  cfg: _a.qiyamRing,
                  showToggle: false,
                  onChanged: () {
                    _applyAlarm((s) {});
                    set(() {});
                  },
                ),
                const SizedBox(height: 8),
                WqBtn('تم', () => Navigator.of(ctx).pop(), size: 22),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  String _remindersSummary() {
    final now = DateTime.now();
    final up = _a.reminders.where((r) => r.when.isAfter(now)).toList()
      ..sort((x, y) => x.whenMs.compareTo(y.whenMs));
    if (_a.reminders.isEmpty) return 'لا توجد تذكيرات بعد';
    if (up.isEmpty) return 'لا توجد تذكيرات قادمة';
    final r = up.first;
    final adv = r.advanceMin > 0 ? '، تنبيه قبلها ${AlarmService.adviceText(r.advanceMin).replaceFirst('بعد ', '')}' : '';
    return '${r.title}، ${arDigits(r.when.day)} ${kMonthsAr[r.when.month - 1]} ${time12(r.when)}$adv';
  }

  Widget _statusOrButton(bool? ok, String label, Future<void> Function() ask) {
    if (ok == null) return const SizedBox.shrink();
    if (ok) {
      return Row(mainAxisSize: MainAxisSize.min, children: const [
        Icon(Icons.check_rounded, color: Color(0xFF8DEBB4), size: 26),
        SizedBox(width: 6),
        Text('مسموح', style: TextStyle(color: Color(0xFF8DEBB4), fontSize: 20, fontWeight: FontWeight.w800)),
      ]);
    }
    return WqBtn(label, () async {
      await ask();
      await _checkPerms();
    }, shown: 'اسمح');
  }

  // ------------------------------------------------------------ build
  Future<void> _shareErrorLog() async {
    final all = await ErrorLog.readAll();
    if (!mounted) return;
    if (all.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('لا توجد أخطاء مسجلة')));
      return;
    }
    // Share only the newest part, so the share sheet is not handed a huge text.
    final tail = all.length > 40000 ? all.substring(all.length - 40000) : all;
    await Share.share(tail, subject: 'سجل أخطاء واستقم');
  }

  @override
  Widget build(BuildContext context) {
    final s = _s;
    final sec = s.intervalSec;
    const presets = [1800, 3600, 7200, 10800, 21600];
    const names = ['٣٠ د', 'ساعة', 'ساعتان', '٣ س', '٦ س'];
    final goal = s.waterGoal;
    final allAlerts = _p.alertOn.values.every((v) => v);
    final a = _a;
    return WqBackground(
      child: ListView(
        padding: const EdgeInsets.only(bottom: 28),
        children: [
          const WqHero(title: 'الإعدادات', subtitle: 'كل إعداد في مكان واحد'),
          // ---- reminders
          WqCard(icon: Icons.notifications_none_rounded, title: 'التذكيرات', children: [
            WqRow(
              first: true,
              title: 'تذكير الآية والذكر والدعاء',
              trailing: WqSwitch(
                  label: 'تفعيل تذكير الآيات', value: s.enabled, onChanged: (v) => _apply((x) => x.enabled = v)),
            ),
            const WqLabel('كل كم يصلك تذكير؟'),
            WqChips([
              for (var i = 0; i < presets.length; i++)
                WqChip(names[i], sec == presets[i], () => _apply((x) => x.intervalSec = presets[i])),
              if (kTestIntervalSeconds > 0)
                WqChip('اختبار ${arDigits(kTestIntervalSeconds)} ثانية', sec == kTestIntervalSeconds,
                    () => _apply((x) => x.intervalSec = kTestIntervalSeconds)),
            ]),
            WqRow(
              title: 'مدة مخصصة',
              sub: _intervalText(sec),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                WqRound('إنقاص المدة', Icons.remove_rounded, () => _apply((x) {
                      final m = (x.intervalSec / 60).round();
                      x.intervalSec = (m <= 15 ? 15 : ((m - 1) ~/ 15) * 15) * 60;
                    })),
                const SizedBox(width: 8),
                WqRound('زيادة المدة', Icons.add_rounded, () => _apply((x) {
                      final m = (x.intervalSec / 60).round();
                      x.intervalSec = ((m ~/ 15 + 1) * 15 > 1440 ? 1440 : (m ~/ 15 + 1) * 15) * 60;
                    })),
              ]),
            ),
            WqRow(
              title: 'آية',
              trailing: WqSwitch(
                  label: 'تذكير آية', value: s.kinds[0], onChanged: (v) => _apply((x) => x.kinds[0] = v)),
            ),
            WqRow(
              title: 'ذكر',
              trailing: WqSwitch(
                  label: 'تذكير ذكر', value: s.kinds[1], onChanged: (v) => _apply((x) => x.kinds[1] = v)),
            ),
            WqRow(
              title: 'دعاء',
              trailing: WqSwitch(
                  label: 'تذكير دعاء', value: s.kinds[2], onChanged: (v) => _apply((x) => x.kinds[2] = v)),
            ),
          ]),
          // ---- quiet hours
          WqCard(icon: Icons.nightlight_outlined, title: 'ساعات الهدوء', children: [
            WqRow(
              first: true,
              title: 'تفعيل ساعات الهدوء',
              sub: 'لا تذكير ولا ماء في هذه الفترة',
              trailing: WqSwitch(
                  label: 'ساعات الهدوء', value: s.quietOn, onChanged: (v) => _apply((x) => x.quietOn = v)),
            ),
            WqRow(
              title: 'من',
              onTap: () => _pickQuiet(true),
              trailing: Text(clock12Ar(s.quietStart),
                  style: const TextStyle(color: kGold, fontSize: 24, fontWeight: FontWeight.w800)),
            ),
            WqRow(
              title: 'إلى',
              onTap: () => _pickQuiet(false),
              trailing: Text(clock12Ar(s.quietEnd),
                  style: const TextStyle(color: kGold, fontSize: 24, fontWeight: FontWeight.w800)),
            ),
          ]),
          // ---- water
          WqCard(icon: Icons.water_drop_outlined, title: 'شرب الماء', children: [
            WqRow(
              first: true,
              title: 'تذكير شرب الماء',
              trailing: WqSwitch(
                  label: 'تذكير الماء', value: s.waterOn, onChanged: (v) => _apply((x) => x.waterOn = v)),
            ),
            WqRow(
              title: 'الهدف اليومي',
              sub: '${arDigits(goal)} أكواب',
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                WqRound('إنقاص الهدف', Icons.remove_rounded,
                    () => _apply((x) => x.waterGoal = goal > 1 ? goal - 1 : 1)),
                const SizedBox(width: 8),
                WqRound('زيادة الهدف', Icons.add_rounded,
                    () => _apply((x) => x.waterGoal = goal < 16 ? goal + 1 : 16)),
              ]),
            ),
            const WqLabel('كل كم تذكير بالماء؟'),
            WqChips([
              for (final m in [60, 90, 120, 180])
                WqChip(
                    m == 60 ? 'ساعة' : (m == 120 ? 'ساعتان' : (m == 180 ? '٣ س' : '٩٠ د')),
                    s.waterIntervalMin == m,
                    () => _apply((x) => x.waterIntervalMin = m)),
            ]),
          ]),
          // ---- prayer
          WqCard(icon: Icons.location_on_outlined, title: 'الصلاة', children: [
            WqRow(
              first: true,
              title: 'المدينة',
              sub: _prayerNote ?? (_p.hasPlace ? (_p.placeName.isEmpty ? 'موقعي الحالي' : _p.placeName) : 'لم تحدد بعد'),
              onTap: _pickCity,
              trailing: const Text('تغيير', style: TextStyle(color: kGold, fontSize: 22, fontWeight: FontWeight.w800)),
            ),
            WqRow(
              title: 'طريقة الحساب',
              sub: _p.method.nameAr,
              onTap: _pickMethod,
              trailing: const Text('‹', style: TextStyle(color: kGold, fontSize: 32, fontWeight: FontWeight.w700)),
            ),
            WqRow(
              title: 'تنبيه عند الصلاة',
              sub: 'الصلوات الخمس',
              trailing: WqSwitch(
                  label: 'تنبيه عند الصلاة',
                  value: allAlerts,
                  onChanged: (v) async {
                    for (final k in _p.alertOn.keys.toList()) {
                      await _p.setAlert(k, v);
                    }
                  }),
            ),
            WqRow(
              title: 'تنبيه قبل ١٠ دقائق',
              trailing: WqSwitch(label: 'تنبيه قبل الصلاة', value: _p.preAlert, onChanged: (v) => _p.setPreAlert(v)),
            ),
            WqRow(
              title: 'تجربة تنبيه الصلاة',
              sub: 'يصلك إشعار بعد ثوانٍ',
              trailing: WqBtn('جرّب تنبيه الصلاة', () async {
                await PrayerService.shared.askNotificationPermission();
                await PrayerService.shared.testAlert(_p);
                if (mounted) setState(() => _prayerNote = 'سيصلك التنبيه بعد ١٠ ثوانٍ');
              }, shown: 'جرّب'),
            ),
          ]),
          // ---- extra reminders
          WqCard(icon: Icons.event_outlined, title: 'تذكيرات إضافية', children: [
            WqRow(
              first: true,
              title: 'تذكيراتي',
              sub: _remindersSummary(),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const UserRemindersPage())),
              trailing: WqBtn('إضافة تذكير', () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const UserRemindersPage(openNew: true))),
                  shown: '+ إضافة'),
            ),
            WqRow(
              title: 'قيام الليل',
              sub: 'كل يوم ${clock12Ar(a.qiyamMin)}، يرنّ كالمنبه',
              onTap: _qiyamSheet,
              trailing: WqSwitch(
                  label: 'تفعيل قيام الليل', value: a.qiyamOn, onChanged: (v) => _applyAlarm((x) => x.qiyamOn = v)),
            ),
            WqRow(
              title: 'راحة العين',
              sub: 'كل ${arDigits(45)} دقيقة، من ${arDigits(9)} إلى ${arDigits(22)}',
              trailing: WqSwitch(
                  label: 'تفعيل راحة العين', value: a.eyeOn, onChanged: (v) => _applyAlarm((x) => x.eyeOn = v)),
            ),
          ]),
          // ---- permissions
          WqCard(icon: Icons.shield_outlined, title: 'الإشعارات والتنبيهات', children: [
            WqRow(
              first: true,
              title: 'الإشعارات',
              trailing: _statusOrButton(_notifOk, 'السماح بالإشعارات', () async {
                await ReminderService.shared.askPermission();
              }),
            ),
            WqRow(
              title: 'تنبيه في الوقت بالضبط',
              sub: 'لازم لتنبيه قيام الليل',
              trailing: _statusOrButton(_exactOk, 'السماح بالتنبيه في الوقت بالضبط', () async {
                await NotificationHub.init();
                await NotificationHub.plugin
                    .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
                    ?.requestExactAlarmsPermission();
              }),
            ),
            WqRow(
              title: 'استثناء البطارية',
              sub: 'يمنع إغلاق التطبيق',
              trailing: _statusOrButton(_battOk, 'السماح باستثناء البطارية', () async {
                await Permission.ignoreBatteryOptimizations.request();
              }),
            ),
          ]),
          // ---- about
          WqCard(icon: Icons.info_outline_rounded, title: 'حول التطبيق', children: [
            const WqRow(first: true, title: 'واستقم', sub: 'الإصدار $kAppVersionAr'),
            const WqRow(title: 'المطوّر', sub: 'بلال محمد يسري'),
            WqRow(
              title: 'سجل الأخطاء',
              sub: 'يُحفظ على الجهاز فقط، ولا يُرسل لأي مكان. انسخه أو شاركه عند طلب المساعدة',
              onTap: _shareErrorLog,
            ),
          ]),
        ],
      ),
    );
  }
}
