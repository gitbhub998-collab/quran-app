import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../radio/radio_screen.dart' show kTestSleepSeconds;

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

/// Round avatar: the licensed photo, or a plain person icon when there is none.
class ReciterAvatar extends StatelessWidget {
  const ReciterAvatar({super.key, required this.reciter, this.size = 50});
  final ReciterData reciter;
  final double size;

  @override
  Widget build(BuildContext context) {
    final photo = reciter.photo;
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(2),
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.gold, Color(0xFF9A7120)],
        ),
      ),
      child: ClipOval(
        child: photo != null
            ? Image.asset(
                'assets/reciters/$photo.jpg',
                fit: BoxFit.cover,
                gaplessPlayback: true,
              )
            : Container(
                color: AppColors.emeraldMid,
                alignment: Alignment.center,
                child: Icon(
                  Icons.person_rounded,
                  color: AppColors.gold,
                  size: size * 0.55,
                ),
              ),
      ),
    );
  }
}

/// Arch shaped avatar (reciter page header): the photo, or a person icon.
class ArchAvatar extends StatelessWidget {
  const ArchAvatar({
    super.key,
    required this.reciter,
    this.width = 100,
    this.height = 120,
    this.glow = false,
  });
  final ReciterData reciter;
  final double width;
  final double height;
  final bool glow;

  @override
  Widget build(BuildContext context) {
    final photo = reciter.photo;
    final radius = BorderRadius.vertical(
      top: Radius.circular(width / 2),
      bottom: const Radius.circular(14),
    );
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: radius,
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
      child: ClipRRect(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(width / 2 - 2.5),
          bottom: const Radius.circular(11),
        ),
        child: photo != null
            ? Image.asset(
                'assets/reciters/$photo.jpg',
                fit: BoxFit.cover,
                width: width,
                height: height,
              )
            : Center(
                child: Icon(
                  Icons.person_rounded,
                  color: AppColors.gold,
                  size: width * 0.55,
                ),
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
  bool _searching = false;
  String _query = '';

  List<ReciterData> get _all =>
      kReciters.where((r) => r.country == _country).toList();

  List<ReciterData> get _list => _query.trim().isEmpty
      ? _all
      : _all
            .where(
              (r) =>
                  fullNameOf(r).contains(_query.trim()) ||
                  r.name.contains(_query.trim()),
            )
            .toList();

  void _open(ReciterData r) {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => ReciterPage(reciter: r)));
  }

