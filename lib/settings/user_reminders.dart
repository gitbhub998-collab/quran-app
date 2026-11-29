import 'package:flutter/material.dart';

import '../alarm/alarm.dart';
import '../reminders/settings.dart';
import '../theme.dart';
import '../ui_kit.dart';
import 'ring_options.dart';

String dateAr(DateTime d) =>
    '${kDaysAr[d.weekday - 1]} ${arDigits(d.day)} ${kMonthsAr[d.month - 1]}';

String time12(DateTime t) {
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  return '${arDigits(h)}:${arDigits(t.minute.toString().padLeft(2, '0'))} ${t.hour < 12 ? 'ص' : 'م'}';
}

/// "تذكيراتي": the reminders the user wrote.
class UserRemindersPage extends StatefulWidget {
  const UserRemindersPage({super.key, this.openNew = false});
  final bool openNew;

  @override
  State<UserRemindersPage> createState() => _UserRemindersPageState();
}

class _UserRemindersPageState extends State<UserRemindersPage> {
  final _a = AlarmStore.shared;

  @override
  void initState() {
    super.initState();
    _a.addListener(_r);
    if (widget.openNew) WidgetsBinding.instance.addPostFrameCallback((_) => _edit(null));
  }

  @override
  void dispose() {
    _a.removeListener(_r);
    super.dispose();
  }

  void _r() {
    if (mounted) setState(() {});
  }

  Future<void> _edit(UserReminder? r) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ReminderEditor(existing: r)));
  }

  Future<void> _delete(UserReminder r) async {
    await _a.update((s) => s.reminders.removeWhere((x) => x.id == r.id));
    await AlarmService.rescheduleAll();
  }

  @override
  Widget build(BuildContext context) {
    final list = [..._a.reminders]..sort((x, y) => x.whenMs.compareTo(y.whenMs));
    final now = DateTime.now();
    return Scaffold(
      body: WqBackground(
        child: Column(children: [
          const WqHero(title: 'تذكيراتي', subtitle: 'مواعيدك المهمة بتنبيه يناسبك', photo: 'assets/cards/c14.jpg', height: 150, alignY: -0.76, titleSize: 36),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                if (list.isEmpty)
                  WqCard(icon: Icons.event_outlined, title: 'لا توجد تذكيرات', children: const [
                    Padding(
                      padding: EdgeInsets.only(bottom: 14),
                      child: Text('اضغط تذكير جديد لتكتب أول موعد',
                          style: TextStyle(color: AppColors.muted, fontSize: 19)),
                    ),
                  ]),
                for (final r in list)
                  WqCard(icon: r.ring.ring ? Icons.alarm_rounded : Icons.event_outlined, title: r.title, children: [
                    WqRow(
                      first: true,
                      title: '${dateAr(r.when)}، ${time12(r.when)}',
                      sub: [
                        if (!r.when.isAfter(now)) 'انتهى' else if (r.ring.ring) 'يرنّ كالمنبه' else 'إشعار عادي',
                        if (r.advanceMin > 0) 'وتنبيه قبلها ${AlarmService.adviceText(r.advanceMin).replaceFirst('بعد ', '')}',
                      ].join('، '),
                      onTap: () => _edit(r),
                      trailing: WqRound('حذف ${r.title}', Icons.delete_outline_rounded, () => _delete(r)),
                    ),
                  ]),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
                  child: WqBtn('تذكير جديد', () => _edit(null), size: 24),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: WqBtn('رجوع', () => Navigator.of(context).pop(), filled: false, size: 22),
                ),
              ],
            ),
          ),
        ]),
      ),
    );
  }
}

/// New reminder or edit of an existing one.
class ReminderEditor extends StatefulWidget {
  const ReminderEditor({super.key, this.existing});
  final UserReminder? existing;

  @override
  State<ReminderEditor> createState() => _ReminderEditorState();
}

class _ReminderEditorState extends State<ReminderEditor> {
  late final TextEditingController _title;
  late DateTime _when;
  int _advance = 0;
  late RingConfig _ring;
  String? _note;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _title = TextEditingController(text: e?.title ?? '');
    final soon = DateTime.now().add(const Duration(hours: 2));
    _when = e?.when ?? DateTime(soon.year, soon.month, soon.day, soon.hour, 0);
    _advance = e?.advanceMin ?? 0;
    _ring = e?.ring.copy() ?? RingConfig(ring: true);
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  void _setDay(DateTime d) => setState(
      () => _when = DateTime(d.year, d.month, d.day, _when.hour, _when.minute));

