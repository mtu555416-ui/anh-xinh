/// Bảng "Trang điểm": son, má hồng, phấn mắt, kẻ mắt, lông mày, tạo khối, bắt sáng.
library;

import 'package:flutter/material.dart';

import '../../core/recipe.dart';
import '../editor_controller.dart';
import '../tokens.dart';
import '../widgets/common.dart';

const List<int> _lipColors = [
  0xFFC2392B,
  0xFFE0433C,
  0xFFB5213E,
  0xFF8E2A3C,
  0xFFD96A6A,
  0xFFE88A8A,
  0xFFC97B63,
  0xFFB45C4A,
  0xFF7A2E2E,
  0xFFEE5FA0,
];
const List<int> _blushColors = [0xFFE88A8A, 0xFFF4A3B1, 0xFFE57373, 0xFFEFA07A, 0xFFD9839A, 0xFFF2B5C4];
const List<int> _shadowColors = [0xFFB07A5A, 0xFF8C5A3C, 0xFFC99A7A, 0xFF9A6B8C, 0xFF7A6A8C, 0xFF5A4A3C, 0xFFD88A6A, 0xFF4A5A7A];
const List<int> _linerColors = [0xFF1A1414, 0xFF3A2A22, 0xFF2A2A4A, 0xFF4A2A2A];
const List<int> _browColors = [0xFF4A3327, 0xFF2E2420, 0xFF6B4A36, 0xFF8A6A4A, 0xFF5A4A4A];

class MakeupPanel extends StatefulWidget {
  const MakeupPanel({super.key, required this.controller});
  final EditorController controller;

  @override
  State<MakeupPanel> createState() => _MakeupPanelState();
}

class _MakeupPanelState extends State<MakeupPanel> {
  String _item = 'lip';

  EditorController get _c => widget.controller;
  Makeup get _m => _c.recipe.makeup;

  @override
  Widget build(BuildContext context) {
    if (!_c.hasFace) {
      return const SizedBox(
        height: 134,
        child: Center(
          child: Text('Không thấy khuôn mặt trong ảnh. Trang điểm cần ảnh có mặt rõ.', style: Ui.small, textAlign: TextAlign.center),
        ),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(height: 100, child: _editor()),
        ToolRow(
          children: [
            ToolButton(
              icon: Icons.favorite_rounded,
              label: 'Son',
              selected: _item == 'lip',
              active: _m.lipAmount > 0,
              onTap: () => setState(() => _item = 'lip'),
            ),
            ToolButton(
              icon: Icons.blur_circular_rounded,
              label: 'Má hồng',
              selected: _item == 'blush',
              active: _m.blushAmount > 0,
              onTap: () => setState(() => _item = 'blush'),
            ),
            ToolButton(
              icon: Icons.remove_red_eye_rounded,
              label: 'Phấn mắt',
              selected: _item == 'shadow',
              active: _m.eyeshadowAmount > 0,
              onTap: () => setState(() => _item = 'shadow'),
            ),
            ToolButton(
              icon: Icons.edit_rounded,
              label: 'Kẻ mắt',
              selected: _item == 'liner',
              active: _m.eyelinerAmount > 0,
              onTap: () => setState(() => _item = 'liner'),
            ),
            ToolButton(
              icon: Icons.horizontal_rule_rounded,
              label: 'Lông mày',
              selected: _item == 'brow',
              active: _m.browAmount > 0,
              onTap: () => setState(() => _item = 'brow'),
            ),
            ToolButton(
              icon: Icons.texture_rounded,
              label: 'Tạo khối',
              selected: _item == 'contour',
              active: _m.contourAmount > 0,
              onTap: () => setState(() => _item = 'contour'),
            ),
            ToolButton(
              icon: Icons.flare_rounded,
              label: 'Bắt sáng',
              selected: _item == 'highlight',
              active: _m.highlightAmount > 0,
              onTap: () => setState(() => _item = 'highlight'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _amount(double value, ValueChanged<double> set) => ValueSlider(
    label: 'Cường độ',
    value: value,
    min: 0,
    max: 100,
    onStart: _c.checkpoint,
    onChanged: (v) {
      set(v);
      _c.touch();
    },
  );

  Widget _colors(List<int> colors, int value, ValueChanged<int> set, {double? amount, ValueChanged<double>? setAmount}) => SwatchRow(
    colors: colors,
    value: value,
    onChanged: (c) => _c.edit(() {
      set(c);
      if (amount != null && amount == 0 && setAmount != null) setAmount(60);
    }),
  );

  Widget _editor() {
    switch (_item) {
      case 'lip':
        return Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: _colors(_lipColors, _m.lipColor, (c) => _m.lipColor = c, amount: _m.lipAmount, setAmount: (v) => _m.lipAmount = v),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Row(
                    children: [
                      for (final (i, l) in const [(0, 'Lì'), (1, 'Bóng'), (2, 'Nhoè')])
                        Padding(
                          padding: const EdgeInsets.only(left: 4),
                          child: Chip2(label: l, selected: _m.lipStyle == i, onTap: () => _c.edit(() => _m.lipStyle = i)),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            _amount(_m.lipAmount, (v) => _m.lipAmount = v),
          ],
        );
      case 'blush':
        return Column(
          children: [
            _colors(_blushColors, _m.blushColor, (c) => _m.blushColor = c, amount: _m.blushAmount, setAmount: (v) => _m.blushAmount = v),
            _amount(_m.blushAmount, (v) => _m.blushAmount = v),
          ],
        );
      case 'shadow':
        return Column(
          children: [
            _colors(
              _shadowColors,
              _m.eyeshadowColor,
              (c) => _m.eyeshadowColor = c,
              amount: _m.eyeshadowAmount,
              setAmount: (v) => _m.eyeshadowAmount = v,
            ),
            _amount(_m.eyeshadowAmount, (v) => _m.eyeshadowAmount = v),
          ],
        );
      case 'liner':
        return Column(
          children: [
            _colors(
              _linerColors,
              _m.eyelinerColor,
              (c) => _m.eyelinerColor = c,
              amount: _m.eyelinerAmount,
              setAmount: (v) => _m.eyelinerAmount = v,
            ),
            _amount(_m.eyelinerAmount, (v) => _m.eyelinerAmount = v),
          ],
        );
      case 'brow':
        return Column(
          children: [
            _colors(_browColors, _m.browColor, (c) => _m.browColor = c, amount: _m.browAmount, setAmount: (v) => _m.browAmount = v),
            _amount(_m.browAmount, (v) => _m.browAmount = v),
          ],
        );
      case 'contour':
        return Column(children: [const SizedBox(height: 40), _amount(_m.contourAmount, (v) => _m.contourAmount = v)]);
      default:
        return Column(children: [const SizedBox(height: 40), _amount(_m.highlightAmount, (v) => _m.highlightAmount = v)]);
    }
  }
}
