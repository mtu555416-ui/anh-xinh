/// Vùng xem trước: vẽ ảnh đã chỉnh, phóng/kéo bằng hai ngón, thao tác lớp phủ
/// trực tiếp, chạm để xoá mụn, giữ để xem ảnh gốc.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/overlays.dart';
import '../editor_controller.dart';
import '../tokens.dart';

enum CanvasMode { view, overlay, tap }

class PreviewCanvas extends StatefulWidget {
  const PreviewCanvas({
    super.key,
    required this.controller,
    this.mode = CanvasMode.view,
    this.onTapImage,
    this.onEditText,
    this.showFaceBoxes = false,
  });

  final EditorController controller;
  final CanvasMode mode;

  /// Chạm vào ảnh (toạ độ ảnh xem trước) khi ở chế độ [CanvasMode.tap].
  final ValueChanged<Offset>? onTapImage;
  final ValueChanged<TextOverlay>? onEditText;
  final bool showFaceBoxes;

  @override
  State<PreviewCanvas> createState() => _PreviewCanvasState();
}

class _PreviewCanvasState extends State<PreviewCanvas> {
  // Phóng/kéo khung nhìn.
  double _zoom = 1;
  Offset _pan = Offset.zero;
  double _zoom0 = 1;
  Offset _pan0 = Offset.zero;
  Offset _focal0 = Offset.zero;

  // Thao tác lớp phủ.
  OverlayItem? _target;
  Offset _targetStart = Offset.zero;
  double _targetSize0 = 0;
  double _targetRot0 = 0;
  bool _resizing = false;
  Offset _centerPx = Offset.zero;
  double _startDist = 1;

  EditorController get _c => widget.controller;

  Rect _fitRect(Size box) {
    final img = _c.previewSize;
    if (img.isEmpty) return Rect.zero;
    final k = math.min(box.width / img.width, box.height / img.height);
    final w = img.width * k, h = img.height * k;
    return Rect.fromLTWH((box.width - w) / 2, (box.height - h) / 2, w, h);
  }

  /// Khung ảnh trên màn hình sau khi phóng/kéo.
  Rect _viewRect(Size box) {
    final fit = _fitRect(box);
    final c = box.center(Offset.zero) + _pan;
    return Rect.fromCenter(center: c, width: fit.width * _zoom, height: fit.height * _zoom);
  }

  Offset _toImage(Offset p, Size box) {
    final r = _viewRect(box);
    final img = _c.previewSize;
    return Offset((p.dx - r.left) / r.width * img.width, (p.dy - r.top) / r.height * img.height);
  }

  Offset _handlePos(OverlayItem o, Size box) {
    final r = _c.overlayPainter.boundsOf(o, _c.previewSize);
    final a = o.rotation * math.pi / 180;
    final d = r.bottomRight - r.center;
    final p = r.center + Offset(d.dx * math.cos(a) - d.dy * math.sin(a), d.dx * math.sin(a) + d.dy * math.cos(a));
    final view = _viewRect(box);
    final img = _c.previewSize;
    return Offset(view.left + p.dx / img.width * view.width, view.top + p.dy / img.height * view.height);
  }

  void _onScaleStart(ScaleStartDetails d, Size box) {
    _zoom0 = _zoom;
    _pan0 = _pan;
    _focal0 = d.localFocalPoint;
    _target = null;
    _resizing = false;
    if (widget.mode != CanvasMode.overlay || d.pointerCount > 1 && _c.selectedOverlay == null) return;
    final p = _toImage(d.localFocalPoint, box);
    final sel = _c.selectedOverlay;
    final pxScale = _viewRect(box).width / _c.previewSize.width;
    if (sel != null && d.pointerCount == 1 && (_handlePos(sel, box) - d.localFocalPoint).distance < 26) {
      _resizing = true;
      _target = sel;
    } else {
      final hit = (sel != null && _c.overlayPainter.hitTest(sel, _c.previewSize, p, slop: 12 / pxScale))
          ? sel
          : _c.overlayAt(p, slop: 12 / pxScale);
      if (hit == null) {
        _c.selectOverlay(null);
        return;
      }
      _c.selectOverlay(hit.id);
      _target = hit;
    }
    final t = _target!;
    _c.checkpoint();
    _targetStart = Offset(t.cx, t.cy);
    _targetRot0 = t.rotation;
    _centerPx = Offset(t.cx * _c.previewSize.width, t.cy * _c.previewSize.height);
    _startDist = math.max(4, (p - _centerPx).distance);
    _targetSize0 = switch (t) {
      TextOverlay() => t.fontSizePx,
      StickerOverlay() => t.sizePx,
      ImageOverlay() => t.widthPx,
    };
  }

  void _applySize(OverlayItem t, double f) {
    final maxW = _c.previewSize.width;
    switch (t) {
      case TextOverlay():
        t.fontSizePx = (_targetSize0 * f).clamp(10.0, maxW * 0.6).roundToDouble();
      case StickerOverlay():
        t.sizePx = (_targetSize0 * f).clamp(24.0, maxW * 1.5).roundToDouble();
      case ImageOverlay():
        t.widthPx = (_targetSize0 * f).clamp(24.0, maxW * 1.5).roundToDouble();
    }
  }

