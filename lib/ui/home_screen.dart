/// Trang chủ: chọn ảnh để chỉnh, chụp mới, hoặc ghép nhiều ảnh.
library;

import 'package:flutter/material.dart';

import '../ml/face_service.dart';
import '../ml/generative_service.dart';
import '../ml/image_io.dart';
import '../ml/segment_service.dart';
import '../render/shader_pipeline.dart';
import 'collage_screen.dart';
import 'editor_controller.dart';
import 'editor_screen.dart';
import 'tokens.dart';
import 'widgets/common.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.faceService, required this.segmentService, required this.generative});
  final FaceService faceService;
  final SegmentService segmentService;
  final GenerativeService generative;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _busy = false;

  Future<void> _open({bool camera = false}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final p = await ImageIO.pick(camera: camera);
      if (p == null || !mounted) return;
      final shaders = await StudioShaders.load();
      final controller = EditorController(shaders: shaders, faceService: widget.faceService, segmentService: widget.segmentService);
      final load = controller.loadBytes(p.bytes);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => EditorScreen(controller: controller, generative: widget.generative),
        ),
      );
      await load;
      controller.dispose();
    } catch (e) {
      if (mounted) toast(context, 'Không mở được ảnh: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _collage() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final photos = await ImageIO.pickMany(limit: 9);
      if (photos.length < 2) {
        if (mounted && photos.isNotEmpty) toast(context, 'Chọn ít nhất 2 ảnh để ghép.');
        return;
      }
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => CollageScreen(photos: photos)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Ui.bg,
      body: Stack(
        children: [
          // Ánh sáng ấm rất nhẹ ở góc trên để nền không phẳng lì.
          const Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment(-0.7, -1.1),
                    radius: 0.9,
                    colors: [Color(0x2ED9B36A), Color(0x00D9B36A)],
                    stops: [0.0, 1.0],
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 56),
                  const Text('XiTu', style: Ui.display),
                  const SizedBox(height: 10),
                  Container(width: 36, height: 1, color: Ui.accent),
                  const SizedBox(height: 14),
                  const Text(
                    'Chỉnh ảnh, làm đẹp, trang điểm, tách nền.\nMọi thứ xử lý ngay trên máy — không tài khoản, không tải lên.',
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w300, color: Ui.textMid, height: 1.5),
                  ),
                  const Spacer(),
                  _Tile(index: '01', icon: Icons.photo_outlined, title: 'Chỉnh ảnh', subtitle: 'Chọn một ảnh trong thư viện', onTap: () => _open()),
                  _Tile(index: '02', icon: Icons.camera_alt_outlined, title: 'Chụp mới', subtitle: 'Chụp rồi chỉnh ngay', onTap: () => _open(camera: true)),
                  _Tile(index: '03', icon: Icons.grid_view_outlined, title: 'Ghép ảnh', subtitle: '2–9 ảnh, 11 bố cục', onTap: _collage, last: true),
                  const SizedBox(height: 28),
                  Row(
                    children: [
                      const Expanded(child: Text('Xử lý trên máy · Không gửi ảnh đi đâu', style: Ui.label)),
                      if (_busy) const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 1.5)),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.index, required this.icon, required this.title, required this.subtitle, required this.onTap, this.last = false});
  final String index;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 18),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: last ? Colors.transparent : Ui.line))),
        child: Row(
          children: [
            Text(index, style: Ui.mono.copyWith(color: Ui.textLow)),
            const SizedBox(width: 18),
            Icon(icon, color: Ui.accent, size: 22),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontFamily: Ui.serif, fontSize: 20, fontWeight: FontWeight.w500, color: Ui.textHi)),
                  const SizedBox(height: 3),
                  Text(subtitle, style: Ui.small),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_rounded, color: Ui.textLow, size: 18),
          ],
        ),
      ),
    );
  }
}
