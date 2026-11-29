/// Các mảnh giao diện dùng chung cho mọi bảng công cụ.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/color_math.dart';
import '../tokens.dart';

/// Thanh trượt có giá trị ở giữa (−100..100) hoặc từ 0 (0..100), kiểu Meitu:
/// vạch số nổi phía trên núm, chạm hai lần để về 0.
class ValueSlider extends StatelessWidget {
  const ValueSlider({
    super.key,
    required this.value,
    required this.onChanged,
    this.onStart,
    this.onEnd,
    this.min = -100,
    this.max = 100,
    this.label,
  });

  final double value;
  final ValueChanged<double> onChanged;
  final VoidCallback? onStart;
  final VoidCallback? onEnd;
  final double min;
  final double max;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final v = value.clamp(min, max).toDouble();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          if (label != null)
            SizedBox(
              width: 72,
              child: Text(label!, style: Ui.small.copyWith(color: Ui.textMid), maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          Expanded(
            child: GestureDetector(
              onDoubleTap: () {
                onStart?.call();
                onChanged(min < 0 ? 0 : min);
                onEnd?.call();
              },
              child: Slider(
                value: v,
                min: min,
                max: max,
                onChangeStart: (_) => onStart?.call(),
                onChanged: (x) => onChanged(x.roundToDouble()),
                onChangeEnd: (_) => onEnd?.call(),
              ),
            ),
          ),
          SizedBox(
            width: 40,
            child: Text(v.round().toString(), style: Ui.mono, textAlign: TextAlign.right),
          ),
        ],
      ),
    );
  }
}

/// Nút công cụ dạng cột: biểu tượng + nhãn. Không ô nền; trạng thái chọn
/// bằng màu nhấn và một vạch mảnh dưới nhãn, trạng thái "có giá trị" bằng
/// chấm nhỏ.
class ToolButton extends StatelessWidget {
  const ToolButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.selected = false,
    this.active = false,
    this.width = 68,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  /// Đang mở bảng này.
  final bool selected;

  /// Có giá trị khác 0 (chấm nhỏ).
  final bool active;
  final double width;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? Ui.accent : Ui.textMid;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: width,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 44,
              height: 40,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  AnimatedContainer(
                    duration: Ui.fast,
                    curve: Ui.ease,
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: selected ? Ui.accent.withValues(alpha: 0.10) : Colors.transparent,
                      border: Border.all(color: selected ? Ui.accent.withValues(alpha: 0.45) : Colors.transparent, width: 1),
                    ),
                    child: Icon(icon, size: 21, color: fg),
                  ),
                  if (active)
                    Positioned(
                      right: 1,
                      top: 1,
                      child: Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(color: Ui.accent, shape: BoxShape.circle),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: TextStyle(fontSize: 10.5, fontWeight: selected ? FontWeight.w600 : FontWeight.w500, color: selected ? Ui.textHi : Ui.textMid, letterSpacing: 0.1),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

/// Dãy nút công cụ cuộn ngang.
class ToolRow extends StatelessWidget {
  const ToolRow({super.key, required this.children, this.height = 78});
  final List<Widget> children;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 8), children: children),
    );
  }
}

class Chip2 extends StatelessWidget {
  const Chip2({super.key, required this.label, required this.selected, required this.onTap, this.icon});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? Ui.accent : Ui.textMid;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: Ui.fast,
        curve: Ui.ease,
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? Ui.accent.withValues(alpha: 0.10) : Ui.raised,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: selected ? Ui.accent.withValues(alpha: 0.55) : Ui.line, width: 1),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[Icon(icon, size: 14, color: fg), const SizedBox(width: 5)],
            Text(
              label,
              style: TextStyle(fontSize: 12, fontWeight: selected ? FontWeight.w600 : FontWeight.w500, color: selected ? Ui.textHi : Ui.textMid, letterSpacing: 0.2),
            ),
          ],
        ),
      ),
    );
  }
}

class ChipRow<T> extends StatelessWidget {
  const ChipRow({super.key, required this.options, required this.value, required this.onSelected});
  final Map<T, String> options;
  final T value;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 36,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        children: [
          for (final e in options.entries)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Chip2(label: e.value, selected: e.key == value, onTap: () => onSelected(e.key)),
            ),
        ],
      ),
    );
  }
}

class PrimaryButton extends StatelessWidget {
  const PrimaryButton({super.key, required this.label, required this.onTap, this.icon, this.primary = true});
  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final fg = primary ? Ui.onAccent : Ui.textHi;
    return AnimatedOpacity(
      duration: Ui.fast,
      opacity: onTap == null ? 0.35 : 1,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          decoration: BoxDecoration(
            color: primary ? Ui.accent : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
            border: primary ? null : Border.all(color: Ui.line),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[Icon(icon, size: 17, color: fg), const SizedBox(width: 7)],
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: fg, letterSpacing: 0.3),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class Swatch extends StatelessWidget {
  const Swatch({super.key, required this.argb, required this.selected, required this.onTap, this.size = 32, this.child});
  final int argb;
  final bool selected;
  final VoidCallback onTap;
  final double size;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        width: size,
        height: size,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: selected ? Ui.accent : Colors.transparent, width: 1.5),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Color(argb),
            border: Border.all(color: Ui.line),
          ),
          child: child == null ? null : Center(child: child),
        ),
      ),
    );
  }
}

