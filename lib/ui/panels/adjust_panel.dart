/// Bảng "Chỉnh": các thanh trượt màu cơ bản, HSL theo dải, đường cong, tách tông.
library;

import 'package:flutter/material.dart';

import '../../core/recipe.dart';
import '../editor_controller.dart';
import '../tokens.dart';
import '../widgets/common.dart';
import '../widgets/curve_editor.dart';

class _Item {
  const _Item(this.id, this.label, this.icon, this.min);
  final String id;
  final String label;
  final IconData icon;
  final double min;
}

const List<_Item> _items = [
  _Item('exposure', 'Phơi sáng', Icons.exposure_rounded, -100),
  _Item('brightness', 'Độ sáng', Icons.light_mode_rounded, -100),
  _Item('contrast', 'Tương phản', Icons.contrast_rounded, -100),
  _Item('saturation', 'Độ rực', Icons.water_drop_rounded, -100),
  _Item('vibrance', 'Sống động', Icons.auto_awesome_rounded, -100),
  _Item('temperature', 'Nhiệt độ', Icons.thermostat_rounded, -100),
  _Item('tint', 'Sắc', Icons.palette_rounded, -100),
  _Item('highlights', 'Vùng sáng', Icons.wb_sunny_rounded, -100),
  _Item('shadows', 'Vùng tối', Icons.nightlight_round, -100),
  _Item('whites', 'Trắng', Icons.brightness_7_rounded, -100),
  _Item('blacks', 'Đen', Icons.brightness_3_rounded, -100),
  _Item('sharpen', 'Độ nét', Icons.details_rounded, 0),
  _Item('clarity', 'Rõ nét', Icons.blur_on_rounded, -100),
  _Item('dehaze', 'Khử sương', Icons.foggy, -100),
  _Item('fade', 'Phai', Icons.gradient_rounded, 0),
  _Item('grain', 'Hạt', Icons.grain_rounded, 0),
  _Item('vignette', 'Tối góc', Icons.vignette_rounded, -100),
  _Item('hsl', 'HSL', Icons.color_lens_rounded, 0),
  _Item('curves', 'Đường cong', Icons.show_chart_rounded, 0),
  _Item('split', 'Tách tông', Icons.invert_colors_rounded, 0),
];

const List<String> _bandNames = ['Đỏ', 'Cam', 'Vàng', 'Lục', 'Lam ngọc', 'Lam', 'Tím', 'Hồng'];
const List<int> _bandColors = [0xFFE53935, 0xFFFB8C00, 0xFFFDD835, 0xFF43A047, 0xFF00ACC1, 0xFF1E88E5, 0xFF8E24AA, 0xFFEC407A];

class AdjustPanel extends StatefulWidget {
  const AdjustPanel({super.key, required this.controller});
  final EditorController controller;

  @override
  State<AdjustPanel> createState() => _AdjustPanelState();
}

class _AdjustPanelState extends State<AdjustPanel> {
  String _item = 'exposure';
  int _band = 0;
  int _curveChannel = 0;

  EditorController get _c => widget.controller;
  Adjustments get _a => _c.recipe.adjust;

  double _get(String id) => switch (id) {
    'exposure' => _a.exposure,
    'brightness' => _a.brightness,
    'contrast' => _a.contrast,
    'saturation' => _a.saturation,
    'vibrance' => _a.vibrance,
    'temperature' => _a.temperature,
    'tint' => _a.tint,
    'highlights' => _a.highlights,
    'shadows' => _a.shadows,
    'whites' => _a.whites,
    'blacks' => _a.blacks,
    'sharpen' => _a.sharpen,
    'clarity' => _a.clarity,
    'dehaze' => _a.dehaze,
    'fade' => _a.fade,
    'grain' => _a.grain,
    'vignette' => _a.vignette,
    _ => 0,
  };

  void _set(String id, double v) {
    switch (id) {
      case 'exposure':
        _a.exposure = v;
      case 'brightness':
        _a.brightness = v;
      case 'contrast':
        _a.contrast = v;
      case 'saturation':
        _a.saturation = v;
      case 'vibrance':
        _a.vibrance = v;
      case 'temperature':
        _a.temperature = v;
      case 'tint':
        _a.tint = v;
      case 'highlights':
        _a.highlights = v;
      case 'shadows':
        _a.shadows = v;
      case 'whites':
        _a.whites = v;
      case 'blacks':
        _a.blacks = v;
      case 'sharpen':
        _a.sharpen = v;
      case 'clarity':
        _a.clarity = v;
      case 'dehaze':
        _a.dehaze = v;
      case 'fade':
        _a.fade = v;
      case 'grain':
        _a.grain = v;
      case 'vignette':
        _a.vignette = v;
    }
    _c.touch();
  }

  bool _active(String id) => switch (id) {
    'hsl' => _a.hsl.any((v) => v != 0),
    'curves' => !_a.curves.every(Adjustments.isCurveIdentity),
    'split' => _a.splitShadowAmount != 0 || _a.splitHighlightAmount != 0,
    _ => _get(id) != 0,
  };

