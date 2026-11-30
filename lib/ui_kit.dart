import 'package:flutter/material.dart';

import 'theme.dart';

/// Shared look of the Settings and Reminders pages: dark green, gold edges,
/// big Arabic type. Nothing under 17.
const String kKufi = 'NotoKufi';
const Color kGold = Color(0xFFE2BF6A);
const Color kCream = Color(0xFFFFF6DF);
const Color kCardTop = Color(0xFF0E4A3B);
const Color kCardBottom = Color(0xFF0A3A2D);
const Color kOffTrack = Color(0xFF2D5547);

TextStyle kufi(double size, {Color color = kGold}) =>
    TextStyle(fontFamily: kKufi, fontWeight: FontWeight.w700, fontSize: size, color: color, height: 1.3);

class WqHero extends StatelessWidget {
  const WqHero({
    super.key,
    required this.title,
    this.subtitle = '',
    this.photo = 'assets/cards/c04.jpg',
    this.height = 178,
    this.alignY = -0.64,
    this.titleSize = 40,
  });
  final String title, subtitle, photo;
  final double height, alignY, titleSize;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(34)),
      child: SizedBox(
        height: height + top,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(photo,
                fit: BoxFit.cover,
                alignment: Alignment(0, alignY),
                errorBuilder: (_, __, ___) => const ColoredBox(color: AppColors.emeraldMid)),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x8C031A14), Color(0x73031A14), Color(0xEB031A14)],
                  stops: [0, 0.4, 1],
                ),
              ),
            ),
            PositionedDirectional(
              start: 22,
              end: 22,
              bottom: 22,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: kufi(titleSize).copyWith(shadows: const [Shadow(blurRadius: 10)])),
                  if (subtitle.isNotEmpty)
                    Text(subtitle,
                        style: const TextStyle(
                            color: kCream,
                            fontSize: 19,
                            shadows: [Shadow(blurRadius: 8)])),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class WqCard extends StatelessWidget {
  const WqCard({super.key, required this.icon, required this.title, required this.children});
  final IconData icon;
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
            begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [kCardTop, kCardBottom]),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: kGold.withValues(alpha: 0.55), width: 1.5),
        boxShadow: const [BoxShadow(color: Color(0x73000000), blurRadius: 30, offset: Offset(0, 10))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: kGold.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(15),
                border: Border.all(color: kGold.withValues(alpha: 0.5)),
              ),
              child: Icon(icon, color: kGold, size: 26),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(title, style: kufi(24))),
          ]),
          const SizedBox(height: 6),
          ...children,
        ],
      ),
    );
  }
}

/// One row of a card: title, small line under it, something on the other side.
class WqRow extends StatelessWidget {
  const WqRow({super.key, required this.title, this.sub, this.trailing, this.onTap, this.first = false});
  final String title;
  final String? sub;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool first;

  @override
  Widget build(BuildContext context) {
    final body = Container(
      constraints: const BoxConstraints(minHeight: 68),
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        border: first ? null : Border(top: BorderSide(color: kGold.withValues(alpha: 0.22))),
      ),
      child: Row(children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title,
                  style: const TextStyle(color: kCream, fontSize: 21, fontWeight: FontWeight.w600, height: 1.35)),
              if (sub != null && sub!.isNotEmpty)
                Text(sub!,
                    style: const TextStyle(color: AppColors.muted, fontSize: 17, height: 1.45)),
            ],
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 10), trailing!],
      ]),
    );
    if (onTap == null) return body;
    return Semantics(
      button: true,
      label: title,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ExcludeSemantics(child: body),
      ),
    );
  }
}

class WqSwitch extends StatelessWidget {
  const WqSwitch({super.key, required this.label, required this.value, required this.onChanged});
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      toggled: value,
      onTap: () => onChanged(!value),
      child: ExcludeSemantics(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onChanged(!value),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: 62,
              height: 36,
              padding: const EdgeInsets.all(4),
              alignment: value ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
              decoration: BoxDecoration(
                color: value ? kGold : kOffTrack,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: value ? AppColors.emeraldDark : const Color(0xFFBFD6CC)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class WqChip extends StatelessWidget {
  const WqChip(this.label, this.on, this.tap, {super.key});
  final String label;
  final bool on;
  final VoidCallback tap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: on,
      label: label,
      child: GestureDetector(
        onTap: tap,
        child: ExcludeSemantics(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
            decoration: BoxDecoration(
              color: on ? kGold : Colors.transparent,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: on ? kGold : kGold.withValues(alpha: 0.7), width: 1.5),
            ),
            child: Text(label,
                style: TextStyle(
                    color: on ? AppColors.emeraldDark : kCream,
                    fontSize: 20,
                    fontWeight: on ? FontWeight.w800 : FontWeight.w600)),
          ),
        ),
      ),
    );
  }
}

class WqChips extends StatelessWidget {
  const WqChips(this.chips, {super.key});
  final List<Widget> chips;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 2, bottom: 14),
        child: Wrap(spacing: 7, runSpacing: 8, children: chips),
      );
}

class WqBtn extends StatelessWidget {
  const WqBtn(this.label, this.tap, {super.key, this.filled = true, this.shown, this.size = 19, this.expand = false});
  final String label;
  final VoidCallback tap;
  final bool filled, expand;
  final String? shown;
  final double size;

  @override
  Widget build(BuildContext context) {
    final child = Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: filled ? kGold : Colors.transparent,
        borderRadius: BorderRadius.circular(24),
        border: filled ? null : Border.all(color: kGold, width: 1.5),
      ),
      child: Text(shown ?? label,
          maxLines: 1,
          style: TextStyle(
              color: filled ? AppColors.emeraldDark : kGold, fontSize: size, fontWeight: FontWeight.w800)),
    );
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(onTap: tap, child: PressScale(child: ExcludeSemantics(child: child))),
    );
  }
}

class WqRound extends StatelessWidget {
  const WqRound(this.label, this.icon, this.tap, {super.key});
  final String label;
  final IconData icon;
  final VoidCallback tap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        child: GestureDetector(
          onTap: tap,
          child: PressScale(child: ExcludeSemantics(
            child: Container(
              width: 46,
              height: 46,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: kGold.withValues(alpha: 0.16),
                  border: Border.all(color: kGold.withValues(alpha: 0.6))),
              child: Icon(icon, color: kGold, size: 26),
            ),
          )),
        ),
      );
}

class WqLabel extends StatelessWidget {
  const WqLabel(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(0, 10, 0, 8),
        child: Text(text,
            style: const TextStyle(color: AppColors.muted, fontSize: 19, fontWeight: FontWeight.w600)),
      );
}

/// Page background: the app's green glow.
class WqBackground extends StatelessWidget {
  const WqBackground({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -1.1),
            radius: 1.4,
            colors: [Color(0xFF0B3F31), AppColors.emeraldDark],
            stops: [0, 0.6],
          ),
        ),
        child: child,
      );
}

const List<String> kMonthsAr = [
  'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
  'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
];
const List<String> kDaysAr = ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
