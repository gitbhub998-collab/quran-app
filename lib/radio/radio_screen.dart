import 'dart:math' as math;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:share_plus/share_plus.dart';

import '../date_text.dart';
import '../theme.dart';
import 'radio_controller.dart';
import 'stations.dart';

/// Set only by the CI test build so the sleep timer can be proven in seconds.
const int kTestSleepSeconds = int.fromEnvironment('TEST_SLEEP_SECONDS');

class RadioScreen extends StatefulWidget {
  const RadioScreen({
    super.key,
    this.controller,
    this.onShare,
    this.onTimer,
    this.dateText,
    this.bottomReserve = 0,
  });

  /// Space always kept free at the bottom (for the Quran mini player), so the
  /// page looks the same whether or not the mini player is showing.
  final double bottomReserve;

  /// Gregorian and Hijri date line shown under the header.
  final String? dateText;

  final VoidCallback? onShare;
  final VoidCallback? onTimer;

  /// Injectable for tests.
  final RadioController? controller;

  @override
  State<RadioScreen> createState() => _RadioScreenState();
}

class _RadioScreenState extends State<RadioScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final RadioController _c = widget.controller ?? RadioController.shared;
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  Timer? _dateTimer;
  late String _date = widget.dateText ?? buildDateText(DateTime.now());
  bool _askedNotifications = false;

  void _refreshDate() {
    _dateTimer?.cancel();
    if (widget.dateText != null) return;
    final now = DateTime.now();
    final text = buildDateText(now);
    if (text != _date && mounted) setState(() => _date = text);
    final nextMidnight = DateTime(now.year, now.month, now.day + 1);
    _dateTimer = Timer(nextMidnight.difference(now) + const Duration(seconds: 2), _refreshDate);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refreshDate();
  }

  Future<void> _togglePlay() async {
    // Starting playback: make sure the notification permission is handled first,
    // because without it Android 13+ hides the player notification.
    if (!_c.isWanted) {
      await _ensureNotificationPermission();
    }
    await _c.toggle();
  }

  Future<void> _ensureNotificationPermission() async {
    if (_askedNotifications) return;
    try {
      var status = await Permission.notification.status;
      if (status.isGranted) return;
      _askedNotifications = true;
      if (!mounted) return;
      final go = await showDialog<bool>(
        context: context,
        builder: (ctx) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            backgroundColor: const Color(0xFF0B3D2E),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
              side: const BorderSide(color: Color(0xFFF2CF6B), width: 1.5),
            ),
            title: const Text('إظهار مشغّل الراديو',
                style: TextStyle(color: Color(0xFFF2CF6B), fontWeight: FontWeight.w800, fontSize: 24)),
            content: const Text(
              'عشان يفضل الراديو شغّال في الخلفية ويظهر في الإشعارات وعلى شاشة القفل بأزرار التشغيل والإيقاف، لازم تسمح بالإشعارات.',
              style: TextStyle(color: Colors.white, fontSize: 19, height: 1.5),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('لاحقًا', style: TextStyle(color: Colors.white70, fontSize: 18)),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('السماح', style: TextStyle(color: Color(0xFFF2CF6B), fontSize: 20, fontWeight: FontWeight.w800)),
              ),
            ],
          ),
        ),
      );
      if (go != true) return;
      status = await Permission.notification.request();
      if (!status.isGranted && mounted) {
        final open = await showDialog<bool>(
          context: context,
          builder: (ctx) => Directionality(
            textDirection: TextDirection.rtl,
            child: AlertDialog(
              backgroundColor: const Color(0xFF0B3D2E),
              title: const Text('الإشعارات مغلقة',
                  style: TextStyle(color: Color(0xFFF2CF6B), fontWeight: FontWeight.w800, fontSize: 24)),
              content: const Text(
                'من غير إذن الإشعارات مش هيظهر مشغّل الراديو. افتح إعدادات التطبيق وفعّل الإشعارات.',
                style: TextStyle(color: Colors.white, fontSize: 19, height: 1.5),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('تخطي', style: TextStyle(color: Colors.white70, fontSize: 18)),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('فتح الإعدادات', style: TextStyle(color: Color(0xFFF2CF6B), fontSize: 20, fontWeight: FontWeight.w800)),
                ),
              ],
            ),
          ),
        );
        if (open == true) await openAppSettings();
      }
    } catch (_) {}
  }

  void _share() {
    final name = _c.station.title.replaceAll('\n', ' ');
    SharePlus.instance.share(ShareParams(
      text: 'أستمع الآن إلى $name بث مباشر على تطبيق القرآن',
    ));
  }

  Future<void> _openTimer() async {
    final remaining = _c.sleepRemaining;
    final choice = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: AppColors.emeraldMid,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('إيقاف تلقائي بعد',
                    style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: AppColors.gold)),
                const SizedBox(height: 14),
                if (kTestSleepSeconds > 0) _sheetButton(ctx, 'اختبار قصير', -1),
                for (final m in const [15, 30, 60])
                  _sheetButton(ctx, '${toArabicDigits(m)} دقيقة', m),
                if (remaining != null) _sheetButton(ctx, 'إلغاء المؤقت', 0),
              ],
            ),
          ),
        ),
      ),
    );
    if (choice == null) return;
    if (choice == 0) {
      _c.cancelSleepTimer();
    } else if (choice < 0) {
      _c.startSleepTimer(const Duration(seconds: kTestSleepSeconds));
    } else {
      _c.startSleepTimer(Duration(minutes: choice));
    }
  }

  Widget _sheetButton(BuildContext ctx, String label, int value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GestureDetector(
        onTap: () => Navigator.of(ctx).pop(value),
        child: Container(
          height: 60,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            color: Colors.white.withValues(alpha: 0.08),
            border: Border.all(color: AppColors.gold.withValues(alpha: 0.4)),
          ),
          child: Text(label,
              style: const TextStyle(
                  fontSize: 22, fontWeight: FontWeight.w700, color: Colors.white)),
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshDate();
    _c.addListener(_onChange);
    if (_c.isPlaying || _c.status == RadioStatus.loading) _anim.repeat();
  }

  void _onChange() {
    if (_c.isPlaying || _c.status == RadioStatus.loading) {
      if (!_anim.isAnimating) _anim.repeat();
    } else {
      _anim.stop();
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _dateTimer?.cancel();
    _c.removeListener(_onChange);
    _anim.dispose();
    super.dispose();
  }

  String get _statusText {
    switch (_c.status) {
      case RadioStatus.playing:
        return 'يعمل الآن';
      case RadioStatus.loading:
        return 'جاري التحميل...';
      case RadioStatus.retrying:
        return 'انقطع الاتصال، جاري إعادة المحاولة';
      case RadioStatus.offline:
        return 'تعذر الاتصال. تأكد من الإنترنت واضغط تشغيل';
      case RadioStatus.paused:
        return 'متوقف';
      case RadioStatus.idle:
        return 'اضغط تشغيل للاستماع';
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = _c.station;
    return Scaffold(
      body: SizedBox.expand(
        child: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -1),
            radius: 1.3,
            colors: [AppColors.emerald, AppColors.emeraldMid, AppColors.emeraldDark],
            stops: [0, 0.45, 1],
          ),
        ),
        child: Stack(
          children: [
            const Positioned.fill(child: CustomPaint(painter: _PatternPainter())),
            SafeArea(
              child: LayoutBuilder(
                builder: (context, box) {
                  // Everything stays on screen: on a short screen the whole
                  // page scales down a little instead of hiding the buttons.
                  return Padding(
                    padding: EdgeInsets.fromLTRB(20, 0, 20, widget.bottomReserve),
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.topCenter,
                      child: SizedBox(
                        width: math.max(box.maxWidth - 40, 350.0),
                        child: Column(
                          children: [
                            const SizedBox(height: 12),
                            _header(),
                            const SizedBox(height: 10),
                            _dateLine(),
                            const SizedBox(height: 16),
                            _hero(st),
                            const SizedBox(height: 18),
                            _stationSwitch(),
                            const SizedBox(height: 30),
                            _controls(),
                            const SizedBox(height: 14),
                            _statusLine(),
                            const SizedBox(height: 24),
                          ],
                        ),
                      ),
                    ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }

  Widget _dateLine() {
    return Text(
      _date,
      textAlign: TextAlign.center,
      style: const TextStyle(
          fontSize: 19, height: 1.4, fontWeight: FontWeight.w600, color: AppColors.muted),
    );
  }

  Widget _header() {
    final live = _c.isPlaying;
    return Row(
      children: [
        const Text('الراديو',
            style: TextStyle(
                fontSize: 34, fontWeight: FontWeight.w800, color: AppColors.gold)),
        const Spacer(),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: AppColors.gold.withValues(alpha: 0.5)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: live ? const Color(0xFFFF4B4B) : const Color(0xFF7A8F87),
                  boxShadow: live
                      ? const [BoxShadow(color: Color(0xFFFF4B4B), blurRadius: 12)]
                      : null,
                ),
              ),
              const SizedBox(width: 8),
              const Text('مباشر',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _hero(Station st) {
    return Center(
      child: Container(
        width: 270,
        height: 300,
        padding: const EdgeInsets.all(4),
        decoration: const BoxDecoration(
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(135),
            topRight: Radius.circular(135),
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
          decoration: const BoxDecoration(
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(131),
              topRight: Radius.circular(131),
              bottomLeft: Radius.circular(24),
              bottomRight: Radius.circular(24),
            ),
            gradient: RadialGradient(
              center: Alignment(0, -0.5),
              radius: 1.0,
              colors: [Color(0xFF12755A), Color(0xFF052D23)],
            ),
          ),
          child: Column(
            children: [
              const SizedBox(height: 22),
              const Icon(Icons.nightlight_round, color: AppColors.gold, size: 46),
              const SizedBox(height: 10),
              SizedBox(
                height: 90,
                child: AnimatedBuilder(
                  animation: _anim,
                  builder: (_, _) => _Bars(
                    t: _anim.value,
                    active: _c.isPlaying || _c.status == RadioStatus.loading,
                  ),
                ),
              ),
              const Spacer(),
              Padding(
                padding: const EdgeInsets.only(bottom: 26),
                child: Text(
                  st.title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 30,
                      height: 1.3,
                      fontWeight: FontWeight.w800,
                      color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stationSwitch() {
    return Row(
      children: [
        for (var i = 0; i < kStations.length; i++) ...[
          if (i > 0) const SizedBox(width: 12),
          Expanded(child: _stationButton(i)),
        ],
      ],
    );
  }

  Widget _stationButton(int i) {
    final s = kStations[i];
    final on = _c.stationIndex == i;
    return Semantics(
      button: true,
      selected: on,
      label: s.title.replaceAll('\n', ' '),
      child: GestureDetector(
        onTap: () => _c.selectStation(i),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          height: 84,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: on
                ? const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFFF6D977), AppColors.goldDeep])
                : null,
            color: on ? null : Colors.white.withValues(alpha: 0.07),
            border: on
                ? null
                : Border.all(
                    color: AppColors.gold.withValues(alpha: 0.35), width: 2),
            boxShadow: on
                ? [
                    BoxShadow(
                        color: AppColors.gold.withValues(alpha: 0.35),
                        blurRadius: 30,
                        offset: const Offset(0, 8))
                  ]
                : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(s.shortName,
                  style: TextStyle(
                      fontSize: 26,
                      height: 1.25,
                      fontWeight: FontWeight.w800,
                      color: on ? AppColors.emeraldMid : AppColors.muted)),
              Text(s.country,
                  style: TextStyle(
                      fontSize: 17,
                      height: 1.25,
                      fontWeight: FontWeight.w600,
                      color: on ? AppColors.emeraldMid : AppColors.muted)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _controls() {
    final busy = _c.status == RadioStatus.loading ||
        _c.status == RadioStatus.retrying;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _smallButton(Icons.share_rounded, 'مشاركة', widget.onShare ?? _share),
        const SizedBox(width: 30),
        Semantics(
          button: true,
          label: _c.wantsPlaying ? 'إيقاف' : 'تشغيل',
          child: GestureDetector(
            onTap: _togglePlay,
            child: Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.gold, width: 4),
                gradient: const RadialGradient(
                  colors: [Color(0xFF14785C), Color(0xFF07382B)],
                ),
                boxShadow: [
                  BoxShadow(
                      color: AppColors.gold.withValues(alpha: 0.35),
                      blurRadius: 36),
                ],
              ),
              child: busy
                  ? const Padding(
                      padding: EdgeInsets.all(34),
                      child: CircularProgressIndicator(
                          strokeWidth: 6, color: AppColors.gold),
                    )
                  : (_c.wantsPlaying
                      ? AnimatedBuilder(
                          animation: _anim,
                          builder: (_, _) => _CenterBars(t: _anim.value),
                        )
                      : const Icon(Icons.play_arrow_rounded,
                          size: 68, color: AppColors.gold)),
            ),
          ),
        ),
        const SizedBox(width: 30),
        _smallButton(Icons.bedtime_rounded, 'مؤقت الإيقاف',
            widget.onTimer ?? _openTimer),
      ],
    );
  }

  Widget _smallButton(IconData icon, String label, VoidCallback onTap) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 76,
          height: 76,
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.gold, width: 2.5),
          ),
          child: Container(
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Color(0xFFFFF4D2),
            ),
            child: Icon(icon, color: AppColors.emerald, size: 36),
          ),
        ),
      ),
    );
  }

  Widget _statusLine() {
    final warn = _c.status == RadioStatus.retrying ||
        _c.status == RadioStatus.offline;
    final left = _c.sleepRemaining;
    final timerText = left == null
        ? ''
        : '\nسيتوقف بعد ${toArabicDigits(left.inMinutes.remainder(60).toString().padLeft(2, '0'))}:'
            '${toArabicDigits(left.inSeconds.remainder(60).toString().padLeft(2, '0'))}';
    return Text(
      _statusText + timerText,
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: 19,
        fontWeight: FontWeight.w700,
        color: warn ? const Color(0xFFFFB4A8) : const Color(0xFF7EE0A9),
      ),
    );
  }
}

class _Bars extends StatelessWidget {
  const _Bars({required this.t, required this.active});
  final double t;
  final bool active;

  static const _base = [30.0, 55.0, 80.0, 45.0, 90.0, 60.0, 35.0, 70.0, 50.0, 28.0];

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var i = 0; i < _base.length; i++)
          Container(
            width: 9,
            height: active
                ? 18 +
                    (_base[i] - 18) *
                        (0.55 + 0.45 * math.sin(2 * math.pi * t + i * 0.9)).abs()
                : 14,
            margin: const EdgeInsets.symmetric(horizontal: 3.5),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(5),
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [AppColors.goldLight, AppColors.goldDeep],
              ),
            ),
          ),
      ],
    );
  }
}

