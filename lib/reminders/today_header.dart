import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../date_text.dart';
import '../prayer/calc.dart';
import '../prayer/service.dart';
import '../prayer/settings.dart';
import '../theme.dart';
import '../ui_kit.dart';
import 'content.dart';
import 'settings.dart' show arDigits;

/// Top of the "اليوم" tab: the date, the next prayer with a live countdown,
/// the other prayers of the day, and today's verse.
class TodayHeader extends StatefulWidget {
  const TodayHeader({super.key});

  @override
  State<TodayHeader> createState() => _TodayHeaderState();
}

class _TodayHeaderState extends State<TodayHeader> {
  final _s = PrayerSettings.shared;
  Timer? _tick;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _s.addListener(_changed);
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _s.removeListener(_changed);
    _tick?.cancel();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  void _open(int tab) {
    kTabRequest.value = -1;
    kTabRequest.value = tab;
  }

  String _two(int v) => v.toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    final dateLine = buildDateText(_now).split('\n');
    final verse = kVerses[(_now.difference(DateTime(2024)).inDays) % kVerses.length];
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(22, 0, 22, 0),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: Text('${dateLine[0]} هـ',
              style: const TextStyle(color: AppColors.muted, fontSize: 17, fontWeight: FontWeight.w600)),
        ),
      ),
      _prayerCard(),
      WqCard(icon: Icons.menu_book_outlined, title: 'آية اليوم', children: [
        Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 4),
          child: Text.rich(
            TextSpan(
              style: const TextStyle(color: kCream, fontSize: 26, height: 1.9),
              children: verse.quran
                  ? [
                      const TextSpan(text: kAyahOpen, style: TextStyle(color: kGold)),
                      TextSpan(text: ayahDisplay(verse.text), style: const TextStyle(fontFamily: 'KFGQPCHafs')),
                      const TextSpan(text: kAyahClose, style: TextStyle(color: kGold)),
                    ]
                  : [TextSpan(text: verse.text)],
            ),
            textAlign: TextAlign.center,
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(verse.source, style: const TextStyle(color: AppColors.muted, fontSize: 16)),
        ),
      ]),
    ]);
  }

  Widget _prayerCard() {
    final s = _s;
    if (!s.hasPlace) {
      return WqCard(icon: Icons.schedule_rounded, title: 'الصلاة القادمة', children: [
        WqRow(
          first: true,
          title: 'حدّد مدينتك لتظهر المواقيت',
          sub: 'من الإعدادات',
          trailing: WqBtn('الإعدادات', () => _open(4), filled: false, size: 18),
        ),
      ]);
    }
    final next = nextPrayerAfter(_now, s);
    final today = prayerDayFor(DateTime(_now.year, _now.month, _now.day), s);
    final secs = math.max(0, next.time.difference(_now.toUtc()).inSeconds);
    final hh = secs ~/ 3600, mm = (secs % 3600) ~/ 60, ss = secs % 60;
    final name = prayerNamesAr[next.prayer]!;
    final tomorrow = next.time.toLocal().day != _now.day;
    const others = [Prayer.dhuhr, Prayer.asr, Prayer.maghrib, Prayer.isha];
    return Semantics(
      button: true,
      label: 'الصلاة القادمة $name ${clockText(next.time)}',
      child: GestureDetector(
        onTap: () => _open(2),
        child: ExcludeSemantics(
          child: WqCard(icon: Icons.schedule_rounded, title: tomorrow ? 'الصلاة القادمة غدًا' : 'الصلاة القادمة', children: [
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(name, style: kufi(40)),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(arDigits('${_two(hh)}:${_two(mm)}:${_two(ss)}'),
                        style: const TextStyle(color: kCream, fontSize: 28, fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 2, bottom: 10),
              child: Text('${clockText(next.time)}${s.placeName.isEmpty ? '' : ' - ${s.placeName}'}',
                  style: const TextStyle(color: AppColors.muted, fontSize: 17)),
            ),
            Row(children: [
              for (final p in others)
                Expanded(
                  child: Column(children: [
                    Text(prayerNamesAr[p]!, style: const TextStyle(color: AppColors.muted, fontSize: 15)),
                    const SizedBox(height: 2),
                    Text(clockText(today[p]),
                        style: TextStyle(
                            color: next.prayer == p ? kGold : Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w800)),
                  ]),
                ),
            ]),
            const SizedBox(height: 10),
          ]),
        ),
      ),
    );
  }
}
