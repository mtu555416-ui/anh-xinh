/// Công thức chỉnh ảnh không phá huỷ: mọi tham số của ảnh đang sửa.
///
/// Toàn bộ là số thuần Dart, có đọc/ghi JSON, để hoàn tác và lưu dự án đơn giản.
library;

double _d(Object? v, double fallback) => v is num ? v.toDouble() : fallback;
int _i(Object? v, int fallback) => v is num ? v.toInt() : fallback;

/// Điều chỉnh màu cơ bản. Mọi giá trị trong −100..100, 0 là không đổi.
class Adjustments {
  double exposure = 0;
  double brightness = 0;
  double contrast = 0;
  double saturation = 0;
  double vibrance = 0;
  double temperature = 0;
  double tint = 0;
  double highlights = 0;
  double shadows = 0;
  double whites = 0;
  double blacks = 0;
  double sharpen = 0;
  double clarity = 0;
  double fade = 0;
  double grain = 0;
  double vignette = 0;
  double dehaze = 0;

  /// 8 dải màu (đỏ, cam, vàng, lục, lam ngọc, lam, tím, hồng), mỗi dải có
  /// (sắc độ, độ rực, độ sáng) −100..100.
  final List<double> hsl = List<double>.filled(24, 0);

  /// Đường cong: 4 kênh (tổng, R, G, B), mỗi kênh là danh sách điểm (x, y) 0..1.
  final List<List<CurvePoint>> curves = [
    for (var c = 0; c < 4; c++) [const CurvePoint(0, 0), const CurvePoint(1, 1)],
  ];

  /// Màu tách tông: sắc độ 0..360 và cường độ 0..100 cho vùng tối và sáng.
  double splitShadowHue = 220;
  double splitShadowAmount = 0;
  double splitHighlightHue = 40;
  double splitHighlightAmount = 0;

  bool get isIdentity =>
      exposure == 0 &&
      brightness == 0 &&
      contrast == 0 &&
      saturation == 0 &&
      vibrance == 0 &&
      temperature == 0 &&
      tint == 0 &&
      highlights == 0 &&
      shadows == 0 &&
      whites == 0 &&
      blacks == 0 &&
      sharpen == 0 &&
      clarity == 0 &&
      fade == 0 &&
      grain == 0 &&
      vignette == 0 &&
      dehaze == 0 &&
      splitShadowAmount == 0 &&
      splitHighlightAmount == 0 &&
      hsl.every((v) => v == 0) &&
      curves.every(isCurveIdentity);

  static bool isCurveIdentity(List<CurvePoint> c) => c.length == 2 && c[0].x == 0 && c[0].y == 0 && c[1].x == 1 && c[1].y == 1;

  Map<String, dynamic> toJson() => {
    'exposure': exposure,
    'brightness': brightness,
    'contrast': contrast,
    'saturation': saturation,
    'vibrance': vibrance,
    'temperature': temperature,
    'tint': tint,
    'highlights': highlights,
    'shadows': shadows,
    'whites': whites,
    'blacks': blacks,
    'sharpen': sharpen,
    'clarity': clarity,
    'fade': fade,
    'grain': grain,
    'vignette': vignette,
    'dehaze': dehaze,
    'hsl': hsl,
    'curves': [
      for (final c in curves)
        [
          for (final p in c) [p.x, p.y],
        ],
    ],
    'split': [splitShadowHue, splitShadowAmount, splitHighlightHue, splitHighlightAmount],
  };

  static Adjustments fromJson(Map<String, dynamic> j) {
    final a = Adjustments()
      ..exposure = _d(j['exposure'], 0)
      ..brightness = _d(j['brightness'], 0)
      ..contrast = _d(j['contrast'], 0)
      ..saturation = _d(j['saturation'], 0)
      ..vibrance = _d(j['vibrance'], 0)
      ..temperature = _d(j['temperature'], 0)
      ..tint = _d(j['tint'], 0)
      ..highlights = _d(j['highlights'], 0)
      ..shadows = _d(j['shadows'], 0)
      ..whites = _d(j['whites'], 0)
      ..blacks = _d(j['blacks'], 0)
      ..sharpen = _d(j['sharpen'], 0)
      ..clarity = _d(j['clarity'], 0)
      ..fade = _d(j['fade'], 0)
      ..grain = _d(j['grain'], 0)
      ..vignette = _d(j['vignette'], 0)
      ..dehaze = _d(j['dehaze'], 0);
    final hsl = j['hsl'];
    if (hsl is List && hsl.length == 24) {
      for (var i = 0; i < 24; i++) {
        a.hsl[i] = _d(hsl[i], 0);
      }
    }
    final curves = j['curves'];
    if (curves is List && curves.length == 4) {
      for (var c = 0; c < 4; c++) {
        final pts = curves[c];
        if (pts is List && pts.length >= 2) {
          a.curves[c] = [for (final p in pts) CurvePoint(_d((p as List)[0], 0), _d(p[1], 0))];
        }
      }
    }
    final split = j['split'];
    if (split is List && split.length == 4) {
      a.splitShadowHue = _d(split[0], 220);
      a.splitShadowAmount = _d(split[1], 0);
      a.splitHighlightHue = _d(split[2], 40);
      a.splitHighlightAmount = _d(split[3], 0);
    }
    return a;
  }

