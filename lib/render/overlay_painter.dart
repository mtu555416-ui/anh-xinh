/// Vẽ lớp phủ (chữ, sticker, ảnh dán) và khung lên ảnh, theo toạ độ ảnh.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../core/overlays.dart';

class OverlayPainter {
  OverlayPainter({Map<String, ui.Image>? images}) : images = images ?? {};

  /// Ảnh dán đã giải mã theo đường dẫn.
  final Map<String, ui.Image> images;
  final Map<String, TextPainter> _cache = {};

  void dispose() {
    for (final p in _cache.values) {
      p.dispose();
    }
    _cache.clear();
  }

  // ------------------------------------------------------------------- chữ

  TextPainter _painter(TextOverlay t, {Color? color, Paint? foreground}) {
    final key = [
      t.text,
      t.fontFamily,
      t.fontWeight,
      t.fontSizePx,
      t.align,
      t.letterSpacing,
      color,
      foreground?.strokeWidth,
      foreground?.color,
    ].join('\u0001');
    final cached = _cache[key];
    if (cached != null) return cached;
    if (_cache.length > 200) dispose();
    final style = TextStyle(
      fontFamily: t.fontFamily,
      fontSize: t.fontSizePx,
      fontWeight: FontWeight.values[(t.fontWeight ~/ 100 - 1).clamp(0, 8)],
      fontVariations: [FontVariation('wght', t.fontWeight.toDouble())],
      color: foreground == null ? color : null,
      foreground: foreground,
      letterSpacing: t.letterSpacing,
      height: 1.15,
      decoration: TextDecoration.none,
    );
    final p = TextPainter(
      text: TextSpan(text: t.text.isEmpty ? ' ' : t.text, style: style),
      textAlign: [TextAlign.left, TextAlign.center, TextAlign.right][t.align.clamp(0, 2)],
      textDirection: TextDirection.ltr,
    )..layout();
    _cache[key] = p;
    return p;
  }

  /// Kích thước nội dung (chưa kể nền).
  Size sizeOf(OverlayItem o) {
    switch (o) {
      case TextOverlay():
        final p = _painter(o, color: const Color(0xFFFFFFFF));
        return Size(p.width, p.height);
      case StickerOverlay():
        return Size(o.sizePx, o.sizePx);
      case ImageOverlay():
        return Size(o.widthPx, o.heightPx);
    }
  }

  /// Phần nền/viền nới ra ngoài nội dung.
  double padding(OverlayItem o) {
    if (o is TextOverlay) {
      return switch (o.style) {
        TextStylePreset.box || TextStylePreset.highlight => o.fontSizePx * 0.32,
        TextStylePreset.outline => o.fontSizePx * 0.1,
        TextStylePreset.neon || TextStylePreset.shadow => o.fontSizePx * 0.2,
        TextStylePreset.plain => 0,
      };
    }
    return 0;
  }

  /// Khung bao (chưa xoay) theo toạ độ ảnh.
  Rect boundsOf(OverlayItem o, Size image) {
    final s = sizeOf(o);
    final pad = padding(o);
    return Rect.fromCenter(center: Offset(o.cx * image.width, o.cy * image.height), width: s.width + pad * 2, height: s.height + pad * 2);
  }

  bool hitTest(OverlayItem o, Size image, Offset p, {double slop = 0}) {
    final r = boundsOf(o, image).inflate(slop);
    final c = r.center;
    final a = -o.rotation * math.pi / 180;
    final d = p - c;
    final local = Offset(d.dx * math.cos(a) - d.dy * math.sin(a), d.dx * math.sin(a) + d.dy * math.cos(a)) + c;
    return r.contains(local);
  }

  void paintAll(Canvas canvas, List<OverlayItem> overlays, Size image) {
    for (final o in overlays) {
      paintOne(canvas, o, image);
    }
  }

  void paintOne(Canvas canvas, OverlayItem o, Size image) {
    final s = sizeOf(o);
    canvas.save();
    canvas.translate(o.cx * image.width, o.cy * image.height);
    if (o.rotation != 0) canvas.rotate(o.rotation * math.pi / 180);
    final flip = (o is StickerOverlay && o.flipX) || (o is ImageOverlay && o.flipX);
    if (flip) canvas.scale(-1, 1);
    final layered = o.opacity < 1;
    if (layered) {
      canvas.saveLayer(
        Rect.fromCenter(center: Offset.zero, width: s.width + padding(o) * 2 + 40, height: s.height + padding(o) * 2 + 40),
        Paint()..color = Color.fromRGBO(0, 0, 0, o.opacity.clamp(0, 1)),
      );
    }
    canvas.translate(-s.width / 2, -s.height / 2);
    switch (o) {
      case TextOverlay():
        _paintText(canvas, o, s);
      case StickerOverlay():
        _paintSticker(canvas, o, s);
      case ImageOverlay():
        _paintImage(canvas, o, s);
    }
    if (layered) canvas.restore();
    canvas.restore();
  }

