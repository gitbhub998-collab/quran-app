import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../theme.dart';
import 'data.dart';
import 'quran_controller.dart';

const _ar = '٠١٢٣٤٥٦٧٨٩';
String arNum(int n) =>
    n.toString().split('').map((c) => _ar[int.parse(c)]).join();

String fmtTime(Duration d) {
  final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  final text = d.inHours > 0 ? '${d.inHours}:$m:$s' : '$m:$s';
  return text
      .split('')
      .map((c) => RegExp(r'\d').hasMatch(c) ? _ar[int.parse(c)] : c)
      .join();
}

String initialOf(ReciterData r) {
  final n = r.name.replaceFirst('ال', '');
  return n.characters.first;
}

String fullNameOf(ReciterData r) {
  switch (r.id) {
    case 'mahmoud-husary_r2':
      return 'محمود خليل الحصري';
    case 'muhammad-minshawi_r4':
      return 'محمد صديق المنشاوي';
    default:
      return r.name;
  }
}

class AppBackground extends StatelessWidget {
  const AppBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF0B4A39),
            AppColors.emeraldMid,
            AppColors.emeraldDark,
          ],
        ),
      ),
      child: child,
    );
  }
}

/// Arch shaped avatar with the reciter's initial.
class ArchAvatar extends StatelessWidget {
  const ArchAvatar({
    super.key,
    required this.letter,
    this.width = 100,
    this.height = 120,
    this.glow = false,
  });
  final String letter;
  final double width;
  final double height;
  final bool glow;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(width / 2),
          bottom: const Radius.circular(14),
        ),
        border: Border.all(color: AppColors.goldDeep, width: 2.5),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF14785C), Color(0xFF07382B)],
        ),
        boxShadow: glow
            ? [
                BoxShadow(
                  color: AppColors.gold.withValues(alpha: 0.35),
                  blurRadius: 24,
                ),
              ]
            : null,
      ),
      child: Text(
        letter,
        style: TextStyle(
          color: AppColors.gold,
          fontSize: height * 0.5,
          fontWeight: FontWeight.w800,
          height: 1.1,
        ),
      ),
    );
  }
}

