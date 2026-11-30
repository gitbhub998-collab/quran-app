import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart' show Alignment;
import 'package:flutter/services.dart';

import 'content.dart';
import 'settings.dart';

const double kCardW = 720, kCardH = 375;
// The picture is drawn on the 720x375 layout and saved smaller, so it fits a
// notification and stays light; the text scales with it and stays clear.
const double kOutW = 600, kOutH = 313;
// Verse, dhikr and dua cards are taller, so they fill the notification.
const double kTextH = 500, kTextOutH = 417;
const double _k = kOutW / kCardW;

class CardLook {
  const CardLook(this.asset, this.ay, this.top, this.bottom, [this.ax = 0]);
  final String asset;
  final double ax, ay;
  final double top, bottom; // dark overlay strength, top and bottom
}

/// The 14 real photos (the user's own pictures), used only as backgrounds.
const List<CardLook> kLooks = [
  CardLook('assets/cards/c01.jpg', -0.64, .35, .53),
  CardLook('assets/cards/c02.jpg', -0.32, .60, .78),
  CardLook('assets/cards/c03.jpg', -0.28, .40, .58),
  CardLook('assets/cards/c04.jpg', -0.24, .35, .53),
  CardLook('assets/cards/c05.jpg', 0.32, .50, .68, 1),
  CardLook('assets/cards/c06.jpg', -0.56, .55, .73),
  CardLook('assets/cards/c07.jpg', -0.20, .45, .65),
  CardLook('assets/cards/c08.jpg', -0.60, .50, .70),
  CardLook('assets/cards/c09.jpg', 0.56, .50, .68),
  CardLook('assets/cards/c10.jpg', 0.10, .45, .62),
  CardLook('assets/cards/c11.jpg', -0.40, .35, .55),
  CardLook('assets/cards/c12.jpg', 0.00, .40, .60),
  CardLook('assets/cards/c13.jpg', -0.20, .45, .62),
  CardLook('assets/cards/c14.jpg', -0.76, .20, .35),
];

const _gold = ui.Color(0xFFE2BF6A);
const _cream = ui.Color(0xFFFFF6DF);
final _shadow = [
  const ui.Shadow(color: ui.Color(0xFF000000), blurRadius: 8, offset: ui.Offset(0, 2)),
];

class CardRenderer {
  CardRenderer._();
  static final Map<String, ui.Image> _imgs = {};

  static Future<ui.Image> _photo(String asset) async {
    final c = _imgs[asset];
    if (c != null) return c;
    final data = await rootBundle.load(asset);
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    final img = (await codec.getNextFrame()).image;
    return _imgs[asset] = img;
  }

  static ui.Paragraph _para(
    String text,
    double width, {
    required String family,
    required double size,
    required ui.Color color,
    ui.TextAlign align = ui.TextAlign.center,
    ui.FontWeight weight = ui.FontWeight.w500,
    double height = 1.5,
  }) {
    final b = ui.ParagraphBuilder(ui.ParagraphStyle(
      textDirection: ui.TextDirection.rtl,
      textAlign: align,
    ))
      ..pushStyle(ui.TextStyle(
        fontFamily: family,
        fontSize: size,
        color: color,
        fontWeight: weight,
        height: height,
        shadows: _shadow,
      ))
      ..addText(text);
    return b.build()..layout(ui.ParagraphConstraints(width: width));
  }

  /// Verse in the Hafs font between ornate brackets. The Hafs font has no
  /// brackets, so those two marks come from the Noto font.
  static ui.Paragraph _ayahPara(String body, double width, double size) {
    ui.TextStyle gold() => ui.TextStyle(
        fontFamily: 'NotoSansArabic', fontSize: size, color: _gold, height: 1.9, shadows: _shadow);
    final b = ui.ParagraphBuilder(ui.ParagraphStyle(
      textDirection: ui.TextDirection.rtl,
      textAlign: ui.TextAlign.center,
    ))
      ..pushStyle(gold())
      ..addText(kAyahOpen)
      ..pop()
      ..pushStyle(ui.TextStyle(
          fontFamily: 'KFGQPCHafs', fontSize: size, color: _cream, height: 1.9, shadows: _shadow))
      ..addText(ayahDisplay(body))
      ..pop()
      ..pushStyle(gold())
      ..addText(kAyahClose);
    return b.build()..layout(ui.ParagraphConstraints(width: width));
  }

  static Future<ui.Canvas> _base(ui.PictureRecorder rec, CardLook look,
      {double h = kCardH, double outH = kOutH}) async {
    final c = ui.Canvas(rec, ui.Rect.fromLTWH(0, 0, kOutW, outH));
    c.scale(_k, _k);
    final img = await _photo(look.asset);
    final iw = img.width.toDouble(), ih = img.height.toDouble();
    final s = (kCardW / iw) > (h / ih) ? kCardW / iw : h / ih;
    final dw = iw * s, dh = ih * s;
    final a = Alignment(look.ax, look.ay);
    final dx = (kCardW - dw) * (a.x + 1) / 2;
    final dy = (h - dh) * (a.y + 1) / 2;
    c.drawImageRect(img, ui.Rect.fromLTWH(0, 0, iw, ih),
        ui.Rect.fromLTWH(dx, dy, dw, dh), ui.Paint()..filterQuality = ui.FilterQuality.high);
    c.drawRect(
      ui.Rect.fromLTWH(0, 0, kCardW, h),
      ui.Paint()
        ..shader = ui.Gradient.linear(const ui.Offset(0, 0), ui.Offset(0, h), [
          ui.Color.fromRGBO(0, 0, 0, look.top),
          ui.Color.fromRGBO(0, 0, 0, look.bottom),
        ]),
    );
    return c;
  }