  void _onScaleUpdate(ScaleUpdateDetails d, Size box) {
    final t = _target;
    if (t == null) {
      // Phóng/kéo khung nhìn.
      setState(() {
        _zoom = (_zoom0 * d.scale).clamp(1.0, 5.0);
        final delta = d.localFocalPoint - _focal0;
        _pan = _zoom <= 1.001 ? Offset.zero : _pan0 + delta;
        final view = _viewRect(box);
        // Không kéo ảnh ra khỏi khung quá nửa.
        final maxX = math.max(0.0, (view.width - box.width) / 2 + box.width * 0.25);
        final maxY = math.max(0.0, (view.height - box.height) / 2 + box.height * 0.25);
        _pan = Offset(_pan.dx.clamp(-maxX, maxX), _pan.dy.clamp(-maxY, maxY));
      });
      return;
    }
    final p = _toImage(d.localFocalPoint, box);
    if (_resizing) {
      _applySize(t, (p - _centerPx).distance / _startDist);
      _c.touch();
      return;
    }
    if (d.pointerCount >= 2) {
      _applySize(t, d.scale);
      var deg = _targetRot0 + d.rotation * 180 / math.pi;
      final snap = (deg / 90).round() * 90.0;
      if ((deg - snap).abs() < 4) deg = snap;
      t.rotation = deg.roundToDouble();
    }
    final view = _viewRect(box);
    final dx = (d.localFocalPoint.dx - _focal0.dx) / view.width;
    final dy = (d.localFocalPoint.dy - _focal0.dy) / view.height;
    var cx = _targetStart.dx + dx, cy = _targetStart.dy + dy;
    if ((cx - 0.5).abs() < 8 / view.width) cx = 0.5;
    if ((cy - 0.5).abs() < 8 / view.height) cy = 0.5;
    t.cx = cx.clamp(-0.2, 1.2);
    t.cy = cy.clamp(-0.2, 1.2);
    _c.touch();
  }

  void _onTapUp(TapUpDetails d, Size box) {
    final p = _toImage(d.localPosition, box);
    switch (widget.mode) {
      case CanvasMode.tap:
        final img = _c.previewSize;
        if (p.dx >= 0 && p.dy >= 0 && p.dx <= img.width && p.dy <= img.height) widget.onTapImage?.call(p);
      case CanvasMode.overlay:
        final pxScale = _viewRect(box).width / _c.previewSize.width;
        final hit = _c.overlayAt(p, slop: 12 / pxScale);
        if (hit == null) {
          _c.selectOverlay(null);
        } else if (hit.id == _c.selectedOverlayId && hit is TextOverlay) {
          widget.onEditText?.call(hit);
        } else {
          _c.selectOverlay(hit.id);
        }
      case CanvasMode.view:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final box = Size(constraints.maxWidth, constraints.maxHeight);
        return ClipRect(
          child: Stack(
            fit: StackFit.expand,
            children: [
              RepaintBoundary(
                child: CustomPaint(painter: _Painter(_c, () => _viewRect(box), widget.mode == CanvasMode.overlay, widget.showFaceBoxes)),
              ),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (d) => _onTapUp(d, box),
                onDoubleTap: () => setState(() {
                  _zoom = _zoom > 1.01 ? 1 : 2.5;
                  _pan = Offset.zero;
                }),
                onLongPressStart: (_) {
                  if (widget.mode == CanvasMode.view) _c.setShowOriginal(true);
                },
                onLongPressEnd: (_) => _c.setShowOriginal(false),
                onScaleStart: (d) => _onScaleStart(d, box),
                onScaleUpdate: (d) => _onScaleUpdate(d, box),
                onScaleEnd: (_) => _target = null,
              ),
              if (_c.showOriginal) const Positioned(top: 10, left: 10, child: _Badge('Ảnh gốc')),
            ],
          ),
        );
      },
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(color: const Color(0xAA000000), borderRadius: BorderRadius.circular(999)),
    child: Text(
      text,
      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
    ),
  );
}

class _Painter extends CustomPainter {
  _Painter(this.c, this.viewRect, this.overlayMode, this.faceBoxes) : super(repaint: c);
  final EditorController c;
  final Rect Function() viewRect;
  final bool overlayMode;
  final bool faceBoxes;

  @override
  void paint(Canvas canvas, Size size) {
    if (!c.hasImage) return;
    final dst = viewRect();
    c.paintPreview(canvas, dst);
    final img = c.previewSize;
    final k = dst.width / img.width;

    if (faceBoxes) {
      final p = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = Ui.accent.withValues(alpha: 0.8);
      for (final f in c.previewFaces) {
        final path = Path();
        final oval = f.oval;
        for (var i = 0; i < oval.length; i++) {
          final o = Offset(dst.left + oval[i].x * k, dst.top + oval[i].y * k);
          if (i == 0) {
            path.moveTo(o.dx, o.dy);
          } else {
            path.lineTo(o.dx, o.dy);
          }
        }
        path.close();
        canvas.drawPath(path, p);
      }
    }

    final sel = c.selectedOverlay;
    if (!overlayMode || sel == null || c.showOriginal) return;
    final r = c.overlayPainter.boundsOf(sel, img);
    final cx = dst.left + r.center.dx * k, cy = dst.top + r.center.dy * k;
    canvas.save();
    canvas.translate(cx, cy);
    if (sel.rotation != 0) canvas.rotate(sel.rotation * math.pi / 180);
    final box = Rect.fromCenter(center: Offset.zero, width: r.width * k + 8, height: r.height * k + 8);
    canvas.drawRect(
      box,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = const Color(0x66000000),
    );
    canvas.drawRect(
      box,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = Colors.white,
    );
    canvas.drawCircle(box.bottomRight, 9, Paint()..color = const Color(0x66000000));
    canvas.drawCircle(box.bottomRight, 7.5, Paint()..color = Colors.white);
    canvas.drawCircle(box.bottomRight, 3, Paint()..color = Ui.accent);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _Painter old) => old.overlayMode != overlayMode || old.faceBoxes != faceBoxes;
}
