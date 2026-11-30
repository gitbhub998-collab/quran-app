import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../alarm/alarm.dart';
import '../settings/user_reminders.dart' show time12;
import '../theme.dart';
import '../ui_kit.dart';
import 'card_renderer.dart';
import 'hub.dart';
import 'service.dart';
import 'today_header.dart';
import 'settings.dart';

/// "التذكير": what is live right now. Every choice lives in the Settings tab.
class RemindersScreen extends StatefulWidget {
  const RemindersScreen({super.key, this.autoStart = true});

  /// Tests turn this off so no plugin is touched.
  final bool autoStart;

  @override
  State<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends State<RemindersScreen> with WidgetsBindingObserver {
  final _s = ReminderSettings.shared;
  Timer? _debounce, _tick;
  String? _note;
  String _nextRotation = '';
  String _nextWater = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _s.addListener(_changed);
    if (widget.autoStart) {
      _start();
      _tick = Timer.periodic(const Duration(seconds: 20), (_) => _loadNext());
    }
  }

  Future<void> _start() async {
    await _s.load();
    await ReminderService.shared.askPermission();
    await ReminderService.shared.reschedule();
    await AlarmService.rescheduleAll();
    await _loadNext();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  /// The next verse / dhikr / dua and the next water reminder, from what the
  /// scheduler saved.
  Future<void> _loadNext() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.reload();
      final now = DateTime.now().millisecondsSinceEpoch;
      String pick(String key, bool rotation) {
        final list = (jsonDecode(p.getString(key) ?? '[]') as List).cast<List>();
        for (final e in list) {
          final ms = e[1] as int;
          if (ms > now) {
            final t = DateTime.fromMillisecondsSinceEpoch(ms);
            return rotation ? '${kKindTitles[(e[0] as int) % 3]}|${time12(t)}' : time12(t);
          }
        }
        return '';
      }

      final r = pick('rm_slots', true);
      final w = pick('rm_water_slots', false);
      if (mounted) {
        setState(() {
          _nextRotation = r;
          _nextWater = w;
        });
      }
    } catch (_) {}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && widget.autoStart) {
      _s.load().then((_) => ReminderService.shared.reschedule()).then((_) => _loadNext());
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _tick?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _s.removeListener(_changed);
    super.dispose();
  }

  void _apply(void Function(ReminderSettings s) f) {
    _s.update(f);
    if (!widget.autoStart) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 700), () async {
      await ReminderService.shared.reschedule();
      await _loadNext();
    });
  }

  Future<void> _confirmReset() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: kCardTop,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(28),
              side: BorderSide(color: kGold.withValues(alpha: 0.55), width: 1.5)),
          title: Text('إعادة ضبط العداد', style: kufi(24)),
          content: Text('يصير عدد الأكواب اليوم صفرًا.',
              style: const TextStyle(color: kCream, fontSize: 18)),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            WqBtn('إعادة ضبط', () => Navigator.pop(ctx, true), size: 20),
            WqBtn('إلغاء', () => Navigator.pop(ctx, false), filled: false, size: 20),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    _apply((x) => x.waterCount = 0);
    if (widget.autoStart) {
      await NotificationHub.plugin.cancel(kWaterProgressId);
      await NotificationHub.plugin.cancel(kWaterProgressId + 1);
    }
  }

  Future<void> _test(int kind, String what) async {
    if (!widget.autoStart) return;
    await ReminderService.shared.askPermission();
    if (kind == 4) {
      await AlarmService.testRing();
    } else {
      await ReminderService.shared.testNow(kind);
    }
    if (mounted) setState(() => _note = 'سيصلك $what بعد ٦ ثوان');
  }

  Future<void> _showAllCards() async {
    final imgs = <Uint8List>[];
    for (final look in kLooks) {
      imgs.add(await CardRenderer.text(
          look: look, title: 'ذكر', body: 'سبحان الله وبحمده', source: 'صحيح البخاري'));
    }
    if (!mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: GridView.count(
            crossAxisCount: 2,
            childAspectRatio: kCardW / kCardH,
            mainAxisSpacing: 2,
            crossAxisSpacing: 2,
            children: [for (final b in imgs) Image.memory(b, fit: BoxFit.cover)],
          ),
        ),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final s = _s;
    final goal = s.waterGoal;
    final count = s.todayCount;
    final frac = goal <= 0 ? 0.0 : (count / goal).clamp(0.0, 1.0);
    final parts = _nextRotation.split('|');
    return WqBackground(
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 14, 22, 0),
              child: Text('اليوم', style: kufi(36)),
            ),
            const TodayHeader(),
            WqCard(icon: Icons.water_drop_outlined, title: 'شرب الماء اليوم', children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: Text('${arDigits(count)} / ${arDigits(goal)}',
                            style: const TextStyle(color: kGold, fontSize: 46, fontWeight: FontWeight.w800)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Text('أكواب', style: TextStyle(color: AppColors.muted, fontSize: 22)),
                  ],
                ),
              ),
              if (goal > 0 && count >= goal)
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text('وصلت لهدفك اليوم', style: TextStyle(color: kCream, fontSize: 20, fontWeight: FontWeight.w700)),
                ),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: frac,
                  minHeight: 14,
                  backgroundColor: Colors.white.withValues(alpha: 0.18),
                  valueColor: const AlwaysStoppedAnimation<Color>(kGold),
                ),
              ),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(flex: 3, child: WqBtn('شربت كوب', () => _apply((x) => x.waterCount = x.todayCount + 1), size: 22)),
                const SizedBox(width: 10),
                Expanded(
                    flex: 2,
                    child: WqBtn('تراجع', () => _apply((x) => x.waterCount = x.todayCount - 1),
                        filled: false, size: 22)),
              ]),
              if (count > 0) ...[
                const SizedBox(height: 10),
                Center(child: WqBtn('إعادة ضبط', _confirmReset, filled: false, size: 18)),
              ],
              WqRow(
                title: s.waterOn ? 'التذكير القادم بالماء' : 'تذكير الماء مغلق',
                sub: s.waterOn ? (_nextWater.isEmpty ? 'لم يُجدول بعد' : _nextWater) : 'شغّله من الإعدادات',
              ),
            ]),
            WqCard(icon: Icons.notifications_none_rounded, title: 'التذكير القادم', children: [
              WqRow(
                first: true,
                title: !s.enabled || !s.kinds.any((k) => k)
                    ? 'تذكير الآيات مغلق'
                    : (parts.length == 2 ? parts[0] : 'لم يُجدول بعد'),
                sub: s.enabled && parts.length == 2 ? parts[1] : 'شغّله من الإعدادات',
              ),
            ]),
            WqCard(icon: Icons.touch_app_outlined, title: 'تجربة الآن', children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Wrap(spacing: 8, runSpacing: 8, children: [
                  WqBtn('جرّب آية', () => _test(0, 'آية'), filled: false, shown: 'آية', size: 20),
                  WqBtn('جرّب ذكر', () => _test(1, 'ذكر'), filled: false, shown: 'ذكر', size: 20),
                  WqBtn('جرّب دعاء', () => _test(2, 'دعاء'), filled: false, shown: 'دعاء', size: 20),
                  WqBtn('جرّب الماء', () => _test(3, 'تذكير الماء'), filled: false, shown: 'ماء', size: 20),
                  WqBtn('جرّب المنبه', () => _test(4, 'المنبه'), filled: false, shown: 'منبه', size: 20),
                  // only in the test copy used by the automatic emulator test
                  if (kTestIntervalSeconds > 0) WqBtn('عرض كل البطاقات', _showAllCards, filled: false, size: 20),
                ]),
              ),
              if (_note != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(_note!, style: const TextStyle(color: AppColors.muted, fontSize: 18)),
                ),
            ]),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 18, 22, 0),
              child: Semantics(
                button: true,
                label: 'افتح الإعدادات',
                child: GestureDetector(
                  onTap: () {
                    kTabRequest.value = -1;
                    kTabRequest.value = 4;
                  },
                  child: ExcludeSemantics(
                    child: const Text('لتغيير المواعيد والأهداف: الإعدادات',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: kGold, fontSize: 19, fontWeight: FontWeight.w700)),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
