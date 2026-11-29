/// Màu và kiểu chữ của khung giao diện. Nền xám trung tính để không làm lệch
/// cảm nhận màu ảnh; một màu nhấn duy nhất cho trạng thái đang chọn.
library;

import 'package:flutter/material.dart';

abstract final class Ui {
  static const Color bg = Color(0xFF0E0F11);
  static const Color panel = Color(0xFF16181B);
  static const Color raised = Color(0xFF212429);
  static const Color line = Color(0xFF2D3137);
  static const Color textHi = Color(0xFFF4F5F7);
  static const Color textMid = Color(0xFFA9AEB8);
  static const Color textLow = Color(0xFF6F7580);
  static const Color accent = Color(0xFFFF6B8A);
  static const Color onAccent = Color(0xFF1E0A10);
  static const Color danger = Color(0xFFFF5A52);

  static const double radius = 12;
  static const String font = 'Be Vietnam Pro';

  static const TextStyle label = TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: textLow, letterSpacing: 0.4);
  static const TextStyle body = TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500, color: textHi);
  static const TextStyle small = TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: textMid);
  static const TextStyle tiny = TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: textMid);
  static const TextStyle mono = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w600,
    color: textMid,
    fontFeatures: [FontFeature.tabularFigures()],
  );
  static const TextStyle title = TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: textHi);
}

ThemeData appTheme() {
  final base = ThemeData(
    brightness: Brightness.dark,
    useMaterial3: true,
    fontFamily: Ui.font,
    scaffoldBackgroundColor: Ui.bg,
    colorScheme: const ColorScheme.dark(
      primary: Ui.accent,
      onPrimary: Ui.onAccent,
      secondary: Ui.accent,
      onSecondary: Ui.onAccent,
      surface: Ui.panel,
      onSurface: Ui.textHi,
      error: Ui.danger,
    ),
  );
  return base.copyWith(
    dividerColor: Ui.line,
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    sliderTheme: const SliderThemeData(
      trackHeight: 3,
      activeTrackColor: Ui.textHi,
      inactiveTrackColor: Ui.line,
      thumbColor: Ui.textHi,
      overlayShape: RoundSliderOverlayShape(overlayRadius: 16),
      thumbShape: RoundSliderThumbShape(enabledThumbRadius: 8),
    ),
    inputDecorationTheme: InputDecorationTheme(
      isDense: true,
      filled: true,
      fillColor: Ui.raised,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      hintStyle: const TextStyle(color: Ui.textLow),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(Ui.radius), borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Ui.radius),
        borderSide: const BorderSide(color: Ui.accent, width: 1.2),
      ),
    ),
    iconTheme: const IconThemeData(color: Ui.textMid, size: 22),
    textSelectionTheme: const TextSelectionThemeData(cursorColor: Ui.accent, selectionColor: Color(0x55FF6B8A)),
    snackBarTheme: const SnackBarThemeData(backgroundColor: Ui.raised, contentTextStyle: Ui.body, behavior: SnackBarBehavior.floating),
  );
}
