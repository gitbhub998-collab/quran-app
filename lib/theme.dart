import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Asks the app shell to open a tab (the value is the tab number).
final ValueNotifier<int> kTabRequest = ValueNotifier<int>(-1);

class AppColors {
  static const gold = Color(0xFFF2CF6B);
  static const goldDeep = Color(0xFFC99A2E);
  static const goldLight = Color(0xFFF9E29A);
  static const emerald = Color(0xFF0F6A50);
  static const emeraldMid = Color(0xFF07382B);
  static const emeraldDark = Color(0xFF031A14);
  static const text = Colors.white;
  static const muted = Color(0xFFCFE3DA);
}

ThemeData buildTheme() {
  return ThemeData(
    brightness: Brightness.dark,
    fontFamily: 'NotoSansArabic',
    scaffoldBackgroundColor: AppColors.emeraldDark,
    colorScheme: const ColorScheme.dark(
      primary: AppColors.gold,
      surface: AppColors.emeraldMid,
    ),
    useMaterial3: true,
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: WqPageTransitions(),
      TargetPlatform.iOS: WqPageTransitions(),
    }),
  );
}

/// Screens fade in and slide up a little, and fade out when closed.
class WqPageTransitions extends PageTransitionsBuilder {
  const WqPageTransitions();
  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> animation,
      Animation<double> secondaryAnimation, Widget child) {
    final curve = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
    final back = CurvedAnimation(parent: secondaryAnimation, curve: Curves.easeOutCubic);
    return FadeTransition(
      opacity: Tween<double>(begin: 0, end: 1).animate(curve),
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0, 0.04), end: Offset.zero).animate(curve),
        child: FadeTransition(
          opacity: Tween<double>(begin: 1, end: 0.6).animate(back),
          child: child,
        ),
      ),
    );
  }
}

/// Small shrink while a finger is down, so every press feels answered.
/// It only listens to the pointer and never takes the tap from its child.
class PressScale extends StatefulWidget {
  const PressScale({super.key, required this.child, this.scale = 0.94});
  final Widget child;
  final double scale;
  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;
  void _set(bool v) {
    if (mounted && _down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) => Listener(
        onPointerDown: (_) => _set(true),
        onPointerUp: (_) => _set(false),
        onPointerCancel: (_) => _set(false),
        child: AnimatedScale(
          scale: _down ? widget.scale : 1,
          duration: const Duration(milliseconds: 110),
          curve: Curves.easeOut,
          child: widget.child,
        ),
      );
}