  Adjustments clone() => Adjustments.fromJson(toJson());
}

class CurvePoint {
  const CurvePoint(this.x, this.y);
  final double x;
  final double y;
}

/// Tham số làm đẹp. 0..100, 0 là không đổi (trừ các giá trị có dấu).
class Beauty {
  double smooth = 0;
  double whiten = 0;
  double teethWhiten = 0;
  double eyeBright = 0;
  double darkCircles = 0;
  double blemish = 0;

  // Tạo hình (−100..100 cho các tham số có hai chiều).
  double faceSlim = 0;
  double chinLength = 0;
  double chinWidth = 0;
  double jaw = 0;
  double forehead = 0;
  double headSize = 0;
  double eyeSize = 0;
  double eyeDistance = 0;
  double eyeTilt = 0;
  double noseWidth = 0;
  double noseLength = 0;
  double noseBridge = 0;
  double mouthSize = 0;
  double lipThickness = 0;
  double smile = 0;
  double cheekbone = 0;

  bool get needsWarp =>
      faceSlim != 0 ||
      chinLength != 0 ||
      chinWidth != 0 ||
      jaw != 0 ||
      forehead != 0 ||
      headSize != 0 ||
      eyeSize != 0 ||
      eyeDistance != 0 ||
      eyeTilt != 0 ||
      noseWidth != 0 ||
      noseLength != 0 ||
      noseBridge != 0 ||
      mouthSize != 0 ||
      lipThickness != 0 ||
      smile != 0 ||
      cheekbone != 0;

  bool get needsFaceMask => teethWhiten != 0 || eyeBright != 0 || darkCircles != 0;

  bool get isIdentity => smooth == 0 && whiten == 0 && blemish == 0 && !needsWarp && !needsFaceMask;

  Map<String, dynamic> toJson() => {
    'smooth': smooth,
    'whiten': whiten,
    'teethWhiten': teethWhiten,
    'eyeBright': eyeBright,
    'darkCircles': darkCircles,
    'blemish': blemish,
    'faceSlim': faceSlim,
    'chinLength': chinLength,
    'chinWidth': chinWidth,
    'jaw': jaw,
    'forehead': forehead,
    'headSize': headSize,
    'eyeSize': eyeSize,
    'eyeDistance': eyeDistance,
    'eyeTilt': eyeTilt,
    'noseWidth': noseWidth,
    'noseLength': noseLength,
    'noseBridge': noseBridge,
    'mouthSize': mouthSize,
    'lipThickness': lipThickness,
    'smile': smile,
    'cheekbone': cheekbone,
  };

  static Beauty fromJson(Map<String, dynamic> j) => Beauty()
    ..smooth = _d(j['smooth'], 0)
    ..whiten = _d(j['whiten'], 0)
    ..teethWhiten = _d(j['teethWhiten'], 0)
    ..eyeBright = _d(j['eyeBright'], 0)
    ..darkCircles = _d(j['darkCircles'], 0)
    ..blemish = _d(j['blemish'], 0)
    ..faceSlim = _d(j['faceSlim'], 0)
    ..chinLength = _d(j['chinLength'], 0)
    ..chinWidth = _d(j['chinWidth'], 0)
    ..jaw = _d(j['jaw'], 0)
    ..forehead = _d(j['forehead'], 0)
    ..headSize = _d(j['headSize'], 0)
    ..eyeSize = _d(j['eyeSize'], 0)
    ..eyeDistance = _d(j['eyeDistance'], 0)
    ..eyeTilt = _d(j['eyeTilt'], 0)
    ..noseWidth = _d(j['noseWidth'], 0)
    ..noseLength = _d(j['noseLength'], 0)
    ..noseBridge = _d(j['noseBridge'], 0)
    ..mouthSize = _d(j['mouthSize'], 0)
    ..lipThickness = _d(j['lipThickness'], 0)
    ..smile = _d(j['smile'], 0)
    ..cheekbone = _d(j['cheekbone'], 0);

