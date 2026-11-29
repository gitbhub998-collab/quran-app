import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'prayer/prayer_ui.dart';
import 'reminders/reminders_ui.dart';
import 'radio/radio_screen.dart';
import 'reciters/quran_controller.dart';
import 'reciters/reciters_ui.dart';
import 'theme.dart';

/// Two sections: the live radio and the reciters, with the Quran mini player.
/// Height of the Quran mini player: 70 plus its padding.
const double kMiniPlayerHeight = 84;

class AppShell extends StatefulWidget {
  const AppShell({super.key, this.pages, this.mini, this.miniVisible});

  /// Tests inject plain pages, a mini player stand-in and its visibility.
  final List<Widget>? pages;
  final Widget? mini;
  final ValueListenable<bool>? miniVisible;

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
            child: ListenableBuilder(
              listenable: widget.miniVisible ?? QuranController.shared,
              builder: (context, _) {
                final shown = widget.miniVisible?.value ??
                    (QuranController.shared.surah != null &&
                        QuranController.shared.reciter != null);
                final pages = widget.pages ??
                    const [RadioScreen(bottomReserve: kMiniPlayerHeight), RecitersHome(), PrayerScreen(), RemindersScreen()];
                return Stack(
                  children: [
                    // The radio page keeps its full size and place: the mini
                    // player floats over its reserved bottom strip. The other
                    // pages make room for it.
                    Positioned.fill(
                      child: IndexedStack(
                        index: _tab,
                        children: [
                          for (var i = 0; i < pages.length; i++)
                            i == 0
                                ? pages[i]
                                : Padding(
                                    padding: EdgeInsets.only(bottom: shown ? kMiniPlayerHeight : 0),
                                    child: pages[i],
                                  ),
                        ],
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: widget.mini ?? MiniPlayer(controller: QuranController.shared),
                    ),
                  ],
                );
              },
            ),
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
                  _item(3, Icons.notifications_active_rounded, 'التذكير'),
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
