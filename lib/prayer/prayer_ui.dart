import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../date_text.dart';
import '../theme.dart';
import 'calc.dart';
import 'cities.dart';
import 'service.dart';
import 'settings.dart';

const _shown = [
  Prayer.fajr,
  Prayer.sunrise,
  Prayer.dhuhr,
  Prayer.asr,
  Prayer.maghrib,
  Prayer.isha,
];

class PrayerScreen extends StatefulWidget {
  const PrayerScreen({super.key, this.autoStart = true});

  /// Tests turn this off so no plugin is touched.
  final bool autoStart;

  @override
  State<PrayerScreen> createState() => _PrayerScreenState();
}

class _PrayerScreenState extends State<PrayerScreen> with WidgetsBindingObserver {
  final _s = PrayerSettings.shared;
  Timer? _tick;
  DateTime _now = DateTime.now();
  String? _error;
  bool _busy = false;
  bool _started = false;
  int _scheduled = -1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _s.addListener(_changed);
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
    if (widget.autoStart) _start();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _s.removeListener(_changed);
    _tick?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _s.hasPlace) _reschedule();
  }

  void _changed() {
    if (mounted) setState(() {});
    if (_started && _s.hasPlace) _reschedule();
  }

  Future<void> _start() async {
    try {
      await _startInner();
    } catch (e) {
      debugPrint('prayer start failed: $e');
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _startInner() async {
    await _s.load();
    await PrayerService.shared.init();
    _started = true;
    if (!_s.hasPlace) {
      await _locate();
    } else {
      await _reschedule();
    }
  }

  Future<void> _reschedule() async {
    final n = await PrayerService.shared.scheduleAll(_s);
    if (mounted) setState(() => _scheduled = n);
  }

  Future<void> _locate() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    await PrayerService.shared.askNotificationPermission();
    final err = await PrayerService.shared.useMyLocation(_s);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = err;
    });
    if (err != null && !_s.hasPlace) _openSettings(pickCity: true);
  }

  void _openSettings({bool pickCity = false}) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.emeraldMid,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => _SettingsSheet(
        locate: _locate,
        startOnCities: pickCity,
        scheduled: _scheduled,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = _s;
    final next = nextPrayerAfter(_now, s);
    final today = prayerDayFor(DateTime(_now.year, _now.month, _now.day), s);
    final left = next.time.difference(_now.toUtc());
    final secs = math.max(0, left.inSeconds);
    final hh = secs ~/ 3600, mm = (secs % 3600) ~/ 60, ss = secs % 60;
    final nextName = prayerNamesAr[next.prayer]!;
    final dateLine = buildDateText(_now).split('\n');
    final hijriLine = '${dateLine[0]} هـ';

    return Container(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0, -1),
          radius: 1.3,
          colors: [Color(0xFF0F6A50), Color(0xFF07382B), Color(0xFF031A14)],
          stops: [0, 0.45, 1],
        ),
      ),
      child: Stack(
        children: [
          const Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _StarPattern()))),
          SafeArea(
            bottom: false,
            child: LayoutBuilder(builder: (context, c) {
              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: c.maxHeight - 24),
                  child: Column(
                    children: [
                      _header(),
                      const SizedBox(height: 6),
                      Text(hijriLine,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: AppColors.muted, fontSize: 17, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 14),
                      if (!s.hasPlace) _noPlace() else _hero(nextName, next.time, hh, mm, ss, tomorrow: next.time.toLocal().day != _now.day),
                      const SizedBox(height: 16),
                      if (s.hasPlace)
                        for (final p in _shown) _row(p, today, next),
                    ],
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _header() {
    final place = _s.hasPlace
        ? '${_s.placeName.isEmpty ? 'موقعي' : _s.placeName} - ${_shortMethod(_s.method)}'
        : 'حدّد موقعك';
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Text('الصلاة',
            style: TextStyle(color: AppColors.gold, fontSize: 30, fontWeight: FontWeight.w800)),
        Flexible(
          child: Semantics(
            button: true,
            label: 'الموقع والإعدادات',
            child: GestureDetector(
              onTap: _openSettings,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: AppColors.gold.withValues(alpha: 0.45)),
                ),
                child: ExcludeSemantics(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(place,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                      ),
                      const SizedBox(width: 6),
                      const Icon(Icons.tune_rounded, size: 18, color: AppColors.gold),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  String _shortMethod(CalcMethod m) {
    switch (m.id) {
      case 'egypt':
        return 'الهيئة المصرية';
      case 'makkah':
        return 'أم القرى';
      case 'mwl':
        return 'رابطة العالم';
      case 'isna':
        return 'أمريكا الشمالية';
      case 'karachi':
        return 'كراتشي';
      default:
        return m.nameAr;
    }
  }

  Widget _noPlace() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          const Icon(Icons.location_on_rounded, color: AppColors.gold, size: 44),
          const SizedBox(height: 10),
          Text(_busy ? 'جارٍ تحديد موقعك…' : 'نحتاج موقعك لحساب مواقيت الصلاة',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted, fontSize: 15)),
          ],
          const SizedBox(height: 16),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 10,
            runSpacing: 10,
            children: [
              _pill('استخدم موقعي', _busy ? null : _locate, filled: true),
              _pill('اختر مدينة', () => _openSettings(pickCity: true)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _pill(String t, VoidCallback? onTap, {bool filled = false}) {
    return Semantics(
      button: true,
      label: t,
      child: GestureDetector(
        onTap: onTap,
        child: ExcludeSemantics(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            decoration: BoxDecoration(
              color: filled ? AppColors.gold : Colors.transparent,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppColors.gold),
            ),
            child: Text(t,
                style: TextStyle(
                    color: filled ? AppColors.emeraldDark : AppColors.gold,
                    fontSize: 16,
                    fontWeight: FontWeight.w800)),
          ),
        ),
      ),
    );
  }

  Widget _hero(String name, DateTime time, int hh, int mm, int ss, {bool tomorrow = false}) {
    String two(int v) => v.toString().padLeft(2, '0');
    return Semantics(
      label: 'الصلاة القادمة $name ${clockText(time)}',
      child: ExcludeSemantics(
        child: Container(
          width: 310,
          padding: const EdgeInsets.all(3),
          decoration: const BoxDecoration(
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(155),
              topRight: Radius.circular(155),
              bottomLeft: Radius.circular(28),
              bottomRight: Radius.circular(28),
            ),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [AppColors.gold, Color(0xFFB8892B), Color(0xFF7A5612)],
              stops: [0, 0.6, 1],
            ),
          ),
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 40, 12, 18),
            decoration: const BoxDecoration(
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(152),
                topRight: Radius.circular(152),
                bottomLeft: Radius.circular(25),
                bottomRight: Radius.circular(25),
              ),
              gradient: RadialGradient(
                center: Alignment(0, -0.6),
                radius: 1.0,
                colors: [Color(0xFF12755A), Color(0xFF052D23)],
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(tomorrow ? 'الصلاة القادمة غدًا' : 'الصلاة القادمة',
                    style: const TextStyle(color: AppColors.gold, fontSize: 16, fontWeight: FontWeight.w700)),
                Text(name,
                    style: const TextStyle(fontSize: 54, fontWeight: FontWeight.w800, height: 1.25)),
                Text(clockText(time),
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(color: AppColors.muted, fontSize: 17)),
                const SizedBox(height: 14),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _box(two(ss), 'ثانية'),
                      const SizedBox(width: 10),
                      _box(two(mm), 'دقيقة'),
                      const SizedBox(width: 10),
                      _box(two(hh), 'ساعة'),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _box(String v, String l) {
    return Container(
      width: 64,
      height: 54,
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.28),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.35)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(v, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, height: 1.1)),
          Text(l, style: const TextStyle(fontSize: 11, color: AppColors.gold, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _row(Prayer p, PrayerDay today, NextPrayer next) {
    final t = today[p];
    final isNext = next.prayer == p && next.time == t;
    final past = !isNext && t.isBefore(_now.toUtc());
    final sun = p == Prayer.sunrise;
    final fg = isNext ? AppColors.emeraldDark : (sun ? AppColors.muted : Colors.white);
    final hasBell = !sun;
    final on = _s.alertOn[p] ?? false;
    final name = prayerNamesAr[p]!;
    return Opacity(
      opacity: past ? 0.5 : 1,
      child: Container(
        height: sun ? 42 : 48,
        margin: const EdgeInsets.only(bottom: 7),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: isNext ? null : Colors.white.withValues(alpha: 0.06),
          gradient: isNext
              ? const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFFF6D977), AppColors.goldDeep])
              : null,
          border: isNext ? null : Border.all(color: AppColors.gold.withValues(alpha: 0.18)),
          boxShadow: isNext
              ? [BoxShadow(color: AppColors.gold.withValues(alpha: 0.3), blurRadius: 22, offset: const Offset(0, 6))]
              : null,
        ),
        child: Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: sun ? Colors.transparent : (isNext ? AppColors.emeraldDark : AppColors.gold),
                border: sun ? Border.all(color: AppColors.muted, width: 2) : null,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Semantics(
                label: '$name ${clockText(t)}',
                child: ExcludeSemantics(
                  child: Text(name,
                      style: TextStyle(color: fg, fontSize: sun ? 17 : 21, fontWeight: FontWeight.w700)),
                ),
              ),
            ),
            ExcludeSemantics(
              child: Text(clockText(t),
                  textDirection: TextDirection.ltr,
                  style: TextStyle(color: fg, fontSize: sun ? 17 : 21, fontWeight: FontWeight.w800)),
            ),
            if (hasBell)
              Semantics(
                button: true,
                toggled: on,
                label: 'تنبيه $name ${on ? 'مفعّل' : 'متوقف'}',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _s.setAlert(p, !on),
                  child: Padding(
                    padding: const EdgeInsets.only(right: 12, left: 4),
                    child: Icon(on ? Icons.notifications_active_rounded : Icons.notifications_off_outlined,
                        size: 22, color: isNext ? AppColors.emeraldDark : (on ? AppColors.gold : AppColors.muted)),
                  ),
                ),
              )
            else
              const SizedBox(width: 38),
          ],
        ),
      ),
    );
  }
}