  Beauty clone() => Beauty.fromJson(toJson());
}

/// Trang điểm. Màu là ARGB; cường độ 0..100.
class Makeup {
  int lipColor = 0xFFC2392B;
  double lipAmount = 0;
  int lipStyle = 0; // 0 lì, 1 bóng, 2 nhoè (ombré)

  int blushColor = 0xFFE88A8A;
  double blushAmount = 0;

  int eyeshadowColor = 0xFFB07A5A;
  double eyeshadowAmount = 0;

  int eyelinerColor = 0xFF1A1414;
  double eyelinerAmount = 0;

  int browColor = 0xFF4A3327;
  double browAmount = 0;

  double contourAmount = 0;
  double highlightAmount = 0;

  int lashAmount = 0;

  bool get isIdentity =>
      lipAmount == 0 &&
      blushAmount == 0 &&
      eyeshadowAmount == 0 &&
      eyelinerAmount == 0 &&
      browAmount == 0 &&
      contourAmount == 0 &&
      highlightAmount == 0;

  Map<String, dynamic> toJson() => {
    'lipColor': lipColor,
    'lipAmount': lipAmount,
    'lipStyle': lipStyle,
    'blushColor': blushColor,
    'blushAmount': blushAmount,
    'eyeshadowColor': eyeshadowColor,
    'eyeshadowAmount': eyeshadowAmount,
    'eyelinerColor': eyelinerColor,
    'eyelinerAmount': eyelinerAmount,
    'browColor': browColor,
    'browAmount': browAmount,
    'contourAmount': contourAmount,
    'highlightAmount': highlightAmount,
  };

  static Makeup fromJson(Map<String, dynamic> j) => Makeup()
    ..lipColor = _i(j['lipColor'], 0xFFC2392B)
    ..lipAmount = _d(j['lipAmount'], 0)
    ..lipStyle = _i(j['lipStyle'], 0)
    ..blushColor = _i(j['blushColor'], 0xFFE88A8A)
    ..blushAmount = _d(j['blushAmount'], 0)
    ..eyeshadowColor = _i(j['eyeshadowColor'], 0xFFB07A5A)
    ..eyeshadowAmount = _d(j['eyeshadowAmount'], 0)
    ..eyelinerColor = _i(j['eyelinerColor'], 0xFF1A1414)
    ..eyelinerAmount = _d(j['eyelinerAmount'], 0)
    ..browColor = _i(j['browColor'], 0xFF4A3327)
    ..browAmount = _d(j['browAmount'], 0)
    ..contourAmount = _d(j['contourAmount'], 0)
    ..highlightAmount = _d(j['highlightAmount'], 0);

  Makeup clone() => Makeup.fromJson(toJson());
}

/// Filter đang chọn và cường độ.
class FilterChoice {
  String id = 'none';
  double strength = 100;

  bool get isIdentity => id == 'none' || strength == 0;

  Map<String, dynamic> toJson() => {'id': id, 'strength': strength};
  static FilterChoice fromJson(Map<String, dynamic> j) => FilterChoice()
    ..id = j['id'] as String? ?? 'none'
    ..strength = _d(j['strength'], 100);
}

/// Toàn bộ công thức cho một ảnh.
class EditRecipe {
  Adjustments adjust = Adjustments();
  FilterChoice filter = FilterChoice();
  Beauty beauty = Beauty();
  Makeup makeup = Makeup();

  Map<String, dynamic> toJson() => {
    'adjust': adjust.toJson(),
    'filter': filter.toJson(),
    'beauty': beauty.toJson(),
    'makeup': makeup.toJson(),
  };

  static EditRecipe fromJson(Map<String, dynamic> j) => EditRecipe()
    ..adjust = Adjustments.fromJson((j['adjust'] as Map?)?.cast<String, dynamic>() ?? const {})
    ..filter = FilterChoice.fromJson((j['filter'] as Map?)?.cast<String, dynamic>() ?? const {})
    ..beauty = Beauty.fromJson((j['beauty'] as Map?)?.cast<String, dynamic>() ?? const {})
    ..makeup = Makeup.fromJson((j['makeup'] as Map?)?.cast<String, dynamic>() ?? const {});

  EditRecipe clone() => EditRecipe.fromJson(toJson());
}
