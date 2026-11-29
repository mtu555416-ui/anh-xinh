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
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 24),
              const Text(
                'Ảnh Xinh',
                style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: Ui.textHi, letterSpacing: -0.5),
              ),
              const SizedBox(height: 6),
              const Text('Chỉnh ảnh, làm đẹp, trang điểm, tách nền — tất cả xử lý ngay trên máy.', style: Ui.small),
              const Spacer(),
              _Tile(icon: Icons.photo_library_rounded, title: 'Chỉnh ảnh', subtitle: 'Chọn ảnh trong thư viện', onTap: () => _open()),
              const SizedBox(height: 12),
              _Tile(icon: Icons.photo_camera_rounded, title: 'Chụp mới', subtitle: 'Chụp rồi chỉnh ngay', onTap: () => _open(camera: true)),
              const SizedBox(height: 12),
              _Tile(icon: Icons.grid_view_rounded, title: 'Ghép ảnh', subtitle: '2–9 ảnh, nhiều bố cục', onTap: _collage),
              const Spacer(),
              if (_busy) const Center(child: CircularProgressIndicator(color: Ui.accent)),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.icon, required this.title, required this.subtitle, required this.onTap});
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Ui.panel,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Ui.line),
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(color: Ui.accent.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(14)),
              child: Icon(icon, color: Ui.accent, size: 24),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Ui.title),
                  const SizedBox(height: 2),
                  Text(subtitle, style: Ui.small),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: Ui.textLow),
          ],
        ),
      ),
    );
  }
}
