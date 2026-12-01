import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../alarm/alarm.dart';
import '../reminders/settings.dart';
import '../ui_kit.dart';

const MethodChannel _toneChannel = MethodChannel('wq/tone');

/// A two second beep, only for the emulator test copy.
Future<String> _makeTestWav() async {
  const rate = 8000, secs = 2;
  final n = rate * secs;
  final b = ByteData(44 + n * 2);
  void txt(int o, String s) {
    for (var i = 0; i < s.length; i++) {
      b.setUint8(o + i, s.codeUnitAt(i));
    }
  }

  txt(0, 'RIFF');
  b.setUint32(4, 36 + n * 2, Endian.little);
  txt(8, 'WAVE');
  txt(12, 'fmt ');
  b.setUint32(16, 16, Endian.little);
  b.setUint16(20, 1, Endian.little);
  b.setUint16(22, 1, Endian.little);
  b.setUint32(24, rate, Endian.little);
  b.setUint32(28, rate * 2, Endian.little);
  b.setUint16(32, 2, Endian.little);
  b.setUint16(34, 16, Endian.little);
  txt(36, 'data');
  b.setUint32(40, n * 2, Endian.little);
  for (var i = 0; i < n; i++) {
    final v = (math.sin(2 * math.pi * 660 * i / rate) * 12000).round();
    b.setInt16(44 + i * 2, v, Endian.little);
  }
  final dir = await getTemporaryDirectory();
  final f = File('${dir.path}/wq_test_tone.wav');
  await f.writeAsBytes(b.buffer.asUint8List(), flush: true);
  return f.path;
}

/// The "الرنين" choices: sound, a tone from the phone, and snooze length.
class RingOptions extends StatefulWidget {
  const RingOptions({super.key, required this.cfg, required this.onChanged, this.showToggle = true});
  final RingConfig cfg;
  final VoidCallback onChanged;
  final bool showToggle;

  @override
  State<RingOptions> createState() => _RingOptionsState();
}

class _RingOptionsState extends State<RingOptions> {
  String? _note;

  Future<void> _pick() async {
    try {
      String? path;
      var name = '';
      if (kTestTone) {
        path = await _makeTestWav();
        name = 'wq_test_tone.wav';
      } else {
        final r = await FilePicker.pickFiles(type: FileType.audio);
        if (r.isEmpty || r.first.path == null) return;
        path = r.first.path;
        name = r.first.name;
      }
      final uri = await _toneChannel.invokeMethod<String>('import', {'path': path, 'name': name});
      if (uri == null || uri.isEmpty) throw Exception('no uri');
      widget.cfg.tone = 'file';
      widget.cfg.uri = uri;
      widget.cfg.toneName = name.contains('.') ? name.substring(0, name.lastIndexOf('.')) : name;
      widget.onChanged();
      if (mounted) setState(() => _note = 'تم اختيار النغمة');
    } catch (e) {
      if (mounted) setState(() => _note = 'تعذّر استخدام هذا الملف');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.cfg;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.showToggle)
          WqRow(
            first: true,
            title: 'يرنّ كالمنبه',
            sub: 'يعمل مع الوضع الصامت',
            trailing: WqSwitch(
                label: 'يرنّ كالمنبه',
                value: c.ring,
                onChanged: (v) {
                  c.ring = v;
                  widget.onChanged();
                  setState(() {});
                }),
          ),
        if (c.ring) ...[
          const WqLabel('النغمة'),
          WqChips([
            WqChip('نغمة الهاتف', c.tone == 'phone', () {
              c.tone = 'phone';
              widget.onChanged();
              setState(() {});
            }),
            WqChip('قيام الليل', c.tone == 'qiyam', () {
              c.tone = 'qiyam';
              widget.onChanged();
              setState(() {});
            }),
            if (c.tone == 'file' && c.uri.isNotEmpty)
              WqChip(c.toneName.isEmpty ? 'نغمتك' : c.toneName, true, () {}),
          ]),
          WqRow(
            title: 'اختر نغمة من موبايلك',
            sub: _note ?? 'ملف صوت من جهازك',
            trailing: WqBtn('اختيار', _pick),
          ),
          const WqLabel('غفوة'),
          WqChips([
            for (final m in [5, 10, 15])
              WqChip('${arDigits(m)} د', c.snoozeMin == m, () {
                c.snoozeMin = m;
                widget.onChanged();
                setState(() {});
              }),
          ]),
        ],
      ],
    );
  }
}

/// 12-hour clock with an Arabic AM/PM mark, e.g. ٣:٣٠ ص.
String clock12Ar(int minutes) {
  final m = ((minutes % 1440) + 1440) % 1440;
  final h = m ~/ 60, mm = m % 60;
  final h12 = h % 12 == 0 ? 12 : h % 12;
  return '${arDigits(h12.toString())}:${arDigits(mm.toString().padLeft(2, '0'))} ${h < 12 ? 'ص' : 'م'}';
}

/// Hour and minute picker (no system dialog, so digits stay Arabic).
Future<int?> pickClock(BuildContext context, int initial, String title) {
  var v = initial;
  return showDialog<int>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: kCardTop,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(28),
              side: BorderSide(color: kGold.withValues(alpha: 0.55), width: 1.5)),
          title: Text(title, style: kufi(24)),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(clock12Ar(v),
                style: const TextStyle(color: kCream, fontSize: 44, fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              WqChip('صباحًا ص', v < 720, () => set(() => v = v % 720)),
              const SizedBox(width: 10),
              WqChip('مساءً م', v >= 720, () => set(() => v = v % 720 + 720)),
            ]),
            const SizedBox(height: 14),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Column(children: [
                const Text('الساعة', style: TextStyle(color: kCream, fontSize: 18)),
                const SizedBox(height: 6),
                Row(children: [
                  WqRound('زيادة الساعة', Icons.add_rounded, () => set(() => v = (v + 60) % 1440)),
                  const SizedBox(width: 8),
                  WqRound('إنقاص الساعة', Icons.remove_rounded, () => set(() => v = (v - 60 + 1440) % 1440)),
                ]),
              ]),
              const SizedBox(width: 18),
              Column(children: [
                const Text('الدقائق', style: TextStyle(color: kCream, fontSize: 18)),
                const SizedBox(height: 6),
                Row(children: [
                  WqRound('زيادة الدقائق', Icons.add_rounded, () => set(() => v = (v + 5) % 1440)),
                  const SizedBox(width: 8),
                  WqRound('إنقاص الدقائق', Icons.remove_rounded, () => set(() => v = (v - 5 + 1440) % 1440)),
                ]),
              ]),
            ]),
          ]),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            WqBtn('تم', () => Navigator.pop(ctx, v), size: 22),
          ],
        ),
      ),
    ),
  );
}