  Future<void> _pickTime() async {
    final res = await pickClock(context, _when.hour * 60 + _when.minute, 'وقت التذكير');
    if (res != null) {
      setState(() => _when = DateTime(_when.year, _when.month, _when.day, res ~/ 60, res % 60));
    }
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    if (title.isEmpty) {
      setState(() => _note = 'اكتب عنوان التذكير أولًا');
      return;
    }
    if (!_when.isAfter(DateTime.now())) {
      setState(() => _note = 'اختر موعدًا قادمًا');
      return;
    }
    final a = AlarmStore.shared;
    final e = widget.existing;
    await a.update((s) {
      if (e == null) {
        s.reminders.add(UserReminder(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            title: title,
            whenMs: _when.millisecondsSinceEpoch,
            advanceMin: _advance,
            ring: _ring));
      } else {
        final i = s.reminders.indexWhere((x) => x.id == e.id);
        if (i >= 0) {
          s.reminders[i] = UserReminder(
              id: e.id,
              title: title,
              whenMs: _when.millisecondsSinceEpoch,
              advanceMin: _advance,
              ring: _ring);
        }
      }
    });
    await AlarmService.rescheduleAll();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final days = _when.difference(DateTime(today.year, today.month, today.day)).inDays;
    return Scaffold(
      body: WqBackground(
        child: Column(children: [
          WqHero(
              title: widget.existing == null ? 'تذكير جديد' : 'تعديل التذكير',
              subtitle: 'الموعد والرنين',
              photo: 'assets/cards/c14.jpg',
              height: 130,
              alignY: -0.76,
              titleSize: 34),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 16),
              children: [
                WqCard(icon: Icons.event_outlined, title: 'الموعد', children: [
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Semantics(
                      textField: true,
                      label: 'عنوان التذكير',
                      child: TextField(
                        controller: _title,
                        textDirection: TextDirection.rtl,
                        style: const TextStyle(color: kCream, fontSize: 22),
                        decoration: InputDecoration(
                          hintText: 'عنوان التذكير',
                          hintStyle: const TextStyle(color: AppColors.muted, fontSize: 21),
                          filled: true,
                          fillColor: Colors.black.withValues(alpha: 0.18),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(18),
                              borderSide: BorderSide(color: kGold.withValues(alpha: 0.6))),
                          enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(18),
                              borderSide: BorderSide(color: kGold.withValues(alpha: 0.6))),
                          focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(18),
                              borderSide: const BorderSide(color: kGold, width: 2)),
                        ),
                      ),
                    ),
                  ),
                  WqRow(
                    title: 'اليوم',
                    sub: dateAr(_when),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      WqRound('يوم سابق', Icons.remove_rounded, () => _setDay(_when.subtract(const Duration(days: 1)))),
                      const SizedBox(width: 8),
                      WqRound('يوم لاحق', Icons.add_rounded, () => _setDay(_when.add(const Duration(days: 1)))),
                    ]),
                  ),
                  WqChips([
                    WqChip('اليوم', days == 0, () => _setDay(today)),
                    WqChip('غدًا', days == 1, () => _setDay(today.add(const Duration(days: 1)))),
                    WqChip('بعد أسبوع', days == 7, () => _setDay(today.add(const Duration(days: 7)))),
                    WqChip('بعد شهر', days == 30, () => _setDay(today.add(const Duration(days: 30)))),
                  ]),
                  WqRow(
                    title: 'الوقت',
                    onTap: _pickTime,
                    trailing: Text(time12(_when),
                        style: const TextStyle(color: kGold, fontSize: 24, fontWeight: FontWeight.w800)),
                  ),
                  const WqLabel('تنبيه قبل الموعد'),
                  WqChips([
                    WqChip('بدون', _advance == 0, () => setState(() => _advance = 0)),
                    WqChip('١٥ د', _advance == 15, () => setState(() => _advance = 15)),
                    WqChip('ساعة', _advance == 60, () => setState(() => _advance = 60)),
                    WqChip('يوم', _advance == 1440, () => setState(() => _advance = 1440)),
                  ]),
                ]),
                WqCard(icon: Icons.music_note_rounded, title: 'الرنين', children: [
                  RingOptions(cfg: _ring, onChanged: () => setState(() {})),
                ]),
                if (_note != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                    child: Text(_note!, style: const TextStyle(color: Color(0xFFFFB4A0), fontSize: 20)),
                  ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
            decoration: BoxDecoration(
              color: AppColors.emeraldDark,
              border: Border(top: BorderSide(color: kGold.withValues(alpha: 0.4))),
            ),
            child: SafeArea(
              top: false,
              child: Row(children: [
                Expanded(child: WqBtn('حفظ', _save, size: 22)),
                const SizedBox(width: 12),
                Expanded(child: WqBtn('إلغاء', () => Navigator.of(context).pop(), filled: false, size: 22)),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}
