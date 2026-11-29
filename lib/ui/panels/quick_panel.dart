/// Bảng "Một chạm": các bộ làm đẹp và cái nhìn dựng sẵn, áp cả công thức.
library;

import 'package:flutter/material.dart';

import '../../core/recipe.dart';
import '../editor_controller.dart';
import '../tokens.dart';
import '../widgets/common.dart';

class QuickPreset {
  const QuickPreset(this.id, this.name, this.icon, this.apply);
  final String id;
  final String name;
  final IconData icon;
  final void Function(EditRecipe r) apply;
}

final List<QuickPreset> kQuickPresets = [
  QuickPreset('natural', 'Tự nhiên', Icons.spa_rounded, (r) {
    r.beauty
      ..smooth = 35
      ..whiten = 15
      ..eyeBright = 20
      ..darkCircles = 30
      ..faceSlim = 12
      ..eyeSize = 10;
    r.adjust
      ..exposure = 5
      ..vibrance = 8;
  }),
  QuickPreset('glow', 'Trong trẻo', Icons.auto_awesome_rounded, (r) {
    r.beauty
      ..smooth = 55
      ..whiten = 35
      ..teethWhiten = 30
      ..eyeBright = 30
      ..darkCircles = 45
      ..faceSlim = 20
      ..chinWidth = 15
      ..eyeSize = 18
      ..noseWidth = 15;
    r.filter
      ..id = 'trongtreo'
      ..strength = 70;
    r.makeup
      ..lipAmount = 30
      ..blushAmount = 25;
  }),
  QuickPreset('goddess', 'Nữ thần', Icons.diamond_rounded, (r) {
    r.beauty
      ..smooth = 65
      ..whiten = 40
      ..teethWhiten = 40
      ..eyeBright = 35
      ..darkCircles = 50
      ..faceSlim = 30
      ..chinWidth = 25
      ..jaw = 20
      ..headSize = 10
      ..eyeSize = 25
      ..noseWidth = 25
      ..noseBridge = 15
      ..lipThickness = 15;
    r.makeup
      ..lipAmount = 55
      ..lipStyle = 1
      ..blushAmount = 35
      ..eyeshadowAmount = 35
      ..eyelinerAmount = 45
      ..browAmount = 30
      ..contourAmount = 35
      ..highlightAmount = 40;
    r.filter
      ..id = 'hanmin'
      ..strength = 60;
  }),
  QuickPreset('film', 'Phim', Icons.camera_roll_rounded, (r) {
    r.beauty
      ..smooth = 25
      ..whiten = 10;
    r.filter
      ..id = 'phimam'
      ..strength = 85;
    r.adjust
      ..contrast = 8
      ..grain = 20;
  }),
  QuickPreset('hk', 'Hồng Kông', Icons.nightlife_rounded, (r) {
    r.beauty.smooth = 30;
    r.filter
      ..id = 'hk90'
      ..strength = 90;
    r.makeup.lipAmount = 40;
  }),
  QuickPreset('food', 'Ẩm thực', Icons.restaurant_rounded, (r) {
    r.filter
      ..id = 'ngonmieng'
      ..strength = 80;
    r.adjust
      ..sharpen = 25
      ..clarity = 15;
  }),
  QuickPreset('scenery', 'Phong cảnh', Icons.landscape_rounded, (r) {
    r.filter
      ..id = 'xanhrung'
      ..strength = 75;
    r.adjust
      ..dehaze = 25
      ..clarity = 20
      ..vibrance = 15;
  }),
  QuickPreset('bw', 'Đen trắng', Icons.filter_b_and_w_rounded, (r) {
    r.filter
      ..id = 'thanchi'
      ..strength = 100;
    r.adjust.contrast = 10;
  }),
];

class QuickPanel extends StatelessWidget {
  const QuickPanel({super.key, required this.controller});
  final EditorController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(
          height: 44,
          child: Center(
            child: Text(
              'Một chạm áp cả làm đẹp, trang điểm và filter — chỉnh tiếp ở các tab khác.',
              style: Ui.small,
              textAlign: TextAlign.center,
            ),
          ),
        ),
        ToolRow(
          children: [
            ToolButton(icon: Icons.restart_alt_rounded, label: 'Gốc', onTap: c.resetAll),
            for (final p in kQuickPresets)
              ToolButton(
                icon: p.icon,
                label: p.name,
                onTap: () => c.edit(() {
                  c.recipe = EditRecipe();
                  p.apply(c.recipe);
                }),
              ),
          ],
        ),
      ],
    );
  }
}