  @override
  Widget build(BuildContext context) {
    final egCount = kReciters.where((r) => r.country == 'eg').length;
    final saCount = kReciters.where((r) => r.country == 'sa').length;
    final list = _list;
    final featured = _all.first;
    return AppBackground(
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'القرّاء',
                    style: TextStyle(
                      color: AppColors.gold,
                      fontSize: 34,
                      fontWeight: FontWeight.w800,
                      height: 1.2,
                    ),
                  ),
                ),
                _circleButton(Icons.info_outline_rounded, 'حقوق الصور', () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const PhotoCreditsPage(),
                    ),
                  );
                }),
                const SizedBox(width: 10),
                _circleButton(Icons.search_rounded, 'بحث عن قارئ', () {
                  setState(() {
                    _searching = !_searching;
                    if (!_searching) _query = '';
                  });
                }),
              ],
            ),
            if (_searching) ...[
              const SizedBox(height: 12),
              TextField(
                autofocus: true,
                onChanged: (v) => setState(() => _query = v),
                style: const TextStyle(color: Colors.white, fontSize: 18),
                decoration: InputDecoration(
                  hintText: 'اسم القارئ',
                  hintStyle: const TextStyle(color: AppColors.muted),
                  filled: true,
                  fillColor: Colors.black.withValues(alpha: 0.25),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide(
                      color: AppColors.goldDeep.withValues(alpha: 0.5),
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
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
            const SizedBox(height: 20),
            const Text(
              'كل القرّاء',
              style: TextStyle(
                color: AppColors.gold,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            if (list.isEmpty)
              const Padding(
                padding: EdgeInsets.all(20),
                child: Center(
                  child: Text(
                    'لا يوجد قارئ بهذا الاسم',
                    style: TextStyle(color: AppColors.muted, fontSize: 16),
                  ),
                ),
              ),
            for (final r in list) _row(r),
          ],
        ),
      ),
    );
  }

  Widget _circleButton(IconData icon, String label, VoidCallback onTap) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.black.withValues(alpha: 0.2),
            border: Border.all(color: AppColors.goldDeep),
          ),
          child: ExcludeSemantics(
            child: Icon(icon, color: AppColors.gold, size: 24),
          ),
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
          onTap: () => setState(() {
            _country = code;
            _query = '';
          }),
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
              child: Text(
                '$label - ${arNum(count)} قرّاء',
                style: TextStyle(
                  color: on ? AppColors.emeraldDark : AppColors.muted,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _featured(ReciterData r) {
    final count = surahsOf(r).length;
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.gold, Color(0xFFB8892B), Color(0xFF7A5612)],
        ),
      ),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 16, 20, 16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: const LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [Color(0xFF127A5C), Color(0xFF07382B)],
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                button: true,
                label: 'القارئ ${fullNameOf(r)}',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _open(r),
                  child: ExcludeSemantics(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'استمع الآن',
                          style: TextStyle(
                            color: AppColors.gold,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          fullNameOf(r),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 23,
                            fontWeight: FontWeight.w800,
                            height: 1.25,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${r.style == 'مرتل' ? 'المصحف المرتّل' : 'المصحف'} - ${arNum(count)} سورة',
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            _playCircle(r, 62, filled: true),
          ],
        ),
      ),
    );
  }

  Widget _playCircle(ReciterData r, double size, {bool filled = false}) {
    return Semantics(
      button: true,
      label: 'تشغيل ${r.name}',
      child: GestureDetector(
        onTap: () => QuranController.shared.start(r, surahsOf(r).first.number),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: filled
                ? const LinearGradient(
                    colors: [AppColors.goldLight, AppColors.goldDeep],
                  )
                : null,
            border: filled
                ? null
                : Border.all(color: AppColors.gold, width: 1.8),
          ),
          child: ExcludeSemantics(
            child: Icon(
              Icons.play_arrow_rounded,
              color: filled ? AppColors.emeraldDark : AppColors.gold,
              size: size * 0.55,
            ),
          ),
        ),
      ),
    );
  }

  Widget _row(ReciterData r) {
    final count = surahsOf(r).length;
    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.fromLTRB(10, 9, 14, 9),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.18)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              button: true,
              label: 'القارئ ${fullNameOf(r)}',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _open(r),
                child: ExcludeSemantics(
                  child: Row(
                    children: [
                      ReciterAvatar(reciter: r, size: 50),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              r.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              '${arNum(count)} ${count > 10 ? 'سورة' : 'سور'}',
                              style: const TextStyle(
                                color: AppColors.muted,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          _playCircle(r, 42),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- photo credits

/// Who made each reciter photo and under which license (all from Wikimedia Commons).
const List<(String, String)> kPhotoCredits = [
  ('عبدالباسط عبدالصمد', 'مشاع عام، مؤلف غير معروف'),
  ('الحصري', 'مشاع عام، صورة ذاتية من رافعها'),
  ('المنشاوي', 'مشاع عام في مصر'),
  ('مصطفى إسماعيل', 'مشاع عام في مصر'),
  ('محمد رفعت', 'مشاع عام في مصر'),
  ('كامل يوسف البهتيمي', 'مشاع عام، مؤلف غير معروف'),
  ('أحمد عامر', 'المشاع الإبداعي، نسب المصنف ٤٫٠، مؤلف غير معروف'),
  (
    'أحمد نعينع',
    'المشاع الإبداعي، نسب المصنف والترخيص بالمثل ٤٫٠، رفعها صاحب الحساب على كومنز',
  ),
  (
    'علي جابر',
    'المشاع الإبداعي، نسب المصنف والترخيص بالمثل ٣٫٠، مؤلف غير معروف',
  ),
  (
    'السديس',
    'ترخيص الحكومة الهندية للبيانات المفتوحة، مكتب رئيس الوزراء الهندي',
  ),
  ('ماهر المعيقلي', 'إهداء للمشاع العام'),
];

class PhotoCreditsPage extends StatelessWidget {
  const PhotoCreditsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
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
                        child: const ExcludeSemantics(
                          child: Icon(
                            Icons.arrow_back_rounded,
                            color: AppColors.gold,
                            size: 24,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Text(
                      'حقوق الصور',
                      style: TextStyle(
                        color: AppColors.gold,
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Text(
                'صور القرّاء من موقع ويكيميديا كومنز، وهي مرخّصة للاستخدام كما يلي.',
                style: TextStyle(
                  color: AppColors.muted,
                  fontSize: 15,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 12),
              for (final c in kPhotoCredits)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: AppColors.gold.withValues(alpha: 0.18),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        c.$1,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        c.$2,
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 14,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 6),
              const Text(
                'محمد أيوب وزكي داغستاني: لا توجد صورة مرخّصة، لذلك لا تظهر لهما صورة.',
                style: TextStyle(
                  color: AppColors.muted,
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
            ],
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
                            reciter: r,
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
                      ReciterAvatar(reciter: r, size: 50),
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
              if (kTestSleepSeconds > 0)
                ListTile(
                  title: const Text(
                    'اختبار قصير',
                    style: TextStyle(color: Colors.white, fontSize: 19),
                  ),
                  onTap: () => Navigator.of(context).pop(-1),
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
      q.startSleep(
        choice < 0
            ? const Duration(seconds: kTestSleepSeconds)
            : Duration(minutes: choice),
      );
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
    return Flexible(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: Semantics(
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
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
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
          ),
        ),
      ),
    );
  }
}