  void _paintText(Canvas canvas, TextOverlay t, Size s) {
    final pad = padding(t);
    final color = Color(t.color);
    final accent = Color(t.accent);
    switch (t.style) {
      case TextStylePreset.plain:
        _painter(t, color: color).paint(canvas, Offset.zero);
      case TextStylePreset.box:
        final r = (Offset.zero & s).inflate(pad);
        canvas.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(t.fontSizePx * 0.22)), Paint()..color = accent);
        _painter(t, color: color).paint(canvas, Offset.zero);
      case TextStylePreset.highlight:
        // Dải đánh dấu phía sau từng dòng.
        final p = _painter(t, color: color);
        final lines = p.computeLineMetrics();
        for (final m in lines) {
          final left = switch (t.align) {
            0 => 0.0,
            2 => s.width - m.width,
            _ => (s.width - m.width) / 2,
          };
          final r = Rect.fromLTWH(left - pad * 0.5, m.baseline - m.ascent + m.height * 0.15, m.width + pad, m.height * 0.8);
          canvas.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(t.fontSizePx * 0.12)), Paint()..color = accent);
        }
        p.paint(canvas, Offset.zero);
      case TextStylePreset.outline:
        _painter(
          t,
          foreground: Paint()
            ..style = PaintingStyle.stroke
            ..strokeJoin = StrokeJoin.round
            ..strokeWidth = t.fontSizePx * 0.12
            ..color = accent,
        ).paint(canvas, Offset.zero);
        _painter(t, color: color).paint(canvas, Offset.zero);
      case TextStylePreset.shadow:
        _painter(t, color: accent.withValues(alpha: 0.6)).paint(canvas, Offset(t.fontSizePx * 0.05, t.fontSizePx * 0.07));
        _painter(t, color: color).paint(canvas, Offset.zero);
      case TextStylePreset.neon:
        final glow = Paint()
          ..color = accent
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, t.fontSizePx * 0.18);
        _painter(t, foreground: glow).paint(canvas, Offset.zero);
        _painter(
          t,
          foreground: Paint()
            ..color = accent.withValues(alpha: 0.9)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, t.fontSizePx * 0.05),
        ).paint(canvas, Offset.zero);
        _painter(t, color: color).paint(canvas, Offset.zero);
    }
  }

  void _paintImage(Canvas canvas, ImageOverlay o, Size s) {
    final img = images[o.path];
    final dst = Offset.zero & s;
    if (img == null) {
      final p = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = const Color(0xCCFFFFFF);
      canvas.drawRect(dst, p);
      return;
    }
    canvas.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
      dst,
      Paint()..filterQuality = FilterQuality.medium,
    );
  }

  void _paintSticker(Canvas canvas, StickerOverlay o, Size s) {
    if (o.isEmoji) {
      final tp = TextPainter(
        text: TextSpan(
          text: o.emoji,
          style: TextStyle(fontSize: s.width * 0.8),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset((s.width - tp.width) / 2, (s.height - tp.height) / 2));
      tp.dispose();
      return;
    }
    VectorStickers.paint(canvas, o.stickerId, s, Color(o.color));
  }

  // ----------------------------------------------------------------- khung

  static void paintFrame(Canvas canvas, FrameStyle style, Size image, {String? dateText}) {
    final w = image.width, h = image.height;
    final m = math.min(w, h);
    switch (style) {
      case FrameStyle.none:
        break;
      case FrameStyle.thinWhite:
        _border(canvas, image, m * 0.02, const Color(0xFFFFFFFF));
      case FrameStyle.thickWhite:
        _border(canvas, image, m * 0.06, const Color(0xFFFFFFFF));
      case FrameStyle.black:
        _border(canvas, image, m * 0.03, const Color(0xFF111111));
      case FrameStyle.polaroid:
        final t = m * 0.05;
        final p = Paint()..color = const Color(0xFFFCFCF7);
        canvas.drawRect(Rect.fromLTWH(0, 0, w, t), p);
        canvas.drawRect(Rect.fromLTWH(0, 0, t, h), p);
        canvas.drawRect(Rect.fromLTWH(w - t, 0, t, h), p);
        canvas.drawRect(Rect.fromLTWH(0, h - t * 4.2, w, t * 4.2), p);
      case FrameStyle.rounded:
        final r = m * 0.08;
        final outer = Path()..addRect(Rect.fromLTWH(0, 0, w, h));
        final inner = Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, w, h), Radius.circular(r)));
        canvas.drawPath(Path.combine(PathOperation.difference, outer, inner), Paint()..color = const Color(0xFFFFFFFF));
      case FrameStyle.film:
        final band = m * 0.09;
        final p = Paint()..color = const Color(0xFF151515);
        canvas.drawRect(Rect.fromLTWH(0, 0, w, band), p);
        canvas.drawRect(Rect.fromLTWH(0, h - band, w, band), p);
        final hole = Paint()..color = const Color(0xFFF2F2F2);
        final hw = band * 0.5, hh = band * 0.42;
        for (var x = band * 0.4; x < w; x += band * 1.1) {
          canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, (band - hh) / 2, hw, hh), Radius.circular(hh * 0.2)), hole);
          canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, h - band + (band - hh) / 2, hw, hh), Radius.circular(hh * 0.2)), hole);
        }
      case FrameStyle.vignetteDark:
        canvas.drawRect(
          Rect.fromLTWH(0, 0, w, h),
          Paint()
            ..shader = ui.Gradient.radial(
              Offset(w / 2, h / 2),
              math.max(w, h) * 0.75,
              const [Color(0x00000000), Color(0xB3000000)],
              const [0.45, 1.0],
            ),
        );
      case FrameStyle.dateStamp:
        final tp = TextPainter(
          text: TextSpan(
            text: dateText ?? _today(),
            style: TextStyle(
              fontFamily: 'Anton',
              fontSize: m * 0.045,
              color: const Color(0xFFFFA43B),
              shadows: const [Shadow(color: Color(0x88FF6A00), blurRadius: 6)],
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(w - tp.width - m * 0.05, h - tp.height - m * 0.05));
        tp.dispose();
    }
  }

  static String _today() {
    final n = DateTime.now();
    return "${n.day.toString().padLeft(2, '0')} ${n.month.toString().padLeft(2, '0')} '${(n.year % 100).toString().padLeft(2, '0')}";
  }

  static void _border(Canvas canvas, Size image, double t, Color color) {
    final p = Paint()..color = color;
    canvas.drawRect(Rect.fromLTWH(0, 0, image.width, t), p);
    canvas.drawRect(Rect.fromLTWH(0, image.height - t, image.width, t), p);
    canvas.drawRect(Rect.fromLTWH(0, 0, t, image.height), p);
    canvas.drawRect(Rect.fromLTWH(image.width - t, 0, t, image.height), p);
  }
}

