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
  );
}
