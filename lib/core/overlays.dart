/// Lớp phủ trên ảnh: chữ, sticker, ảnh dán, khung. Thuần Dart.
///
/// Vị trí là tâm lớp theo tỉ lệ 0..1 của ảnh; kích thước theo điểm ảnh của
/// ảnh gốc để xuất ra đúng như xem trước.
library;

double _d(Object? v, double f) => v is num ? v.toDouble() : f;
int _i(Object? v, int f) => v is num ? v.toInt() : f;

sealed class OverlayItem {
  OverlayItem({required this.id, this.cx = 0.5, this.cy = 0.5, this.rotation = 0, this.opacity = 1});
  String id;
  double cx;
  double cy;

  /// Độ.
  double rotation;
  double opacity;

  String get kind;
  Map<String, dynamic> toJson();

  Map<String, dynamic> base() => {'kind': kind, 'id': id, 'cx': cx, 'cy': cy, 'rotation': rotation, 'opacity': opacity};

  void readBase(Map<String, dynamic> j) {
    cx = _d(j['cx'], 0.5);
    cy = _d(j['cy'], 0.5);
    rotation = _d(j['rotation'], 0);
    opacity = _d(j['opacity'], 1);
  }

  static OverlayItem fromJson(Map<String, dynamic> j) => switch (j['kind']) {
    'sticker' => StickerOverlay.fromJson(j),
    'image' => ImageOverlay.fromJson(j),
    _ => TextOverlay.fromJson(j),
  };

  OverlayItem clone() => OverlayItem.fromJson(toJson());
}

enum TextStylePreset {
  plain('Thường'),
  box('Nền'),
  outline('Viền'),
  shadow('Bóng'),
  neon('Neon'),
  highlight('Đánh dấu');

  const TextStylePreset(this.label);
  final String label;
}

class TextOverlay extends OverlayItem {
  TextOverlay({
    required super.id,
    super.cx,
    super.cy,
    super.rotation,
    super.opacity,
    this.text = 'Nhập chữ',
    this.fontFamily = 'Be Vietnam Pro',
    this.fontWeight = 700,
    this.fontSizePx = 72,
    this.color = 0xFFFFFFFF,
    this.accent = 0xFF1A1A1A,
    this.style = TextStylePreset.plain,
    this.align = 1,
    this.letterSpacing = 0,
  });

  String text;
  String fontFamily;
  int fontWeight;
  double fontSizePx;
  int color;

  /// Màu nền / viền / bóng tuỳ kiểu.
  int accent;
  TextStylePreset style;

  /// 0 trái, 1 giữa, 2 phải.
  int align;
  double letterSpacing;

  @override
  String get kind => 'text';

  @override
  Map<String, dynamic> toJson() => {
    ...base(),
    'text': text,
    'fontFamily': fontFamily,
    'fontWeight': fontWeight,
    'fontSizePx': fontSizePx,
    'color': color,
    'accent': accent,
    'style': style.name,
    'align': align,
    'letterSpacing': letterSpacing,
  };

  static TextOverlay fromJson(Map<String, dynamic> j) => TextOverlay(
    id: j['id'] as String? ?? 'T',
    text: j['text'] as String? ?? '',
    fontFamily: j['fontFamily'] as String? ?? 'Be Vietnam Pro',
    fontWeight: _i(j['fontWeight'], 700),
    fontSizePx: _d(j['fontSizePx'], 72),
    color: _i(j['color'], 0xFFFFFFFF),
    accent: _i(j['accent'], 0xFF1A1A1A),
    style: TextStylePreset.values.firstWhere((s) => s.name == j['style'], orElse: () => TextStylePreset.plain),
    align: _i(j['align'], 1),
    letterSpacing: _d(j['letterSpacing'], 0),
  )..readBase(j);
}