  static Future<Uint8List> _finish(ui.PictureRecorder rec, [double outH = kOutH]) async {
    final img = await rec.endRecording().toImage(kOutW.toInt(), outH.toInt());
    final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
    return bytes!.buffer.asUint8List();
  }

  /// Verse, dhikr or dua: a title, the text in Mushaf style, and its source.
  static Future<Uint8List> text({
    required CardLook look,
    required String title,
    required String body,
    required String source,
    bool quran = false,
  }) async {
    final rec = ui.PictureRecorder();
    final c = await _base(rec, look, h: kTextH, outH: kTextOutH);
    const pad = 44.0;
    const w = kCardW - pad * 2;
    final t = _para(title, w,
        family: 'NotoSansArabic', size: 34, color: _gold, weight: ui.FontWeight.w800);
    final src = _para(source, w, family: 'NotoSansArabic', size: 28, color: _gold);
    const room = kTextH - 40;
    var size = quran ? 56.0 : 50.0;
    late ui.Paragraph p;
    while (true) {
      p = quran
          ? _ayahPara(body, w, size)
          : _para(body, w, family: 'NotoSansArabic', size: size, color: _cream, height: 1.7);
      final total = t.height + 12 + p.height + 6 + src.height;
      if (total <= room || size <= 20) break;
      size -= 2;
    }
    final total = t.height + 12 + p.height + 6 + src.height;
    var y = (kTextH - total) / 2;
    if (y < 14) y = 14;
    c.drawParagraph(t, ui.Offset(pad, y));
    y += t.height + 12;
    c.drawParagraph(p, ui.Offset(pad, y));
    y += p.height + 6;
    c.drawParagraph(src, ui.Offset(pad, y));
    return _finish(rec, kTextOutH);
  }

  /// Water cards: title, a big count (or the goal), and a bar of cups.
  /// [count] null draws the plain reminder (no count, no bar).
  static Future<Uint8List> water({
    required CardLook look,
    required String title,
    required String line,
    int? count,
    int goal = 8,
  }) async {
    final rec = ui.PictureRecorder();
    final c = await _base(rec, look);
    const pad = 54.0;
    const w = kCardW - pad * 2;
    final t = _para(title, w,
        family: 'NotoSansArabic',
        size: 34,
        color: _gold,
        weight: ui.FontWeight.w800,
        align: ui.TextAlign.right);
    // extra scrim so the text stays readable over busy parts of the photo
    c.drawRect(
      const ui.Rect.fromLTWH(0, 0, kCardW, kCardH),
      ui.Paint()..color = const ui.Color(0x52000000),
    );
    c.drawParagraph(t, const ui.Offset(pad, 34));
    if (count != null) {
      final b = ui.ParagraphBuilder(ui.ParagraphStyle(
        textDirection: ui.TextDirection.rtl,
        textAlign: ui.TextAlign.right,
      ))
        ..pushStyle(ui.TextStyle(
            fontFamily: 'NotoSansArabic',
            fontSize: 62,
            color: const ui.Color(0xFFFFF3DC),
            fontWeight: ui.FontWeight.w800,
            shadows: _shadow))
        ..addText(arDigits(count))
        ..pushStyle(ui.TextStyle(
            fontFamily: 'NotoSansArabic',
            fontSize: 26,
            color: const ui.Color(0xFFFFF3DC),
            shadows: _shadow))
        ..addText(' ${line}');
      final big = b.build()..layout(const ui.ParagraphConstraints(width: w));
      c.drawParagraph(big, const ui.Offset(pad, 100));
      // cups bar, filled from the right (the reading direction)
      final cups = goal > 12 ? 12 : goal;
      final filled = count > cups ? cups : count;
      const cw = 44.0, ch = 16.0, gap = 12.0;
      final barW = cups * cw + (cups - 1) * gap + 40;
      final right = kCardW - pad;
      c.drawRRect(
        ui.RRect.fromRectAndRadius(
            ui.Rect.fromLTWH(right - barW, kCardH - 90, barW, 56), const ui.Radius.circular(20)),
        ui.Paint()..color = const ui.Color(0x73000000),
      );
      for (var i = 0; i < cups; i++) {
        final x = right - 20 - cw - i * (cw + gap);
        c.drawRRect(
          ui.RRect.fromRectAndRadius(
              ui.Rect.fromLTWH(x, kCardH - 90 + 20, cw, ch), const ui.Radius.circular(8)),
          ui.Paint()..color = i < filled ? _gold : const ui.Color(0x40FFFFFF),
        );
      }
    } else {
      final l = _para(line, w,
          family: 'NotoSansArabic',
          size: 28,
          color: const ui.Color(0xFFFFF3DC),
          align: ui.TextAlign.right);
      c.drawParagraph(l, const ui.Offset(pad, 120));
    }
    return _finish(rec);
  }
}
// card layout: text cards are taller than water cards
