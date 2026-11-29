import 'package:flutter/material.dart';

import '../reminders/settings.dart';
import '../theme.dart';
import '../ui_kit.dart';
import 'alarm.dart';

/// Opens over everything when a ringing alarm is tapped (or wakes the phone).
class RingScreen extends StatelessWidget {
  const RingScreen({super.key, required this.info});
  final RingInfo info;

  Future<void> _stop(BuildContext context) async {
    await AlarmActions.stop(info.id);
    if (context.mounted) Navigator.of(context).pop();
  }

  Future<void> _snooze(BuildContext context) async {
    await AlarmActions.snooze(info.encode());
    await AlarmActions.stop(info.id);
    if (context.mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return Scaffold(
      body: WqBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
            child: Column(
              children: [
                const Spacer(),
                Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    color: kGold.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(40),
                    border: Border.all(color: kGold.withValues(alpha: 0.6), width: 1.5),
                  ),
                  child: const Icon(Icons.alarm_rounded, color: kGold, size: 64),
                ),
                const SizedBox(height: 28),
                Text(info.title, textAlign: TextAlign.center, style: kufi(36)),
                const SizedBox(height: 10),
                Text(info.body,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: kCream, fontSize: 22, height: 1.5)),
                const SizedBox(height: 10),
                Text(
                    arDigits('${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}'),
                    style: const TextStyle(color: AppColors.muted, fontSize: 24)),
                const Spacer(),
                SizedBox(
                  width: double.infinity,
                  child: WqBtn('إيقاف', () => _stop(context), size: 26),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: WqBtn('غفوة', () => _snooze(context),
                      filled: false, size: 24, shown: 'غفوة ${arDigits(info.cfg.snoozeMin)} دقائق'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
