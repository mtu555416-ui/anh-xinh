/// Ghép ảnh: chọn 2–9 ảnh, chọn bố cục và tỉ lệ, kéo để căn từng ô, lưu.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../core/collage.dart';
import '../ml/image_io.dart';
import '../render/textures.dart';
import 'tokens.dart';
import 'widgets/common.dart';

class _Cell {
  _Cell(this.image);
  final ui.Image image;
  Offset pan = Offset.zero; // tỉ lệ của ô
  double zoom = 1;
}

class CollageScreen extends StatefulWidget {
  const CollageScreen({super.key, required this.photos});
  final List<PickedPhoto> photos;

  @override
  State<CollageScreen> createState() => _CollageScreenState();
}

class _CollageScreenState extends State<CollageScreen> {
  final List<_Cell> _cells = [];
  CollageLayout? _layout;
  CollageRatio _ratio = CollageRatio.square;
  double _gap = 2; // % cạnh ngắn
  int _bg = 0xFFFFFFFF;
  bool _loading = true;
  int? _active;
  Offset _pan0 = Offset.zero;
  double _zoom0 = 1;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    for (final p in widget.photos) {
      _cells.add(_Cell(await decodeImageBytes(p.bytes, maxSide: 2048)));
    }
    final options = layoutsFor(_cells.length);
    _layout = options.isEmpty ? kCollageLayouts.last : options.first;
    if (mounted) setState(() => _loading = false);
  }

  @override
  void dispose() {
    for (final c in _cells) {
      c.image.dispose();
    }
    super.dispose();
  }

  Rect _frame(Size box) {
    final r = _ratio.value;
    final k = math.min((box.width - 24) / r, (box.height - 24));
    final w = k * r, h = k;
    return Rect.fromLTWH((box.width - w) / 2, (box.height - h) / 2, w, h);
  }

  Rect _cellRect(CollageCell c, Rect frame) {
    final gap = frame.shortestSide * _gap / 100;
    final r = Rect.fromLTWH(
      frame.left + c.left * frame.width,
      frame.top + c.top * frame.height,
      c.width * frame.width,
      c.height * frame.height,
    );
    return r.deflate(gap / 2);
  }

  void _paint(Canvas canvas, Rect frame, {bool chrome = true}) {
    final layout = _layout!;
    canvas.drawRect(frame, Paint()..color = Color(_bg));
    for (var i = 0; i < layout.cells.length; i++) {
      final r = _cellRect(layout.cells[i], frame);
      if (i >= _cells.length) {
        canvas.drawRect(r, Paint()..color = Ui.raised);
        continue;
      }
      final cell = _cells[i];
      final img = cell.image;
      final iw = img.width.toDouble(), ih = img.height.toDouble();
      final k = math.max(r.width / iw, r.height / ih) * cell.zoom;
      final dw = iw * k, dh = ih * k;
      final maxDx = math.max(0.0, (dw - r.width) / 2), maxDy = math.max(0.0, (dh - r.height) / 2);
      final dx = (cell.pan.dx * r.width).clamp(-maxDx, maxDx), dy = (cell.pan.dy * r.height).clamp(-maxDy, maxDy);
      canvas.save();
      canvas.clipRect(r);
      canvas.drawImageRect(
        img,
        Rect.fromLTWH(0, 0, iw, ih),
        Rect.fromCenter(center: r.center + Offset(dx, dy), width: dw, height: dh),
        Paint()..filterQuality = FilterQuality.medium,
      );
      canvas.restore();
      if (chrome && _active == i) {
        canvas.drawRect(
          r,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = Ui.accent,
        );
      }
    }
  }

  Future<void> _save() async {
    final messenger = ScaffoldMessenger.of(context);
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator(color: Ui.accent)),
    );
    try {
      const long = 2400.0;
      final r = _ratio.value;
      final w = r >= 1 ? long : long * r, h = r >= 1 ? long / r : long;
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      _paint(canvas, Rect.fromLTWH(0, 0, w, h), chrome: false);
      final pic = recorder.endRecording();
      final img = await pic.toImage(w.round(), h.round());
      pic.dispose();
      final bytes = await ImageIO.encode(img, quality: 95);
      img.dispose();
      await ImageIO.saveToGallery(bytes);
      messenger.showSnackBar(const SnackBar(content: Text('Đã lưu ảnh ghép vào thư viện.')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Không lưu được: $e')));
    } finally {
      if (mounted) Navigator.of(context, rootNavigator: true).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final options = layoutsFor(_cells.length);
    return Scaffold(
      backgroundColor: Ui.bg,
      body: SafeArea(
        child: Column(
          children: [
            SizedBox(
              height: 48,
              child: Row(
                children: [
                  IconButton(onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.close_rounded)),
                  const Expanded(child: Text('Ghép ảnh', style: Ui.title)),
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: PrimaryButton(label: 'Lưu', icon: Icons.download_rounded, onTap: _loading ? null : _save),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator(color: Ui.accent))
                  : LayoutBuilder(
                      builder: (context, c) {
                        final box = Size(c.maxWidth, c.maxHeight);
                        final frame = _frame(box);
                        return GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onScaleStart: (d) {
                            final cells = _layout!.cells;
                            _active = null;
                            for (var i = 0; i < cells.length && i < _cells.length; i++) {
                              if (_cellRect(cells[i], frame).contains(d.localFocalPoint)) _active = i;
                            }
                            if (_active != null) {
                              _pan0 = _cells[_active!].pan;
                              _zoom0 = _cells[_active!].zoom;
                            }
                            setState(() {});
                          },
                          onScaleUpdate: (d) {
                            final i = _active;
                            if (i == null) return;
                            final r = _cellRect(_layout!.cells[i], frame);
                            setState(() {
                              _cells[i].zoom = (_zoom0 * d.scale).clamp(1.0, 4.0);
                              _cells[i].pan = _pan0 + Offset(d.focalPointDelta.dx / r.width, d.focalPointDelta.dy / r.height) * 1.0;
                            });
                          },
                          child: CustomPaint(size: box, painter: _CollagePainter(this, frame)),
                        );
                      },
                    ),
            ),
            ColoredBox(
              color: Ui.panel,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 64,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      children: [
                        for (final l in options)
                          GestureDetector(
                            onTap: () => setState(() => _layout = l),
                            child: Container(
                              width: 56,
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              decoration: BoxDecoration(
                                color: Ui.raised,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: _layout == l ? Ui.accent : Ui.lineSoft, width: _layout == l ? 1.5 : 1),
                              ),
                              padding: const EdgeInsets.all(8),
                              child: CustomPaint(painter: _LayoutThumb(l)),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const SizedBox(width: 12),
                      for (final r in CollageRatio.values)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: Chip2(label: r.label, selected: _ratio == r, onTap: () => setState(() => _ratio = r)),
                        ),
                      const Spacer(),
                      Padding(
                        padding: const EdgeInsets.only(right: 12),
                        child: Chip2(label: 'Thêm ảnh', icon: Icons.add_rounded, selected: false, onTap: _addPhotos),
                      ),
                    ],
                  ),
                  ValueSlider(label: 'Khe', value: _gap, min: 0, max: 8, onChanged: (v) => setState(() => _gap = v)),
                  SizedBox(
                    height: 44,
                    child: SwatchRow(
                      colors: const [0xFFFFFFFF, 0xFF111111, 0xFFF4F1EC, 0xFFFFE4E9, 0xFF5B3021, 0xFF0F5531, 0xFFF4C70F],
                      value: _bg,
                      onChanged: (v) => setState(() => _bg = v),
                      title: 'Màu nền',
                    ),
                  ),
                  const SizedBox(height: 6),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _addPhotos() async {
    final remaining = 9 - _cells.length;
    if (remaining < 1) return;
    final more = await ImageIO.pickMany(limit: remaining);
    for (final p in more) {
      if (_cells.length >= 9) break;
      _cells.add(_Cell(await decodeImageBytes(p.bytes, maxSide: 2048)));
    }
    final options = layoutsFor(_cells.length);
    if (!options.contains(_layout) && options.isNotEmpty) _layout = options.first;
    if (mounted) setState(() {});
  }
}

class _CollagePainter extends CustomPainter {
  _CollagePainter(this.state, this.frame);
  final _CollageScreenState state;
  final Rect frame;
  @override
  void paint(Canvas canvas, Size size) => state._paint(canvas, frame);
  @override
  bool shouldRepaint(covariant _CollagePainter old) => true;
}

class _LayoutThumb extends CustomPainter {
  _LayoutThumb(this.layout);
  final CollageLayout layout;
  @override
  void paint(Canvas canvas, Size size) {
    for (final c in layout.cells) {
      final r = Rect.fromLTWH(c.left * size.width, c.top * size.height, c.width * size.width, c.height * size.height).deflate(1.5);
      canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(2)), Paint()..color = Ui.textMid);
    }
  }

  @override
  bool shouldRepaint(covariant _LayoutThumb old) => old.layout != layout;
}
