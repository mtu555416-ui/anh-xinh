/// Hệ thiết kế XiTu: tối, ấm, tiết chế.
///
/// - Nền than chì ấm (không xanh), ba bậc sáng rất gần nhau để bảng công cụ
///   không "nổi khối" cạnh ảnh.
/// - Một màu nhấn duy nhất: vàng champagne — chỉ dùng cho trạng thái đang
///   chọn, núm thanh trượt và nút chính. Không dùng làm nền lớn.
/// - Chữ: Be Vietnam Pro mảnh (300–500) cho giao diện; Playfair Display cho
///   tên app và tiêu đề màn hình. Nhãn nhỏ viết hoa, giãn chữ.
/// - Đường kẻ mảnh 1 px thay cho khối nền; bo góc vừa phải.
library;

import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';

abstract final class Ui {
  // Nền
  static const Color bg = Color(0xFF0C0B0A);
  static const Color panel = Color(0xFF121110);
  static const Color raised = Color(0xFF1C1A18);
  static const Color line = Color(0xFF2A2724);
  static const Color lineSoft = Color(0xFF1F1D1A);

  // Chữ
  static const Color textHi = Color(0xFFF3EFE8);
  static const Color textMid = Color(0xFFA39C92);
  static const Color textLow = Color(0xFF6B655C);

  // Nhấn
  static const Color accent = Color(0xFFD9B36A); // champagne
  static const Color accentSoft = Color(0xFF8C7446);
  static const Color onAccent = Color(0xFF1A1407);
  static const Color danger = Color(0xFFE2655C);

  static const double radius = 14;
  static const double radiusSm = 10;
  static const String font = 'Be Vietnam Pro';
  static const String serif = 'Playfair Display';

  /// Nhãn nhỏ viết hoa (tên mục, tên nhóm).
  static const TextStyle label = TextStyle(fontSize: 10.5, fontWeight: FontWeight.w500, color: textLow, letterSpacing: 1.4);
  static const TextStyle body = TextStyle(fontSize: 13.5, fontWeight: FontWeight.w400, color: textHi, height: 1.35);
  static const TextStyle small = TextStyle(fontSize: 12, fontWeight: FontWeight.w400, color: textMid, height: 1.35);
  static const TextStyle tiny = TextStyle(fontSize: 10.5, fontWeight: FontWeight.w500, color: textMid);
  static const TextStyle mono = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w500,
    color: textMid,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  /// Tiêu đề màn hình: serif, không đậm.
  static const TextStyle title = TextStyle(fontFamily: serif, fontSize: 19, fontWeight: FontWeight.w500, color: textHi, letterSpacing: 0.2);
  static const TextStyle display = TextStyle(fontFamily: serif, fontSize: 44, fontWeight: FontWeight.w500, color: textHi, letterSpacing: -0.5, height: 1.05);

  static const Duration fast = Duration(milliseconds: 160);
  static const Curve ease = Curves.easeOutCubic;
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
      outline: Ui.line,
    ),
  );
  return base.copyWith(
    dividerColor: Ui.line,
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    hoverColor: Colors.transparent,
    textTheme: base.textTheme.apply(bodyColor: Ui.textHi, displayColor: Ui.textHi),
    sliderTheme: const SliderThemeData(
      trackHeight: 2,
      activeTrackColor: Ui.textHi,
      inactiveTrackColor: Ui.line,
      secondaryActiveTrackColor: Ui.line,
      thumbColor: Ui.accent,
      overlayColor: Color(0x22D9B36A),
      overlayShape: RoundSliderOverlayShape(overlayRadius: 14),
      thumbShape: RoundSliderThumbShape(enabledThumbRadius: 6.5, elevation: 0, pressedElevation: 0),
      trackShape: RoundedRectSliderTrackShape(),
    ),
    inputDecorationTheme: InputDecorationTheme(
      isDense: true,
      filled: true,
      fillColor: Ui.raised,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      hintStyle: const TextStyle(color: Ui.textLow, fontWeight: FontWeight.w400),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(Ui.radiusSm), borderSide: const BorderSide(color: Ui.line)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(Ui.radiusSm), borderSide: const BorderSide(color: Ui.line)),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Ui.radiusSm),
        borderSide: const BorderSide(color: Ui.accent, width: 1),
      ),
    ),
    iconTheme: const IconThemeData(color: Ui.textMid, size: 22),
    iconButtonTheme: IconButtonThemeData(
      style: ButtonStyle(
        foregroundColor: const WidgetStatePropertyAll(Ui.textHi),
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        iconSize: const WidgetStatePropertyAll(22),
        padding: const WidgetStatePropertyAll(EdgeInsets.all(10)),
        shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
      ),
    ),
    textSelectionTheme: const TextSelectionThemeData(cursorColor: Ui.accent, selectionColor: Color(0x44D9B36A), selectionHandleColor: Ui.accent),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: Ui.raised,
      contentTextStyle: Ui.body,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Ui.radiusSm), side: const BorderSide(color: Ui.line)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(backgroundColor: Ui.panel, surfaceTintColor: Colors.transparent),
    dialogTheme: const DialogThemeData(backgroundColor: Ui.panel, surfaceTintColor: Colors.transparent),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: Ui.accent, strokeWidth: 2),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      },
    ),
  );
}