/// Dãy ô màu + ô "màu khác" mở bảng chọn.
class SwatchRow extends StatelessWidget {
  const SwatchRow({super.key, required this.colors, required this.value, required this.onChanged, this.title = 'Màu'});
  final List<int> colors;
  final int value;
  final ValueChanged<int> onChanged;
  final String title;

  @override
  Widget build(BuildContext context) {
    final custom = !colors.contains(value);
    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        children: [
          for (final c in colors)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Swatch(argb: c, selected: c == value, onTap: () => onChanged(c)),
            ),
          Swatch(
            argb: custom ? value : 0xFF1C1A18,
            selected: custom,
            onTap: () => showColorSheet(context, title: title, initial: value, onChanged: onChanged),
            child: Icon(Icons.colorize_rounded, size: 15, color: custom ? Color(bestInkOn(value)) : Ui.textMid),
          ),
        ],
      ),
    );
  }
}

/// Bảng chọn màu: ô bão hoà/sáng, thanh sắc độ, mã hex.
Future<void> showColorSheet(BuildContext context, {required String title, required int initial, required ValueChanged<int> onChanged}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Ui.panel,
    barrierColor: Colors.transparent,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      side: BorderSide(color: Ui.line),
    ),
    builder: (_) => _ColorSheet(title: title, initial: initial, onChanged: onChanged),
  );
}

class _ColorSheet extends StatefulWidget {
  const _ColorSheet({required this.title, required this.initial, required this.onChanged});
  final String title;
  final int initial;
  final ValueChanged<int> onChanged;
  @override
  State<_ColorSheet> createState() => _ColorSheetState();
}

class _ColorSheetState extends State<_ColorSheet> {
  late double _h, _s, _v;
  late final TextEditingController _hex;

  @override
  void initState() {
    super.initState();
    final hsv = argbToHsv(widget.initial);
    _h = hsv[0];
    _s = hsv[1];
    _v = hsv[2];
    _hex = TextEditingController(text: toHexColor(widget.initial));
  }

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }

  int get _argb => hsvToArgb(_h, _s, _v);

  void _emit({bool syncHex = true}) {
    if (syncHex) _hex.text = toHexColor(_argb);
    widget.onChanged(_argb);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 12, 16, 12 + bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: Color(_argb),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Ui.line),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(widget.title, style: Ui.body)),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text(
                    'Xong',
                    style: TextStyle(color: Ui.accent, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 140,
              child: LayoutBuilder(
                builder: (context, c) {
                  void pick(Offset p) {
                    _s = (p.dx / c.maxWidth).clamp(0.0, 1.0);
                    _v = 1 - (p.dy / c.maxHeight).clamp(0.0, 1.0);
                    _emit();
                  }

                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onPanDown: (d) => pick(d.localPosition),
                    onPanUpdate: (d) => pick(d.localPosition),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(Ui.radius),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          DecoratedBox(
                            decoration: BoxDecoration(gradient: LinearGradient(colors: [Colors.white, Color(hsvToArgb(_h, 1, 1))])),
                          ),
                          const DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [Colors.transparent, Colors.black],
                              ),
                            ),
                          ),
                          Align(
                            alignment: Alignment(_s * 2 - 1, (1 - _v) * 2 - 1),
                            child: Container(
                              width: 18,
                              height: 18,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Color(_argb),
                                border: Border.all(color: Colors.white, width: 2),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 26,
              child: LayoutBuilder(
                builder: (context, c) {
                  void pick(Offset p) {
                    _h = (p.dx / c.maxWidth).clamp(0.0, 1.0) * 360;
                    _emit();
                  }

                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onPanDown: (d) => pick(d.localPosition),
                    onPanUpdate: (d) => pick(d.localPosition),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Container(
                          height: 12,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(6),
                            gradient: LinearGradient(colors: [for (var h = 0; h <= 360; h += 60) Color(hsvToArgb(h.toDouble(), 1, 1))]),
                          ),
                        ),
                        Align(
                          alignment: Alignment((_h / 360) * 2 - 1, 0),
                          child: Container(
                            width: 20,
                            height: 20,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Color(hsvToArgb(_h, 1, 1)),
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
            const SizedBox(height: 12),
            SizedBox(
              width: 120,
              child: TextField(
                controller: _hex,
                style: Ui.mono.copyWith(color: Ui.textHi, fontSize: 13),
                textCapitalization: TextCapitalization.characters,
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[#0-9a-fA-F]')), LengthLimitingTextInputFormatter(7)],
                decoration: const InputDecoration(hintText: '#RRGGBB'),
                onChanged: (text) {
                  final t = text.startsWith('#') ? text : '#$text';
                  if (t.length != 7) return;
                  final parsed = parseHexColor(t);
                  if (parsed == null) return;
                  final hsv = argbToHsv(parsed);
                  if (hsv[1] > 0.001) _h = hsv[0];
                  _s = hsv[1];
                  _v = hsv[2];
                  _emit(syncHex: false);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

void toast(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
