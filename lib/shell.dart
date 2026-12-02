import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'alarm/alarm.dart';
import 'clock_watch.dart';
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
  int _from = 0;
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
    unawaited(_refreshIfNeeded());
  }

  /// Rebuilds the alerts when the time zone or the clock offset changed, and
  /// otherwise at most every three hours when the app is opened.
  Future<void> _refreshIfNeeded() async {
    try {
      final clockChanged = await ClockWatch.changedSinceLastCheck();
      if (!clockChanged && DateTime.now().difference(_refilled) < const Duration(hours: 3)) return;
      _refilled = DateTime.now();
      if (clockChanged) await ClockWatch.rebuildPrayerAlerts();
      unawaited(ReminderService.shared.reschedule());
      unawaited(AlarmService.rescheduleAll());
    } catch (e, s) {
      debugPrint('refresh on resume failed: $e\n$s');
    }
  }

  @override
  void dispose() {
    kTabRequest.removeListener(_tabRequested);
    kRingTap.removeListener(_ringTapped);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _go(int i) {
    if (i == _tab) return;
    setState(() {
      _from = _tab;
      _tab = i;
    });
  }

  void _tabRequested() {
    final t = kTabRequest.value;
    if (t >= 0 && mounted) _go(t);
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
    // Android back on a tab other than the first one goes to the first tab
    // instead of closing the app.
    return PopScope(
      canPop: _tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _tab != 0) _go(0);
      },
      child: Scaffold(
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
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            for (var i = 0; i < pages.length; i++)
                              _TabSlot(
                                active: i == _tab,
                                // pages enter from the side their tab sits on
                                dx: _tab > _from ? -0.05 : 0.05,
                                child: i == 0
                                    ? pages[i]
                                    : Padding(
                                        padding: EdgeInsets.only(bottom: shown ? kMiniPlayerHeight : 0),
                                        child: pages[i],
                                      ),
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
                  child: SizedBox(
                    height: 62,
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: AnimatedAlign(
                            duration: const Duration(milliseconds: 200),
                            curve: Curves.easeOutCubic,
                            alignment: AlignmentDirectional(-1 + 2 * _tab / 4, 0),
                            child: FractionallySizedBox(
                              widthFactor: 0.2,
                              heightFactor: 1,
                              child: Container(
                                margin: const EdgeInsets.symmetric(horizontal: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE2BF6A),
                                  borderRadius: BorderRadius.circular(22),
                                ),
                              ),
                            ),
                          ),
                        ),
                        Row(
                          children: [
                            _item(0, Icons.radio_rounded, 'الإذاعة'),
                            _item(1, Icons.mic_none_rounded, 'القرّاء'),
                            _item(2, Icons.schedule_rounded, 'الصلاة'),
                            _item(3, Icons.today_rounded, 'اليوم'),
                            _item(4, Icons.tune_rounded, 'الإعدادات'),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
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
          onTap: () => _go(i),
          child: PressScale(
            child: ExcludeSemantics(
              child: Container(
                height: 62,
                margin: const EdgeInsets.symmetric(horizontal: 2),
                color: Colors.transparent,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AnimatedScale(
                      scale: on ? 1.12 : 1,
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutBack,
                      child: TweenAnimationBuilder<Color?>(
                        tween: ColorTween(end: on ? dark : AppColors.muted),
                        duration: const Duration(milliseconds: 220),
                        builder: (_, c, __) => Icon(icon, color: c, size: 28),
                      ),
                    ),
                    AnimatedDefaultTextStyle(
                      duration: const Duration(milliseconds: 220),
                      style: TextStyle(
                          fontFamily: 'NotoSansArabic',
                          color: on ? dark : AppColors.muted,
                          fontSize: 15,
                          fontWeight: on ? FontWeight.w800 : FontWeight.w600),
                      maxLines: 1,
                      child: Text(label, maxLines: 1),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One tab page. Only the active page is shown (the others stay alive but
/// hidden, so nothing reloads). The page that becomes active fades in while
/// sliding a little from the side.
class _TabSlot extends StatefulWidget {
  const _TabSlot({required this.active, required this.dx, required this.child});
  final bool active;
  final double dx;
  final Widget child;

  @override
  State<_TabSlot> createState() => _TabSlotState();
}

class _TabSlotState extends State<_TabSlot> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 200), value: widget.active ? 1 : 0);
  late final Animation<double> _in = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);
  late final Animation<double> _out = CurvedAnimation(parent: _c, curve: Curves.easeInCubic);

  @override
  void didUpdateWidget(_TabSlot old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) {
      _c.forward(from: 0);
    } else if (!widget.active && old.active) {
      // The page being left fades out while the new one fades in, so there
      // is never an empty frame between the two.
      _c.reverse(from: 1);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      child: RepaintBoundary(child: widget.child),
      builder: (_, child) {
        final hidden = !widget.active && _c.value == 0;
        final opacity = widget.active ? _in.value : _out.value;
        return Offstage(
          offstage: hidden,
          child: TickerMode(
            enabled: !hidden,
            child: IgnorePointer(
              ignoring: !widget.active,
              child: Opacity(
                opacity: opacity.clamp(0.0, 1.0),
                child: FractionalTranslation(
                  translation: Offset(widget.active ? widget.dx * (1 - _in.value) : 0, 0),
                  child: child,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