  @override
  Widget build(BuildContext context) {
    final item = _items.firstWhere((i) => i.id == _item);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: _item == 'curves' ? 236 : (_item == 'hsl' ? 170 : (_item == 'split' ? 150 : 56)),
          child: switch (_item) {
            'hsl' => _hsl(),
            'curves' => _curves(),
            'split' => _split(),
            _ => Center(
              child: ValueSlider(value: _get(_item), min: item.min, max: 100, onStart: _c.checkpoint, onChanged: (v) => _set(_item, v)),
            ),
          },
        ),
        ToolRow(
          children: [
            for (final i in _items)
              ToolButton(
                icon: i.icon,
                label: i.label,
                selected: _item == i.id,
                active: _active(i.id),
                onTap: () => setState(() => _item = i.id),
              ),
          ],
        ),
      ],
    );
  }

  Widget _hsl() {
    final base = _band * 3;
    return Column(
      children: [
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              for (var i = 0; i < 8; i++)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Tooltip(
                    message: _bandNames[i],
                    child: Swatch(
                      argb: _bandColors[i],
                      selected: _band == i,
                      onTap: () => setState(() => _band = i),
                      child: (_a.hsl[i * 3] != 0 || _a.hsl[i * 3 + 1] != 0 || _a.hsl[i * 3 + 2] != 0)
                          ? Container(
                              width: 6,
                              height: 6,
                              decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                            )
                          : null,
                    ),
                  ),
                ),
            ],
          ),
        ),
        ValueSlider(
          label: 'Sắc độ',
          value: _a.hsl[base],
          onStart: _c.checkpoint,
          onChanged: (v) {
            _a.hsl[base] = v;
            _c.touch();
          },
        ),
        ValueSlider(
          label: 'Độ rực',
          value: _a.hsl[base + 1],
          onStart: _c.checkpoint,
          onChanged: (v) {
            _a.hsl[base + 1] = v;
            _c.touch();
          },
        ),
        ValueSlider(
          label: 'Độ sáng',
          value: _a.hsl[base + 2],
          onStart: _c.checkpoint,
          onChanged: (v) {
            _a.hsl[base + 2] = v;
            _c.touch();
          },
        ),
      ],
    );
  }

  Widget _curves() {
    const names = ['Tổng', 'Đỏ', 'Lục', 'Lam'];
    const colors = [Ui.textHi, Color(0xFFE53935), Color(0xFF43A047), Color(0xFF1E88E5)];
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              for (var i = 0; i < 4; i++)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Chip2(label: names[i], selected: _curveChannel == i, onTap: () => setState(() => _curveChannel = i)),
                ),
              const Spacer(),
              Chip2(
                label: 'Đặt lại',
                selected: false,
                onTap: () => _c.edit(() => _a.curves[_curveChannel] = const [CurvePoint(0, 0), CurvePoint(1, 1)]),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: CurveEditor(
            points: _a.curves[_curveChannel],
            color: colors[_curveChannel],
            onStart: _c.checkpoint,
            onChanged: (pts) {
              _a.curves[_curveChannel] = pts;
              _c.touch();
            },
          ),
        ),
      ],
    );
  }

  Widget _split() {
    return Column(
      children: [
        _hueRow('Vùng tối', _a.splitShadowHue, (h) => _a.splitShadowHue = h, _a.splitShadowAmount, (v) => _a.splitShadowAmount = v),
        _hueRow(
          'Vùng sáng',
          _a.splitHighlightHue,
          (h) => _a.splitHighlightHue = h,
          _a.splitHighlightAmount,
          (v) => _a.splitHighlightAmount = v,
        ),
      ],
    );
  }

  Widget _hueRow(String label, double hue, ValueChanged<double> setHue, double amount, ValueChanged<double> setAmount) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
      child: Row(
        children: [
          SizedBox(width: 72, child: Text(label, style: Ui.small)),
          Expanded(
            child: Column(
              children: [
                SizedBox(
                  height: 22,
                  child: LayoutBuilder(
                    builder: (context, c) {
                      void pick(Offset p) {
                        setHue((p.dx / c.maxWidth).clamp(0.0, 1.0) * 360);
                        _c.touch();
                      }

                      return GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onPanStart: (d) {
                          _c.checkpoint();
                          pick(d.localPosition);
                        },
                        onPanUpdate: (d) => pick(d.localPosition),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Container(
                              height: 10,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(5),
                                gradient: LinearGradient(
                                  colors: [for (var h = 0; h <= 360; h += 30) HSVColor.fromAHSV(1, h.toDouble(), 1, 1).toColor()],
                                ),
                              ),
                            ),
                            Align(
                              alignment: Alignment(hue / 360 * 2 - 1, 0),
                              child: Container(
                                width: 16,
                                height: 16,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: HSVColor.fromAHSV(1, hue, 1, 1).toColor(),
                                  border: Border.all(color: Colors.white, width: 2),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                SizedBox(
                  height: 36,
                  child: Row(
                    children: [
                      Expanded(
                        child: Slider(
                          value: amount.clamp(0, 100),
                          min: 0,
                          max: 100,
                          onChangeStart: (_) => _c.checkpoint(),
                          onChanged: (v) {
                            setAmount(v.roundToDouble());
                            _c.touch();
                          },
                        ),
                      ),
                      SizedBox(
                        width: 32,
                        child: Text(amount.round().toString(), style: Ui.mono, textAlign: TextAlign.right),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