/// Sticker vẽ bằng véc-tơ (id trong thư viện) hoặc emoji.
class StickerOverlay extends OverlayItem {
  StickerOverlay({
    required super.id,
    super.cx,
    super.cy,
    super.rotation,
    super.opacity,
    required this.stickerId,
    this.sizePx = 240,
    this.color = 0xFFFF5A7A,
    this.flipX = false,
  });

  /// `emoji:😀` hoặc id trong `kVectorStickers`.
  String stickerId;
  double sizePx;
  int color;
  bool flipX;

  bool get isEmoji => stickerId.startsWith('emoji:');
  String get emoji => stickerId.substring(6);

  @override
  String get kind => 'sticker';

  @override
  Map<String, dynamic> toJson() => {...base(), 'stickerId': stickerId, 'sizePx': sizePx, 'color': color, 'flipX': flipX};

  static StickerOverlay fromJson(Map<String, dynamic> j) => StickerOverlay(
    id: j['id'] as String? ?? 'S',
    stickerId: j['stickerId'] as String? ?? 'heart',
    sizePx: _d(j['sizePx'], 240),
    color: _i(j['color'], 0xFFFF5A7A),
    flipX: j['flipX'] == true,
  )..readBase(j);
}

/// Ảnh dán (PNG trong suốt, ví dụ ảnh đã tách nền).
class ImageOverlay extends OverlayItem {
  ImageOverlay({
    required super.id,
    super.cx,
    super.cy,
    super.rotation,
    super.opacity,
    required this.path,
    this.widthPx = 400,
    this.aspectRatio = 1,
    this.flipX = false,
  });

  String path;
  double widthPx;
  double aspectRatio;
  bool flipX;

  double get heightPx => widthPx / (aspectRatio <= 0 ? 1 : aspectRatio);

  @override
  String get kind => 'image';

  @override
  Map<String, dynamic> toJson() => {...base(), 'path': path, 'widthPx': widthPx, 'aspectRatio': aspectRatio, 'flipX': flipX};

  static ImageOverlay fromJson(Map<String, dynamic> j) => ImageOverlay(
    id: j['id'] as String? ?? 'I',
    path: j['path'] as String? ?? '',
    widthPx: _d(j['widthPx'], 400),
    aspectRatio: _d(j['aspectRatio'], 1),
    flipX: j['flipX'] == true,
  )..readBase(j);
}

/// Khung ảnh: vẽ sau cùng, phủ lên mép ảnh.
enum FrameStyle {
  none('Không'),
  thinWhite('Viền trắng mảnh'),
  thickWhite('Viền trắng dày'),
  polaroid('Polaroid'),
  black('Viền đen'),
  film('Phim 35mm'),
  rounded('Bo góc'),
  vignetteDark('Tối mép'),
  dateStamp('Mốc ngày');

  const FrameStyle(this.label);
  final String label;
}

/// Thư viện sticker véc-tơ: id → tên.
const Map<String, String> kVectorStickers = {
  'heart': 'Trái tim',
  'star': 'Ngôi sao',
  'sparkle': 'Lấp lánh',
  'flower': 'Hoa',
  'crown': 'Vương miện',
  'bow': 'Nơ',
  'cloud': 'Mây',
  'lightning': 'Tia chớp',
  'sun': 'Mặt trời',
  'moon': 'Trăng',
  'arrow': 'Mũi tên',
  'speech': 'Bong bóng',
  'badge': 'Nhãn',
  'ring': 'Vòng tròn',
  'check': 'Dấu tích',
  'cross': 'Dấu X',
};

const List<String> kEmojiStickers = [
  '😍',
  '🥰',
  '😘',
  '😎',
  '🤩',
  '😂',
  '🥹',
  '😇',
  '🫶',
  '❤️',
  '💖',
  '💕',
  '✨',
  '🌟',
  '🔥',
  '🎉',
  '🌸',
  '🌺',
  '🌈',
  '☀️',
  '🍓',
  '🍑',
  '🧁',
  '🎀',
  '👑',
  '💄',
  '💅',
  '🦋',
  '🐰',
  '🐻',
  '🫧',
  '💫',
];
