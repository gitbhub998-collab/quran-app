import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'alarm/alarm.dart';
import 'alarm/ring_screen.dart';
import 'prayer/prayer_ui.dart';
import 'reminders/hub.dart';
import 'settings/settings_screen.dart';
import 'reminders/reminders_ui.dart';
import 'radio/radio_screen.dart';
import 'reciters/quran_controller.dart';
import 'reciters/reciters_ui.dart';
import 'reminders/service.dart';
import 'reminders/settings.dart' show kTestIntervalSeconds;
import 'setup_screen.dart';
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

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  int _tab = 0;
  bool _ringOpen = false;
  DateTime _refilled = DateTime.now();

  @override
  void initState() {
    super.initState();
    kTabRequest.addListener(_tabRequested);
    kRingTap.addListener(_ringTapped);
    if (widget.pages == null) {
      WidgetsBinding.instance.addObserver(this);
      _checkLaunch();
      _firstRun();
    }
  }

  /// First launch only: one screen for the permissions the reminders need.
  /// Skipped in the emulator test builds, which drive the app by script.
  Future<void> _firstRun() async {
    if (kTestIntervalSeconds > 0) return;
    if (!await setupNeeded() || !mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SetupScreen()));
  }

  /// Coming back to the app tops the reminders up again (at most every 3 hours).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    if (DateTime.now().difference(_refilled) < const Duration(hours: 3)) return;
    _refilled = DateTime.now();
    ReminderService.shared.reschedule();
    AlarmService.rescheduleAll();
  }

  @override
  void dispose() {
    kTabRequest.removeListener(_tabRequested);
    kRingTap.removeListener(_ringTapped);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _tabRequested() {
    final t = kTabRequest.value;
    if (t >= 0 && mounted) setState(() => _tab = t);
  }

  void _ringTapped() {
    final p = kRingTap.value;
    if (p == null) return;
    kRingTap.value = null;
    _openRing(p);
  }

  /// The phone opened the app straight on a ringing alarm (lock screen).
  Future<void> _checkLaunch() async {
    try {
      await NotificationHub.init();
      final d = await NotificationHub.plugin.getNotificationAppLaunchDetails();
      final p = d?.notificationResponse?.payload;
      if (d?.didNotificationLaunchApp == true && (p ?? '').startsWith('ring:')) _openRing(p!);
    } catch (_) {}
  }

  Future<void> _openRing(String payload) async {
    final info = RingInfo.parse(payload);
    if (info == null || _ringOpen || !mounted) return;
    _ringOpen = true;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => RingScreen(info: info)));
    _ringOpen = false;
  }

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
                    const [
                      RadioScreen(bottomReserve: kMiniPlayerHeight),
                      RecitersHome(),
                      PrayerScreen(),
                      RemindersScreen(),
                      SettingsScreen()
                    ];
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
              border: Border(top: BorderSide(color: AppColors.goldDeep.withValues(alpha: 0.55), width: 1.5)),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
                child: Row(
                  children: [
                    _item(0, Icons.radio_rounded, 'الإذاعة'),
                    _item(1, Icons.mic_none_rounded, 'القرّاء'),
                    _item(2, Icons.schedule_rounded, 'الصلاة'),
                    _item(3, Icons.notifications_none_rounded, 'التذكير'),
                    _item(4, Icons.tune_rounded, 'الإعدادات'),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _item(int i, IconData icon, String label) {
    final on = _tab == i;
    const dark = AppColors.emeraldDark;
    return Expanded(
      child: Semantics(
        button: true,
        selected: on,
        label: label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => _tab = i),
          child: ExcludeSemantics(
            child: Container(
              height: 62,
              margin: const EdgeInsets.symmetric(horizontal: 2),
              decoration: BoxDecoration(
                color: on ? const Color(0xFFE2BF6A) : Colors.transparent,
                borderRadius: BorderRadius.circular(22),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, color: on ? dark : AppColors.muted, size: 28),
                  Text(label,
                      maxLines: 1,
                      style: TextStyle(
                          color: on ? dark : AppColors.muted,
                          fontSize: 15,
                          fontWeight: on ? FontWeight.w800 : FontWeight.w600)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
