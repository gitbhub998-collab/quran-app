import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../theme.dart';
import 'card_renderer.dart';
import 'service.dart';
import 'settings.dart';

/// "التذكير": verse / dhikr / dua rotation, water, quiet hours.
class RemindersScreen extends StatefulWidget {
  const RemindersScreen({super.key, this.autoStart = true});

  /// Tests turn this off so no plugin is touched.
  final bool autoStart;

  @override
  State<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends State<RemindersScreen> with WidgetsBindingObserver {
  final _s = ReminderSettings.shared;
  Timer? _debounce;
  String? _note;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _s.addListener(_changed);
    if (widget.autoStart) _start();
  }

  Future<void> _start() async {
    await _s.load();
    await ReminderService.shared.askPermission();
    unawaited(ReminderService.shared.reschedule());
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && widget.autoStart) {
      _s.load().then((_) => ReminderService.shared.reschedule());
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _s.removeListener(_changed);
    super.dispose();
  }

  void _apply(void Function(ReminderSettings s) f) {
    _s.update(f);
    if (!widget.autoStart) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 700), () {
      ReminderService.shared.reschedule();
    });
  }

  Future<void> _test(int kind, String what) async {
    if (!widget.autoStart) return;
    await ReminderService.shared.askPermission();
    await ReminderService.shared.testNow(kind);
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

  // ------------------------------------------------------------ pieces
  Widget _card(List<Widget> children) => Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.emeraldMid,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.goldDeep.withValues(alpha: 0.35)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
      );

  Widget _head(String title, String sub, {Widget? trailing}) => Row(
        children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title,
                  style: const TextStyle(
                      color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
              if (sub.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(sub, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
                ),
            ]),
          ),
          if (trailing != null) trailing,
        ],
      );

  Widget _switch(String label, bool v, ValueChanged<bool> on) => Semantics(
        label: label,
        toggled: v,
        onTap: () => on(!v),
        child: ExcludeSemantics(
          child: Switch(
            value: v,
            onChanged: on,
            activeThumbColor: AppColors.emeraldDark,
            activeTrackColor: AppColors.gold,
          ),
        ),
      );

  Widget _chip(String label, bool on, VoidCallback tap) => Semantics(
        button: true,
        selected: on,
        label: label,
        child: GestureDetector(
          onTap: tap,
          child: ExcludeSemantics(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: on ? AppColors.gold : AppColors.emerald.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(label,
                  style: TextStyle(
                      color: on ? AppColors.emeraldDark : Colors.white,
                      fontSize: 14,
                      fontWeight: on ? FontWeight.w800 : FontWeight.w500)),
            ),
          ),
        ),
      );

  Widget _round(String label, IconData icon, VoidCallback tap) => Semantics(
        button: true,
        label: label,
        child: GestureDetector(
          onTap: tap,
          child: ExcludeSemantics(
            child: Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration:
                  BoxDecoration(shape: BoxShape.circle, color: AppColors.emerald.withValues(alpha: 0.6)),
              child: Icon(icon, color: AppColors.gold, size: 26),
            ),
          ),
        ),
      );

  Widget _stepper(String minus, String plus, String value, VoidCallback onMinus, VoidCallback onPlus) =>
      Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          _round(plus, Icons.add_rounded, onPlus),
          SizedBox(
            width: 150,
            child: Text(value,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: AppColors.gold, fontSize: 22, fontWeight: FontWeight.w800)),
          ),
          _round(minus, Icons.remove_rounded, onMinus),
        ]),
      );

  Widget _button(String label, VoidCallback tap, {bool primary = false, String? shown}) => Semantics(
        button: true,
        label: label,
        child: GestureDetector(
          onTap: tap,
          child: ExcludeSemantics(
            child: Container(
              height: 46,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                color: primary ? AppColors.gold : AppColors.emerald.withValues(alpha: 0.6),
              ),
              child: Text(shown ?? label,
                  style: TextStyle(
                      color: primary ? AppColors.emeraldDark : Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w800)),
            ),
          ),
        ),
      );

  String _intervalText(int sec) {
    if (sec < 60) return '${arDigits(sec)} ثانية';
    final m = sec ~/ 60;
    if (m == 60) return 'ساعة';
    if (m == 120) return 'ساعتان';
    if (m % 60 == 0 && m <= 600) return '${arDigits(m ~/ 60)} ساعات';
    return '${arDigits(m)} دقيقة';
  }

  Future<void> _pickTime(bool start) async {
    var v = start ? _s.quietStart : _s.quietEnd;
    final res = await showDialog<int>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            backgroundColor: AppColors.emeraldMid,
            title: Text(start ? 'بداية الهدوء' : 'نهاية الهدوء',
                style: const TextStyle(color: AppColors.gold, fontSize: 18)),
            content: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              _round('زيادة الوقت', Icons.add_rounded, () => set(() => v = (v + 30) % 1440)),
              SizedBox(
                  width: 110,
                  child: Text(clockAr(v),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800))),
              _round('إنقاص الوقت', Icons.remove_rounded, () => set(() => v = (v - 30 + 1440) % 1440)),
            ]),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx, v),
                  child: const Text('تم', style: TextStyle(color: AppColors.gold, fontSize: 17))),
            ],
          ),
        ),
      ),
    );
    if (res != null) _apply((s) => start ? s.quietStart = res : s.quietEnd = res);
  }

  // ------------------------------------------------------------ build
  @override
  Widget build(BuildContext context) {
    final s = _s;
    final sec = s.intervalSec;
    const presets = [1800, 3600, 7200, 10800, 21600];
    final names = ['٣٠ دقيقة', 'ساعة', 'ساعتان', '٣ ساعات', '٦ ساعات'];
    final custom = !presets.contains(sec) && !(kTestIntervalSeconds > 0 && sec == kTestIntervalSeconds);
    final goal = s.waterGoal;
    final count = s.todayCount;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(4, 4, 4, 14),
              child: Text('التذكير',
                  style: TextStyle(
                      color: AppColors.gold, fontSize: 34, fontWeight: FontWeight.w800, height: 1.2)),
            ),
            _card([
              _head('تذكير آية وذكر ودعاء', 'آية ثم ذكر ثم دعاء، بالتناوب',
                  trailing: _switch('تفعيل تذكير الآيات', s.enabled, (v) => _apply((x) => x.enabled = v))),
              const SizedBox(height: 12),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (final (i, t) in ['آية', 'ذكر', 'دعاء', 'آية'].indexed) ...[
                  if (i > 0)
                    const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 6),
                        child: Icon(Icons.arrow_back_rounded, color: AppColors.muted, size: 16)),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      color: AppColors.emerald.withValues(alpha: 0.5),
                      border: i == 0 ? Border.all(color: AppColors.gold) : null,
                    ),
                    child: Text(t,
                        style: TextStyle(
                            color: i == 0 ? AppColors.gold : Colors.white, fontSize: 13)),
                  ),
                ],
              ]),
            ]),
            _card([
              _head('كل كم يصلك تذكير؟', 'اختر مدة جاهزة أو اضبطها بنفسك'),
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (var i = 0; i < presets.length; i++)
                  _chip(names[i], sec == presets[i], () => _apply((x) => x.intervalSec = presets[i])),
                if (kTestIntervalSeconds > 0)
                  _chip('اختبار ${arDigits(kTestIntervalSeconds)} ثانية', sec == kTestIntervalSeconds,
                      () => _apply((x) => x.intervalSec = kTestIntervalSeconds)),
                _chip('مخصص', custom, () {}),
              ]),
              _stepper(
                'إنقاص المدة',
                'زيادة المدة',
                _intervalText(sec),
                () => _apply((x) {
                  final m = (x.intervalSec / 60).round();
                  x.intervalSec = (m <= 15 ? 15 : ((m - 1) ~/ 15) * 15) * 60;
                }),
                () => _apply((x) {
                  final m = (x.intervalSec / 60).round();
                  x.intervalSec = ((m ~/ 15 + 1) * 15 > 1440 ? 1440 : (m ~/ 15 + 1) * 15) * 60;
                }),
              ),
              const SizedBox(height: 8),
              const Center(
                child: Text('من ١٥ دقيقة إلى ٢٤ ساعة، بخطوة ١٥ دقيقة',
                    style: TextStyle(color: AppColors.muted, fontSize: 12)),
              ),
            ]),
            _card([
              _head('ساعات الهدوء', 'لا تذكير ولا ماء في هذه الفترة',
                  trailing: _switch('ساعات الهدوء', s.quietOn, (v) => _apply((x) => x.quietOn = v))),
              const SizedBox(height: 12),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                _button('بداية الهدوء ${clockAr(s.quietStart)}', () => _pickTime(true),
                    shown: clockAr(s.quietStart)),
                const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10),
                    child: Text('إلى', style: TextStyle(color: AppColors.muted))),
                _button('نهاية الهدوء ${clockAr(s.quietEnd)}', () => _pickTime(false),
                    shown: clockAr(s.quietEnd)),
              ]),
              const SizedBox(height: 8),
              Center(
                child: Text(
                    s.quietOn
                        ? 'من ${clockAr(s.quietStart)} إلى ${clockAr(s.quietEnd)} لا يصلك شيء'
                        : 'مغلقة: يصلك التذكير في أي وقت',
                    style: const TextStyle(color: AppColors.muted, fontSize: 12)),
              ),
            ]),
            _card([
              _head('شرب الماء', 'هدفك اليوم ${arDigits(goal)} أكواب',
                  trailing: _switch('تذكير الماء', s.waterOn, (v) => _apply((x) => x.waterOn = v))),
              const SizedBox(height: 14),
              Center(
                child: Text('${arDigits(count)} من ${arDigits(goal)} أكواب',
                    style: const TextStyle(
                        color: AppColors.gold, fontSize: 26, fontWeight: FontWeight.w800)),
              ),
              const SizedBox(height: 10),
              Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
                for (var i = 0; i < goal; i++)
                  Container(
                    width: 30,
                    height: 12,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(6),
                      color: i < count ? AppColors.gold : Colors.white.withValues(alpha: 0.2),
                    ),
                  ),
              ]),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(
                    child: _button('شربت كوب', () {
                  _apply((x) => x.waterCount = x.todayCount + 1);
                }, primary: true)),
                const SizedBox(width: 10),
                _button('تراجع', () => _apply((x) => x.waterCount = x.todayCount - 1)),
              ]),
              const SizedBox(height: 14),
              const Text('كل كم تذكير بالماء؟',
                  style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final m in [60, 90, 120, 180])
                  _chip(
                      m == 60
                          ? 'ساعة'
                          : (m == 120 ? 'ساعتان' : (m == 180 ? '٣ ساعات' : '٩٠ دقيقة')),
                      s.waterIntervalMin == m,
                      () => _apply((x) => x.waterIntervalMin = m)),
              ]),
              _stepper('إنقاص الهدف', 'زيادة الهدف', '${arDigits(goal)} أكواب',
                  () => _apply((x) => x.waterGoal = goal > 1 ? goal - 1 : 1),
                  () => _apply((x) => x.waterGoal = goal < 16 ? goal + 1 : 16)),
            ]),
            _card([
              _head('تجربة الآن', 'يصلك إشعار حقيقي بعد ٦ ثوان'),
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 8, children: [
                _button('جرّب آية', () => _test(0, 'آية')),
                _button('جرّب ذكر', () => _test(1, 'ذكر')),
                _button('جرّب دعاء', () => _test(2, 'دعاء')),
                _button('جرّب الماء', () => _test(3, 'تذكير الماء')),
                // only in the test copy used by the automatic emulator test
                if (kTestIntervalSeconds > 0) _button('عرض كل البطاقات', _showAllCards),
              ]),
              if (_note != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(_note!, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
                ),
            ]),
            _card([
              _head('الشكل', 'خلفية البطاقة: بالتناوب على ١٤ صورة'),
            ]),
          ],
        ),
      ),
    );
  }
}