class GoldButton extends StatelessWidget {
  const GoldButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon = Icons.play_arrow_rounded,
  });
  final String label;
  final VoidCallback onTap;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 54,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: const LinearGradient(
              colors: [AppColors.goldLight, AppColors.gold, AppColors.goldDeep],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
          child: ExcludeSemantics(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: AppColors.emeraldDark, size: 30),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: const TextStyle(
                    color: AppColors.emeraldDark,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- home

class RecitersHome extends StatefulWidget {
  const RecitersHome({super.key});

  @override
  State<RecitersHome> createState() => _RecitersHomeState();
}

class _RecitersHomeState extends State<RecitersHome> {
  String _country = 'eg';

  List<ReciterData> get _list =>
      kReciters.where((r) => r.country == _country).toList();

  void _open(ReciterData r) {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => ReciterPage(reciter: r)));
  }

  @override
  Widget build(BuildContext context) {
    final featured = kReciters.firstWhere(
      (r) => r.id == 'abdulbasit-abdulsamad_r3',
    );
    final egCount = kReciters.where((r) => r.country == 'eg').length;
    final saCount = kReciters.where((r) => r.country == 'sa').length;
    return AppBackground(
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          children: [
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.asset(
                    'assets/art/logo.jpg',
                    width: 52,
                    height: 52,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'القرّاء',
                        style: TextStyle(
                          color: AppColors.gold,
                          fontSize: 34,
                          fontWeight: FontWeight.w800,
                          height: 1.1,
                        ),
                      ),
                      Text(
                        'اختر صوتك المفضّل',
                        style: TextStyle(color: AppColors.muted, fontSize: 15),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(30),
                border: Border.all(
                  color: AppColors.goldDeep.withValues(alpha: 0.5),
                ),
              ),
              child: Row(
                children: [
                  _tab('مصر', egCount, 'eg'),
                  _tab('السعودية', saCount, 'sa'),
                ],
              ),
            ),
            const SizedBox(height: 18),
            _featured(featured),
            const SizedBox(height: 22),
            Text(
              _country == 'eg' ? 'قرّاء مصر' : 'قرّاء السعودية',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 21,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 205,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _list.length,
                separatorBuilder: (_, __) => const SizedBox(width: 16),
                itemBuilder: (_, i) => _card(_list[i]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tab(String label, int count, String code) {
    final on = _country == code;
    return Expanded(
      child: Semantics(
        button: true,
        selected: on,
        label: label,
        child: GestureDetector(
          onTap: () => setState(() => _country = code),
          child: Container(
            height: 46,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: on
                  ? const LinearGradient(
                      colors: [AppColors.goldLight, AppColors.goldDeep],
                    )
                  : null,
            ),
            child: ExcludeSemantics(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      color: on ? AppColors.emeraldDark : AppColors.muted,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: on
                          ? AppColors.emeraldDark.withValues(alpha: 0.2)
                          : Colors.white12,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      arNum(count),
                      style: TextStyle(
                        color: on ? AppColors.emeraldDark : AppColors.muted,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _featured(ReciterData r) {
    final count = surahsOf(r).length;
    return Semantics(
      button: true,
      label: 'القارئ ${fullNameOf(r)}',
      child: GestureDetector(
        onTap: () => _open(r),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: AppColors.gold, width: 2),
            gradient: const LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [Color(0xFF127A5C), Color(0xFF07382B)],
            ),
          ),
          child: ExcludeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.goldDeep),
                  ),
                  child: const Text(
                    'الأكثر استماعًا',
                    style: TextStyle(color: AppColors.gold, fontSize: 13),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    ArchAvatar(letter: initialOf(r), width: 78, height: 98),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            fullNameOf(r),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 28,
                              fontWeight: FontWeight.w800,
                              height: 1.25,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'حفص عن عاصم · ${arNum(count)} سورة',
                            style: const TextStyle(
                              color: AppColors.gold,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                GoldButton(
                  label: 'استمع الآن',
                  onTap: () => QuranController.shared.start(r, 1),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _card(ReciterData r) {
    return Semantics(
      button: true,
      label: 'القارئ ${fullNameOf(r)}',
      child: GestureDetector(
        onTap: () => _open(r),
        child: SizedBox(
          width: 104,
          child: ExcludeSemantics(
            child: Column(
              children: [
                ArchAvatar(letter: initialOf(r), width: 100, height: 126),
                const SizedBox(height: 8),
                Text(
                  r.name,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    height: 1.2,
                  ),
                ),
                Text(
                  r.style,
                  style: const TextStyle(color: AppColors.muted, fontSize: 12),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- reciter page

class ReciterPage extends StatefulWidget {
  const ReciterPage({super.key, required this.reciter});
  final ReciterData reciter;

  @override
  State<ReciterPage> createState() => _ReciterPageState();
}

class _ReciterPageState extends State<ReciterPage> {
  String _query = '';
  bool _searching = false;

  @override
  Widget build(BuildContext context) {
    final r = widget.reciter;
    final all = surahsOf(r);
    final shown = _query.isEmpty
        ? all
        : all.where((s) => s.name.contains(_query)).toList();
    final q = QuranController.shared;
    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: ListenableBuilder(
                  listenable: q,
                  builder: (context, _) => ListView(
                    padding: const EdgeInsets.fromLTRB(18, 10, 18, 16),
                    children: [
                      Row(
                        children: [
                          Semantics(
                            button: true,
                            label: 'رجوع',
                            child: GestureDetector(
                              onTap: () => Navigator.of(context).pop(),
                              child: Container(
                                width: 46,
                                height: 46,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(color: AppColors.goldDeep),
                                ),
                                child: const Icon(
                                  Icons.chevron_right_rounded,
                                  color: AppColors.gold,
                                  size: 30,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ArchAvatar(
                            letter: initialOf(r),
                            width: 100,
                            height: 126,
                            glow: true,
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  fullNameOf(r),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 30,
                                    fontWeight: FontWeight.w800,
                                    height: 1.2,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    _chip('حفص عن عاصم'),
                                    _chip(r.style),
                                    _chip('${arNum(all.length)} سورة'),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      GoldButton(
                        label: 'ابدأ من ${all.first.name}',
                        onTap: () => q.start(r, all.first.number),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          const Text(
                            'السور',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const Spacer(),
                          Semantics(
                            button: true,
                            label: 'بحث',
                            child: GestureDetector(
                              onTap: () => setState(() {
                                _searching = !_searching;
                                if (!_searching) _query = '';
                              }),
                              child: const Row(
                                children: [
                                  Icon(
                                    Icons.search,
                                    color: AppColors.gold,
                                    size: 22,
                                  ),
                                  SizedBox(width: 4),
                                  Text(
                                    'بحث',
                                    style: TextStyle(
                                      color: AppColors.gold,
                                      fontSize: 15,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (_searching)
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: TextField(
                            autofocus: true,
                            onChanged: (v) => setState(() => _query = v.trim()),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                            ),
                            decoration: InputDecoration(
                              hintText: 'اسم السورة',
                              hintStyle: const TextStyle(
                                color: AppColors.muted,
                              ),
                              filled: true,
                              fillColor: Colors.black.withValues(alpha: 0.25),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                      const SizedBox(height: 10),
                      for (final s in shown) _surahRow(r, s, q),
                      if (shown.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(24),
                          child: Center(
                            child: Text(
                              'لا توجد نتائج',
                              style: TextStyle(
                                color: AppColors.muted,
                                fontSize: 16,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              MiniPlayer(controller: q),
            ],
          ),
        ),
      ),
    );
  }

  Widget _chip(String t) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
    decoration: BoxDecoration(
      color: Colors.black.withValues(alpha: 0.25),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: AppColors.goldDeep.withValues(alpha: 0.7)),
    ),
    child: Text(t, style: const TextStyle(color: AppColors.gold, fontSize: 13)),
  );

  Widget _surahRow(ReciterData r, SurahInfo s, QuranController q) {
    final current =
        q.active && q.reciter?.id == r.id && q.surah?.number == s.number;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        button: true,
        label: 'سورة ${s.name}',
        child: GestureDetector(
          onTap: () => q.start(r, s.number),
          child: Container(
            height: 70,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: current ? 0.35 : 0.22),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: current ? AppColors.gold : Colors.transparent,
                width: 1.5,
              ),
            ),
            child: ExcludeSemantics(
              child: Row(
                children: [
                  Transform.rotate(
                    angle: 0.785398,
                    child: Container(
                      width: 38,
                      height: 38,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: AppColors.goldDeep,
                          width: 1.6,
                        ),
                      ),
                      child: Transform.rotate(
                        angle: -0.785398,
                        child: Text(
                          arNum(s.number),
                          style: const TextStyle(
                            color: AppColors.gold,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 18),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.name,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                            height: 1.2,
                          ),
                        ),
                        Text(
                          s.makki ? 'مكية' : 'مدنية',
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (current)
                    Icon(
                      q.playing
                          ? Icons.graphic_eq_rounded
                          : Icons.pause_rounded,
                      color: AppColors.gold,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- mini player

class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key, required this.controller});
  final QuranController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final s = controller.surah;
        final r = controller.reciter;
        if (s == null || r == null) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 8),
          child: Semantics(
            button: true,
            label: 'مشغّل القرآن، سورة ${s.name}',
            child: GestureDetector(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  fullscreenDialog: true,
                  builder: (_) => NowPlayingPage(controller: controller),
                ),
              ),
              child: Container(
                height: 70,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(35),
                  border: Border.all(color: AppColors.gold, width: 1.8),
                  gradient: const LinearGradient(
                    colors: [Color(0xFF127A5C), Color(0xFF07382B)],
                  ),
                ),
                child: ExcludeSemantics(
                  child: Row(
                    children: [
                      Container(
                        width: 50,
                        height: 50,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.gold, width: 1.8),
                        ),
                        child: Text(
                          initialOf(r),
                          style: const TextStyle(
                            color: AppColors.gold,
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'سورة ${s.name}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              controller.failed
                                  ? 'تعذّر التشغيل، اضغط للمحاولة'
                                  : fullNameOf(r),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.gold,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Semantics(
                        button: true,
                        label: controller.playing
                            ? 'إيقاف مؤقت'
                            : 'تشغيل السورة',
                        child: GestureDetector(
                          onTap: controller.toggle,
                          child: Container(
                            width: 50,
                            height: 50,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: Color(0xFFFFF1CC),
                            ),
                            child: controller.loading && !controller.playing
                                ? const Padding(
                                    padding: EdgeInsets.all(14),
                                    child: CircularProgressIndicator(
                                      strokeWidth: 3,
                                      color: AppColors.emeraldDark,
                                    ),
                                  )
                                : Icon(
                                    controller.playing
                                        ? Icons.pause_rounded
                                        : Icons.play_arrow_rounded,
                                    color: AppColors.emeraldDark,
                                    size: 32,
                                  ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------- now playing

class NowPlayingPage extends StatelessWidget {
  const NowPlayingPage({super.key, required this.controller});
  final QuranController controller;

  Future<void> _sleepSheet(BuildContext context) async {
    final q = controller;
    final choice = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: AppColors.emeraldMid,
      builder: (_) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'مؤقّت النوم',
                  style: TextStyle(
                    color: AppColors.gold,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              for (final m in const [15, 30, 45, 60])
                ListTile(
                  title: Text(
                    '${arNum(m)} دقيقة',
                    style: const TextStyle(color: Colors.white, fontSize: 19),
                  ),
                  onTap: () => Navigator.of(context).pop(m),
                ),
              if (q.sleepRemaining != null)
                ListTile(
                  title: const Text(
                    'إلغاء المؤقّت',
                    style: TextStyle(color: AppColors.gold, fontSize: 19),
                  ),
                  onTap: () => Navigator.of(context).pop(0),
                ),
            ],
          ),
        ),
      ),
    );
    if (choice == null) return;
    if (choice == 0) {
      q.cancelSleep();
    } else {
      q.startSleep(Duration(minutes: choice));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          child: ListenableBuilder(
            listenable: controller,
            builder: (context, _) {
              final q = controller;
              final s = q.surah;
              final r = q.reciter;
              if (s == null || r == null) {
                return const Center(
                  child: Text(
                    'لا يوجد تشغيل',
                    style: TextStyle(color: Colors.white),
                  ),
                );
              }
              final total = q.duration ?? Duration.zero;
              final maxMs = total.inMilliseconds.toDouble();
              final posMs = q.position.inMilliseconds
                  .clamp(0, maxMs <= 0 ? 0 : maxMs.toInt())
                  .toDouble();
              return LayoutBuilder(
                builder: (context, box) {
                  final k = box.maxWidth < 340 ? 0.8 : 1.0;
                  final small = box.maxHeight < 620;
                  return SingleChildScrollView(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: box.maxHeight),
                      child: IntrinsicHeight(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(22, 10, 22, 16),
                          child: Column(
                            children: [
                              Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: Semantics(
                                  button: true,
                                  label: 'إغلاق',
                                  child: GestureDetector(
                                    onTap: () => Navigator.of(context).pop(),
                                    child: Container(
                                      width: 46,
                                      height: 46,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: AppColors.goldDeep,
                                        ),
                                      ),
                                      child: const Icon(
                                        Icons.keyboard_arrow_down_rounded,
                                        color: AppColors.gold,
                                        size: 30,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const Spacer(),
                              Container(
                                width: small ? 180 : 230,
                                height: small ? 200 : 270,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.vertical(
                                    top: Radius.circular(small ? 90 : 115),
                                    bottom: Radius.circular(22),
                                  ),
                                  border: Border.all(
                                    color: AppColors.gold,
                                    width: 3,
                                  ),
                                  gradient: const LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Color(0xFF14785C),
                                      Color(0xFF07382B),
                                    ],
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: AppColors.gold.withValues(
                                        alpha: 0.3,
                                      ),
                                      blurRadius: 30,
                                    ),
                                  ],
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Text(
                                      'سورة',
                                      style: TextStyle(
                                        color: AppColors.muted,
                                        fontSize: 18,
                                      ),
                                    ),
                                    FittedBox(
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 18,
                                        ),
                                        child: Text(
                                          s.name,
                                          style: const TextStyle(
                                            color: AppColors.gold,
                                            fontSize: 52,
                                            fontWeight: FontWeight.w800,
                                            height: 1.3,
                                          ),
                                        ),
                                      ),
                                    ),
                                    Text(
                                      s.makki ? 'مكية' : 'مدنية',
                                      style: const TextStyle(
                                        color: AppColors.muted,
                                        fontSize: 16,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Spacer(),
                              Text(
                                'سورة ${s.name}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 30,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                fullNameOf(r),
                                style: const TextStyle(
                                  color: AppColors.gold,
                                  fontSize: 19,
                                ),
                              ),
                              if (q.failed)
                                const Padding(
                                  padding: EdgeInsets.only(top: 6),
                                  child: Text(
                                    'تعذّر التشغيل، تأكد من الاتصال واضغط تشغيل',
                                    style: TextStyle(
                                      color: Color(0xFFFFB4A8),
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                              const SizedBox(height: 14),
                              SliderTheme(
                                data: SliderTheme.of(context).copyWith(
                                  activeTrackColor: AppColors.gold,
                                  inactiveTrackColor: Colors.white24,
                                  thumbColor: AppColors.gold,
                                  overlayColor: AppColors.gold.withValues(
                                    alpha: 0.2,
                                  ),
                                  trackHeight: 5,
                                ),
                                child: Directionality(
                                  textDirection: TextDirection.ltr,
                                  child: Semantics(
                                    label: 'شريط التقدّم',
                                    child: Slider(
                                      value: posMs,
                                      max: maxMs <= 0 ? 1 : maxMs,
                                      onChanged: maxMs <= 0
                                          ? null
                                          : (v) => q.seekTo(
                                              Duration(milliseconds: v.toInt()),
                                            ),
                                    ),
                                  ),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                ),
                                child: Directionality(
                                  textDirection: TextDirection.ltr,
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        fmtTime(q.position),
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 14,
                                        ),
                                      ),
                                      Text(
                                        q.duration == null
                                            ? '--:--'
                                            : fmtTime(total),
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Directionality(
                                textDirection: TextDirection.ltr,
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    _round(
                                      Icons.skip_previous_rounded,
                                      'السورة السابقة',
                                      q.previous,
                                      52 * k,
                                    ),
                                    _round(
                                      Icons.replay_10_rounded,
                                      'رجوع ١٠ ثوانٍ',
                                      () => q.seekBy(
                                        const Duration(seconds: -10),
                                      ),
                                      52 * k,
                                    ),
                                    Semantics(
                                      button: true,
                                      label: q.playing ? 'إيقاف مؤقت' : 'تشغيل',
                                      child: GestureDetector(
                                        onTap: q.toggle,
                                        child: Container(
                                          width: 92 * k,
                                          height: 92 * k,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: AppColors.gold,
                                              width: 4,
                                            ),
                                            gradient: const RadialGradient(
                                              colors: [
                                                Color(0xFF14785C),
                                                Color(0xFF07382B),
                                              ],
                                            ),
                                          ),
                                          child: q.loading && !q.playing
                                              ? const Padding(
                                                  padding: EdgeInsets.all(28),
                                                  child:
                                                      CircularProgressIndicator(
                                                        strokeWidth: 4,
                                                        color: AppColors.gold,
                                                      ),
                                                )
                                              : Icon(
                                                  q.playing
                                                      ? Icons.pause_rounded
                                                      : Icons
                                                            .play_arrow_rounded,
                                                  color: AppColors.gold,
                                                  size: 54 * k,
                                                ),
                                        ),
                                      ),
                                    ),
                                    _round(
                                      Icons.forward_10_rounded,
                                      'تقديم ١٠ ثوانٍ',
                                      () =>
                                          q.seekBy(const Duration(seconds: 10)),
                                      52 * k,
                                    ),
                                    _round(
                                      Icons.skip_next_rounded,
                                      'السورة التالية',
                                      q.next,
                                      52 * k,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 22),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  _pill(
                                    Icons.bedtime_outlined,
                                    q.sleepRemaining == null
                                        ? 'مؤقّت النوم'
                                        : fmtTime(q.sleepRemaining!),
                                    () => _sleepSheet(context),
                                  ),
                                  _pill(
                                    Icons.speed_rounded,
                                    '${_speedText(q.speed)}x',
                                    () {
                                      const speeds = [
                                        0.75,
                                        1.0,
                                        1.25,
                                        1.5,
                                        2.0,
                                      ];
                                      final i = speeds.indexOf(q.speed);
                                      q.setSpeed(
                                        speeds[(i + 1) % speeds.length],
                                      );
                                    },
                                  ),
                                  _pill(Icons.ios_share_rounded, 'مشاركة', () {
                                    Share.share(
                                      'سورة ${s.name} بصوت ${fullNameOf(r)}\n${surahFileUrl(r, s.number)}\n\nمن تطبيق واستقم',
                                    );
                                  }),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }

  String _speedText(double v) {
    final t = v == v.roundToDouble() ? v.toInt().toString() : v.toString();
    return t
        .split('')
        .map((c) => RegExp(r'\d').hasMatch(c) ? _ar[int.parse(c)] : '٫')
        .join();
  }

  Widget _round(IconData icon, String label, VoidCallback onTap, double size) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.black.withValues(alpha: 0.25),
            border: Border.all(
              color: AppColors.goldDeep.withValues(alpha: 0.7),
            ),
          ),
          child: Icon(icon, color: AppColors.gold, size: 28),
        ),
      ),
    );
  }

  Widget _pill(IconData icon, String label, VoidCallback onTap) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 46,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.25),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: AppColors.goldDeep.withValues(alpha: 0.7),
            ),
          ),
          child: ExcludeSemantics(
            child: Row(
              children: [
                Icon(icon, color: AppColors.gold, size: 20),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