/// Sticker véc-tơ vẽ bằng Path, tô một màu.
class VectorStickers {
  static void paint(Canvas canvas, String id, Size s, Color color) {
    final w = s.width, h = s.height;
    final fill = Paint()..color = color;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.09
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    switch (id) {
      case 'heart':
        final p = Path()
          ..moveTo(w / 2, h * 0.9)
          ..cubicTo(w * 0.05, h * 0.55, w * 0.1, h * 0.1, w * 0.5, h * 0.32)
          ..cubicTo(w * 0.9, h * 0.1, w * 0.95, h * 0.55, w / 2, h * 0.9)
          ..close();
        canvas.drawPath(p, fill);
      case 'star':
        canvas.drawPath(_star(w / 2, h / 2, w * 0.48, w * 0.2, 5), fill);
      case 'sparkle':
        canvas.drawPath(_star(w / 2, h / 2, w * 0.48, w * 0.1, 4), fill);
        canvas.drawPath(_star(w * 0.82, h * 0.2, w * 0.14, w * 0.03, 4), fill);
      case 'flower':
        for (var i = 0; i < 6; i++) {
          final a = i * math.pi / 3;
          canvas.drawOval(
            Rect.fromCenter(
              center: Offset(w / 2 + math.cos(a) * w * 0.27, h / 2 + math.sin(a) * h * 0.27),
              width: w * 0.32,
              height: h * 0.32,
            ),
            fill,
          );
        }
        canvas.drawCircle(Offset(w / 2, h / 2), w * 0.14, Paint()..color = const Color(0xFFFFE66D));
      case 'crown':
        final p = Path()
          ..moveTo(w * 0.1, h * 0.8)
          ..lineTo(w * 0.1, h * 0.3)
          ..lineTo(w * 0.32, h * 0.52)
          ..lineTo(w * 0.5, h * 0.15)
          ..lineTo(w * 0.68, h * 0.52)
          ..lineTo(w * 0.9, h * 0.3)
          ..lineTo(w * 0.9, h * 0.8)
          ..close();
        canvas.drawPath(p, fill);
      case 'bow':
        final p = Path()
          ..moveTo(w / 2, h / 2)
          ..cubicTo(w * 0.05, h * 0.1, w * 0.05, h * 0.9, w / 2, h / 2)
          ..cubicTo(w * 0.95, h * 0.1, w * 0.95, h * 0.9, w / 2, h / 2)
          ..close();
        canvas.drawPath(p, fill);
        canvas.drawCircle(Offset(w / 2, h / 2), w * 0.09, Paint()..color = color.withValues(alpha: 0.6));
      case 'cloud':
        final p = Path()
          ..addOval(Rect.fromCenter(center: Offset(w * 0.35, h * 0.55), width: w * 0.45, height: h * 0.4))
          ..addOval(Rect.fromCenter(center: Offset(w * 0.6, h * 0.45), width: w * 0.5, height: h * 0.5))
          ..addOval(Rect.fromCenter(center: Offset(w * 0.7, h * 0.62), width: w * 0.45, height: h * 0.35))
          ..addRect(Rect.fromLTWH(w * 0.2, h * 0.55, w * 0.6, h * 0.25));
        canvas.drawPath(p, fill);
      case 'lightning':
        final p = Path()
          ..moveTo(w * 0.6, h * 0.05)
          ..lineTo(w * 0.25, h * 0.55)
          ..lineTo(w * 0.48, h * 0.55)
          ..lineTo(w * 0.4, h * 0.95)
          ..lineTo(w * 0.78, h * 0.42)
          ..lineTo(w * 0.55, h * 0.42)
          ..close();
        canvas.drawPath(p, fill);
      case 'sun':
        canvas.drawCircle(Offset(w / 2, h / 2), w * 0.25, fill);
        for (var i = 0; i < 12; i++) {
          final a = i * math.pi / 6;
          canvas.drawLine(
            Offset(w / 2 + math.cos(a) * w * 0.33, h / 2 + math.sin(a) * h * 0.33),
            Offset(w / 2 + math.cos(a) * w * 0.46, h / 2 + math.sin(a) * h * 0.46),
            stroke,
          );
        }
      case 'moon':
        final outer = Path()..addOval(Rect.fromCircle(center: Offset(w / 2, h / 2), radius: w * 0.42));
        final cut = Path()..addOval(Rect.fromCircle(center: Offset(w * 0.68, h * 0.42), radius: w * 0.36));
        canvas.drawPath(Path.combine(PathOperation.difference, outer, cut), fill);
      case 'arrow':
        canvas.drawLine(Offset(w * 0.1, h / 2), Offset(w * 0.85, h / 2), stroke);
        canvas.drawLine(Offset(w * 0.6, h * 0.25), Offset(w * 0.88, h / 2), stroke);
        canvas.drawLine(Offset(w * 0.6, h * 0.75), Offset(w * 0.88, h / 2), stroke);
      case 'speech':
        final body = RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.05, h * 0.1, w * 0.9, h * 0.62), Radius.circular(w * 0.2));
        final tail = Path()
          ..moveTo(w * 0.25, h * 0.7)
          ..lineTo(w * 0.2, h * 0.95)
          ..lineTo(w * 0.45, h * 0.72)
          ..close();
        canvas.drawRRect(body, fill);
        canvas.drawPath(tail, fill);
      case 'badge':
        canvas.drawPath(_star(w / 2, h / 2, w * 0.48, w * 0.4, 14), fill);
      case 'ring':
        canvas.drawCircle(Offset(w / 2, h / 2), w * 0.42, stroke);
      case 'check':
        final p = Path()
          ..moveTo(w * 0.15, h * 0.55)
          ..lineTo(w * 0.4, h * 0.8)
          ..lineTo(w * 0.85, h * 0.25);
        canvas.drawPath(p, stroke..strokeWidth = w * 0.12);
      case 'cross':
        canvas.drawLine(Offset(w * 0.2, h * 0.2), Offset(w * 0.8, h * 0.8), stroke..strokeWidth = w * 0.12);
        canvas.drawLine(Offset(w * 0.8, h * 0.2), Offset(w * 0.2, h * 0.8), stroke);
      default:
        canvas.drawCircle(Offset(w / 2, h / 2), w * 0.4, fill);
    }
  }

  static Path _star(double cx, double cy, double rOuter, double rInner, int points) {
    final p = Path();
    for (var i = 0; i < points * 2; i++) {
      final r = i.isEven ? rOuter : rInner;
      final a = -math.pi / 2 + i * math.pi / points;
      final x = cx + math.cos(a) * r, y = cy + math.sin(a) * r;
      if (i == 0) {
        p.moveTo(x, y);
      } else {
        p.lineTo(x, y);
      }
    }
    return p..close();
  }
}