class _PatternPainter extends CustomPainter {
  const _PatternPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = AppColors.gold.withValues(alpha: 0.10)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    const step = 60.0;
    for (double y = 0; y < size.height + step; y += step) {
      for (double x = 0; x < size.width + step; x += step) {
        final c = Offset(x + 30, y + 30);
        canvas.drawPath(_diamond(c, 28), p);
        canvas.drawPath(_diamond(c, 16), p);
      }
    }
  }

  Path _diamond(Offset c, double r) => Path()
    ..moveTo(c.dx, c.dy - r)
    ..lineTo(c.dx + r, c.dy)
    ..lineTo(c.dx, c.dy + r)
    ..lineTo(c.dx - r, c.dy)
    ..close();

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Three animated bars shown inside the play button while audio is playing.
class _CenterBars extends StatelessWidget {
  const _CenterBars({required this.t});
  final double t;

  @override
  Widget build(BuildContext context) {
    const phases = [0.0, 2.1, 4.2];
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        for (var i = 0; i < 3; i++)
          Container(
            width: 14,
            // Morphs between a round dot (14) and a tall bar (about 54).
            height: 14 + 40 * (0.5 + 0.5 * math.sin(2 * math.pi * t + phases[i])),
            margin: const EdgeInsets.symmetric(horizontal: 5),
            decoration: BoxDecoration(
              color: AppColors.gold,
              borderRadius: BorderRadius.circular(7),
            ),
          ),
      ],
    );
  }
}
