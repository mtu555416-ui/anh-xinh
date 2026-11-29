/// Bảng "Filter": danh mục, ảnh thu nhỏ của từng filter áp lên chính ảnh này,
/// và thanh cường độ.
library;

import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/filters.dart';
import '../../render/textures.dart';
import '../editor_controller.dart';
import '../tokens.dart';
import '../widgets/common.dart';

class _ThumbJob {
  const _ThumbJob(this.rgba, this.w, this.h);
  final Uint8List rgba;
  final int w;
  final int h;
}

Map<String, Uint8List> _bakeThumbs(_ThumbJob j) {
  final out = <String, Uint8List>{};
  for (final f in kFilters) {
    final lut = bakeFilterLut(f);
    final px = Uint8List(j.rgba.length);
    for (var i = 0; i < px.length; i += 4) {
      final c = sampleLut(lut, j.rgba[i], j.rgba[i + 1], j.rgba[i + 2]);
      px[i] = c[0];
      px[i + 1] = c[1];
      px[i + 2] = c[2];
      px[i + 3] = 255;
    }
    out[f.id] = px;
  }
  return out;
}

class FilterPanel extends StatefulWidget {
  const FilterPanel({super.key, required this.controller});
  final EditorController controller;

  @override
  State<FilterPanel> createState() => _FilterPanelState();
}

class _FilterPanelState extends State<FilterPanel> {
  String _category = kFilterCategories.first;
  final Map<String, ui.Image> _thumbs = {};
  ui.Image? _thumbSource;
  int _thumbW = 0, _thumbH = 0;

  EditorController get _c => widget.controller;

  @override
  void initState() {
    super.initState();
    _category = filterById(_c.recipe.filter.id).category;
    _buildThumbs();
  }

  @override
  void dispose() {
    for (final t in _thumbs.values) {
      t.dispose();
    }
    super.dispose();
  }

  Future<void> _buildThumbs() async {
    final base = _c.base;
    if (base == null) return;
    if (identical(_thumbSource, base.preview)) return;
    _thumbSource = base.preview;
    final (w, h) = fitWithin(base.preview.width, base.preview.height, 112);
    final small = await resizeImage(base.preview, w, h);
    final rgba = await rgbaFromImage(small);
    small.dispose();
    final map = await compute(_bakeThumbs, _ThumbJob(rgba, w, h));
    if (!mounted) return;
    for (final t in _thumbs.values) {
      t.dispose();
    }
    _thumbs.clear();
    for (final e in map.entries) {
      _thumbs[e.key] = await imageFromRgba(e.value, w, h);
    }
    _thumbW = w;
    _thumbH = h;
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (_c.base != null && !identical(_thumbSource, _c.base!.preview)) _buildThumbs();
    final filter = _c.recipe.filter;
    final list = kFilters.where((f) => f.category == _category || f.id == 'none').toList();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 48,
          child: filter.id == 'none'
              ? const Center(child: Text('Chọn một filter rồi kéo để chỉnh cường độ', style: Ui.small))
              : ValueSlider(
                  label: 'Cường độ',
                  value: filter.strength,
                  min: 0,
                  max: 100,
                  onStart: _c.checkpoint,
                  onChanged: (v) {
                    filter.strength = v;
                    _c.touch();
                  },
                ),
        ),
        SizedBox(
          height: 108,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            itemCount: list.length,
            itemBuilder: (context, i) {
              final f = list[i];
              final selected = f.id == filter.id;
              final thumb = _thumbs[f.id];
              return GestureDetector(
                onTap: () => _c.edit(() {
                  filter.id = f.id;
                  if (filter.strength == 0) filter.strength = 100;
                }),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Column(
                    children: [
                      Container(
                        width: 68,
                        height: 80,
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(
                          color: Ui.raised,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: selected ? Ui.accent : Ui.lineSoft, width: selected ? 1.5 : 1),
                        ),
                        child: thumb == null
                            ? const Center(child: Icon(Icons.hourglass_empty_rounded, size: 16, color: Ui.textLow))
                            : CustomPaint(painter: _ThumbPainter(thumb, _thumbW, _thumbH)),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        f.name,
                        style: TextStyle(fontSize: 10.5, fontWeight: selected ? FontWeight.w600 : FontWeight.w500, color: selected ? Ui.textHi : Ui.textMid),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 6),
        ChipRow<String>(
          options: {for (final c in kFilterCategories) c: c},
          value: _category,
          onSelected: (c) => setState(() => _category = c),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

class _ThumbPainter extends CustomPainter {
  _ThumbPainter(this.image, this.w, this.h);
  final ui.Image image;
  final int w;
  final int h;

  @override
  void paint(Canvas canvas, Size size) {
    final k = (size.width / w) > (size.height / h) ? size.width / w : size.height / h;
    final dw = w * k, dh = h * k;
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
      Rect.fromLTWH((size.width - dw) / 2, (size.height - dh) / 2, dw, dh),
      Paint()..filterQuality = FilterQuality.low,
    );
  }

  @override
  bool shouldRepaint(covariant _ThumbPainter old) => old.image != image;
}
