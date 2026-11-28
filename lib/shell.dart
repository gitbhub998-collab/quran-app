import 'package:flutter/material.dart';

import 'prayer/prayer_ui.dart';
import 'radio/radio_screen.dart';
import 'reciters/quran_controller.dart';
import 'reciters/reciters_ui.dart';
import 'theme.dart';

/// Two sections: the live radio and the reciters, with the Quran mini player.
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          Expanded(
            child: IndexedStack(
              index: _tab,
              children: const [RadioScreen(), RecitersHome(), PrayerScreen()],
            ),
          ),
          Container(
            color: AppColors.emeraldDark,
            child: MiniPlayer(controller: QuranController.shared),
          ),
          Container(
            decoration: BoxDecoration(
              color: AppColors.emeraldDark,
              border: Border(top: BorderSide(color: AppColors.goldDeep.withValues(alpha: 0.4))),
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  _item(0, Icons.radio_rounded, 'الإذاعة'),
                  _item(1, Icons.record_voice_over_rounded, 'القرّاء'),
                  _item(2, Icons.mosque_rounded, 'الصلاة'),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _item(int i, IconData icon, String label) {
    final on = _tab == i;
    return Expanded(
      child: Semantics(
        button: true,
        selected: on,
        label: label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => _tab = i),
          child: SizedBox(
            height: 62,
            child: ExcludeSemantics(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, color: on ? AppColors.gold : AppColors.muted, size: 26),
                  Text(label,
                      style: TextStyle(
                          color: on ? AppColors.gold : AppColors.muted,
                          fontSize: 13,
                          fontWeight: on ? FontWeight.w800 : FontWeight.w500)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
