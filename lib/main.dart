import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'ml/face_service.dart';
import 'ml/generative_service.dart';
import 'ml/segment_service.dart';
import 'ui/home_screen.dart';
import 'ui/tokens.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.light),
  );
  runApp(const AnhXinhApp());
}

class AnhXinhApp extends StatelessWidget {
  const AnhXinhApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Ảnh Xinh',
      debugShowCheckedModeBanner: false,
      theme: appTheme(),
      home: HomeScreen(
        faceService: MlKitFaceService(),
        segmentService: MlKitSegmentService(),
        // Thay bằng dịch vụ máy chủ của NDB khi có; xem lib/ml/generative_service.dart.
        generative: NoGenerativeService(),
      ),
    );
  }
}