class _SettingsSheet extends StatefulWidget {
  const _SettingsSheet({required this.locate, required this.startOnCities, required this.scheduled});
  final Future<void> Function() locate;
  final bool startOnCities;
  final int scheduled;

  @override
  State<_SettingsSheet> createState() => _SettingsSheetState();
}

class _SettingsSheetState extends State<_SettingsSheet> {
  final _s = PrayerSettings.shared;
  late bool _cities = widget.startOnCities;
  String _note = '';

  @override
  void initState() {
    super.initState();
    _s.addListener(_r);
  }

  @override
  void dispose() {
    _s.removeListener(_r);
    super.dispose();
  }

  void _r() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.of(context).size.height * 0.82;
    return SizedBox(
      height: h,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
          child: _cities ? _cityList() : _main(),
        ),
      ),
    );
  }

  Widget _title(String t) => Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 8),
        child: Text(t, style: const TextStyle(color: AppColors.gold, fontSize: 18, fontWeight: FontWeight.w800)),
      );

  Widget _tile(String label, {String? sub, VoidCallback? onTap, Widget? trailing, bool selected = false}) {
    return Semantics(
      button: true,
      label: label,
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ExcludeSemantics(
          child: Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: selected ? AppColors.gold.withValues(alpha: 0.16) : Colors.white.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: selected ? AppColors.gold : AppColors.gold.withValues(alpha: 0.18)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                      if (sub != null)
                        Text(sub, style: const TextStyle(fontSize: 13, color: AppColors.muted)),
                    ],
                  ),
                ),
                if (trailing != null) trailing,
                if (selected) const Icon(Icons.check_circle_rounded, color: AppColors.gold),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _main() {
    return ListView(
      children: [
        const Text('الموقع والإعدادات',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
        _title('الموقع'),
        _tile('استخدام موقعي الحالي',
            sub: _s.hasPlace && _s.fromGps ? 'الحالي: ${_s.placeName}' : null, onTap: () async {
          setState(() => _note = 'جارٍ تحديد الموقع…');
          await widget.locate();
          if (mounted) setState(() => _note = _s.fromGps ? 'تم تحديث موقعك' : 'تعذّر تحديد الموقع');
        }),
        _tile('اختيار مدينة',
            sub: _s.hasPlace && !_s.fromGps ? 'الحالية: ${_s.placeName}' : null,
            onTap: () => setState(() => _cities = true)),
        if (_note.isNotEmpty)
          Text(_note, style: const TextStyle(color: AppColors.muted, fontSize: 14)),
        _title('طريقة الحساب'),
        _tile('تلقائي حسب الموقع',
            sub: _s.hasPlace ? defaultMethodFor(_s.lat!, _s.lon!).nameAr : null,
            selected: _s.methodId == null,
            onTap: () => _s.setMethod(null)),
        for (final m in kMethods)
          _tile(m.nameAr, selected: _s.methodId == m.id, onTap: () => _s.setMethod(m.id)),
        _title('وقت العصر'),
        _tile('العصر، الجمهور', sub: 'ظل الشيء مثله', selected: !_s.hanafi, onTap: () => _s.setHanafi(false)),
        _tile('العصر، الحنفي', sub: 'ظل الشيء مثليه', selected: _s.hanafi, onTap: () => _s.setHanafi(true)),
        _title('التنبيهات'),
        _tile('تنبيه قبل الصلاة بعشر دقائق',
            selected: _s.preAlert, onTap: () => _s.setPreAlert(!_s.preAlert)),
        _tile('تجربة التنبيه', sub: 'يصلك إشعار بعد ثوانٍ، حتى لو أغلقت التطبيق', onTap: () async {
          await PrayerService.shared.askNotificationPermission();
          await PrayerService.shared.testAlert(_s);
          if (mounted) setState(() => _note = 'سيصلك التنبيه بعد ١٠ ثوانٍ');
        }),
        if (widget.scheduled >= 0)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text('تنبيهات مجدولة للأيام القادمة: ${toArabicDigits(widget.scheduled)}',
                style: const TextStyle(color: AppColors.muted, fontSize: 13)),
          ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _cityList() {
    String? last;
    final items = <Widget>[];
    for (final c in kCities) {
      if (c.country != last) {
        items.add(_title(c.country));
        last = c.country;
      }
      items.add(_tile(c.name,
          selected: _s.hasPlace && !_s.fromGps && _s.placeName == c.name,
          onTap: () async {
        await _s.setPlace(c.lat, c.lon, c.name, gps: false);
        if (mounted) Navigator.of(context).pop();
      }));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(child: Text('اختر مدينتك', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800))),
            Semantics(
              button: true,
              label: 'رجوع',
              child: IconButton(
                onPressed: () => setState(() => _cities = false),
                icon: const Icon(Icons.arrow_forward_rounded, color: AppColors.gold),
              ),
            ),
          ],
        ),
        Expanded(child: ListView(children: items)),
      ],
    );
  }
}

class _StarPattern extends CustomPainter {
  const _StarPattern();
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.gold.withValues(alpha: 0.07)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    const cell = 60.0;
    for (var y = 0.0; y < size.height + cell; y += cell) {
      for (var x = 0.0; x < size.width + cell; x += cell) {
        final c = Offset(x + cell / 2, y + cell / 2);
        final path = Path();
        for (var i = 0; i < 16; i++) {
          final r = i.isEven ? 24.0 : 12.0;
          final a = i * math.pi / 8 - math.pi / 2;
          final p = Offset(c.dx + r * math.cos(a), c.dy + r * math.sin(a));
          i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
        }
        path.close();
        canvas.drawPath(path, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
