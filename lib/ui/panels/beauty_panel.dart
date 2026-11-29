/// Bảng "Làm đẹp" (da, răng, mắt, xoá mụn) và bảng "Tạo hình" (khuôn mặt).
library;

import 'package:flutter/material.dart';

import '../../core/recipe.dart';
import '../editor_controller.dart';
import '../tokens.dart';
import '../widgets/common.dart';

class _Item {
  const _Item(this.id, this.label, this.icon, {this.twoWay = false});
  final String id;
  final String label;
  final IconData icon;
  final bool twoWay;
}

const List<_Item> _skinItems = [
  _Item('smooth', 'Mịn da', Icons.face_retouching_natural_rounded),
  _Item('whiten', 'Trắng da', Icons.wb_sunny_rounded),
  _Item('blemish', 'Xoá mụn', Icons.healing_rounded),
  _Item('teethWhiten', 'Trắng răng', Icons.sentiment_satisfied_alt_rounded),
  _Item('eyeBright', 'Sáng mắt', Icons.remove_red_eye_rounded),
  _Item('darkCircles', 'Quầng thâm', Icons.visibility_off_rounded),
];

const List<_Item> _shapeItems = [
  _Item('faceSlim', 'Gọn mặt', Icons.face_rounded, twoWay: true),
  _Item('headSize', 'Nhỏ đầu', Icons.crop_free_rounded, twoWay: true),
  _Item('jaw', 'Góc hàm', Icons.change_history_rounded, twoWay: true),
  _Item('cheekbone', 'Gò má', Icons.radio_button_unchecked_rounded, twoWay: true),
  _Item('chinLength', 'Cằm dài', Icons.height_rounded, twoWay: true),
  _Item('chinWidth', 'Cằm V', Icons.details_rounded, twoWay: true),
  _Item('forehead', 'Trán', Icons.vertical_align_top_rounded, twoWay: true),
  _Item('eyeSize', 'To mắt', Icons.visibility_rounded, twoWay: true),
  _Item('eyeDistance', 'Khoảng mắt', Icons.swap_horiz_rounded, twoWay: true),
  _Item('eyeTilt', 'Đuôi mắt', Icons.trending_up_rounded, twoWay: true),
  _Item('noseWidth', 'Thon mũi', Icons.unfold_less_rounded, twoWay: true),
  _Item('noseBridge', 'Sống mũi', Icons.straighten_rounded, twoWay: true),
  _Item('noseLength', 'Dài mũi', Icons.unfold_more_rounded, twoWay: true),
  _Item('mouthSize', 'Cỡ miệng', Icons.tag_faces_rounded, twoWay: true),
  _Item('lipThickness', 'Dày môi', Icons.favorite_rounded, twoWay: true),
  _Item('smile', 'Cười', Icons.mood_rounded, twoWay: true),
];

class BeautyPanel extends StatefulWidget {
  const BeautyPanel({super.key, required this.controller, required this.reshape, required this.onBlemishMode});
  final EditorController controller;

  /// true: bảng Tạo hình; false: bảng Làm đẹp da.
  final bool reshape;

  /// Bật/tắt chế độ chạm để xoá mụn trên ảnh.
  final ValueChanged<bool> onBlemishMode;

  @override
  State<BeautyPanel> createState() => _BeautyPanelState();
}

class _BeautyPanelState extends State<BeautyPanel> {
  late String _item = widget.reshape ? 'faceSlim' : 'smooth';

  EditorController get _c => widget.controller;
  Beauty get _b => _c.recipe.beauty;

  double _get(String id) => switch (id) {
    'smooth' => _b.smooth,
    'whiten' => _b.whiten,
    'teethWhiten' => _b.teethWhiten,
    'eyeBright' => _b.eyeBright,
    'darkCircles' => _b.darkCircles,
    'faceSlim' => _b.faceSlim,
    'chinLength' => _b.chinLength,
    'chinWidth' => _b.chinWidth,
    'jaw' => _b.jaw,
    'forehead' => _b.forehead,
    'headSize' => _b.headSize,
    'eyeSize' => _b.eyeSize,
    'eyeDistance' => _b.eyeDistance,
    'eyeTilt' => _b.eyeTilt,
    'noseWidth' => _b.noseWidth,
    'noseLength' => _b.noseLength,
    'noseBridge' => _b.noseBridge,
    'mouthSize' => _b.mouthSize,
    'lipThickness' => _b.lipThickness,
    'smile' => _b.smile,
    'cheekbone' => _b.cheekbone,
    _ => 0,
  };

  void _set(String id, double v) {
    switch (id) {
      case 'smooth':
        _b.smooth = v;
      case 'whiten':
        _b.whiten = v;
      case 'teethWhiten':
        _b.teethWhiten = v;
      case 'eyeBright':
        _b.eyeBright = v;
      case 'darkCircles':
        _b.darkCircles = v;
      case 'faceSlim':
        _b.faceSlim = v;
      case 'chinLength':
        _b.chinLength = v;
      case 'chinWidth':
        _b.chinWidth = v;
      case 'jaw':
        _b.jaw = v;
      case 'forehead':
        _b.forehead = v;
      case 'headSize':
        _b.headSize = v;
      case 'eyeSize':
        _b.eyeSize = v;
      case 'eyeDistance':
        _b.eyeDistance = v;
      case 'eyeTilt':
        _b.eyeTilt = v;
      case 'noseWidth':
        _b.noseWidth = v;
      case 'noseLength':
        _b.noseLength = v;
      case 'noseBridge':
        _b.noseBridge = v;
      case 'mouthSize':
        _b.mouthSize = v;
      case 'lipThickness':
        _b.lipThickness = v;
      case 'smile':
        _b.smile = v;
      case 'cheekbone':
        _b.cheekbone = v;
    }
    _c.touch();
  }

  bool _needsFace(String id) => id != 'smooth' && id != 'whiten' && id != 'blemish';

  @override
  Widget build(BuildContext context) {
    final items = widget.reshape ? _shapeItems : _skinItems;
    final item = items.firstWhere((i) => i.id == _item, orElse: () => items.first);
    final noFace = !_c.hasFace && _needsFace(item.id);
    final blemish = item.id == 'blemish';
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 56,
          child: Center(
            child: noFace
                ? const Text(
                    'Không thấy khuôn mặt trong ảnh. Mục này cần ảnh có mặt rõ, nhìn thẳng.',
                    style: Ui.small,
                    textAlign: TextAlign.center,
                  )
                : blemish
                ? const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      'Chạm vào nốt mụn hoặc vết nhỏ trên ảnh để xoá. Phóng to để chạm chính xác.',
                      style: Ui.small,
                      textAlign: TextAlign.center,
                    ),
                  )
                : ValueSlider(
                    value: _get(item.id),
                    min: item.twoWay ? -100 : 0,
                    max: 100,
                    onStart: _c.checkpoint,
                    onChanged: (v) => _set(item.id, v),
                  ),
          ),
        ),
        ToolRow(
          children: [
            for (final i in items)
              ToolButton(
                icon: i.icon,
                label: i.label,
                selected: _item == i.id,
                active: i.id != 'blemish' && _get(i.id) != 0,
                onTap: () {
                  setState(() => _item = i.id);
                  widget.onBlemishMode(i.id == 'blemish');
                },
              ),
          ],
        ),
      ],
    );
  }
}
