/// Hình học khuôn mặt, không phụ thuộc Flutter hay ML Kit.
///
/// `FaceGeometry` được dựng từ các đường viền ML Kit trả về (hoặc từ bất kỳ
/// bộ nhận diện nào cho cùng loại điểm), rồi các thuật toán tạo hình và trang
/// điểm chỉ làm việc trên lớp này.
library;

import 'dart:math' as math;

class Pt {
  const Pt(this.x, this.y);
  final double x;
  final double y;

  Pt operator +(Pt o) => Pt(x + o.x, y + o.y);
  Pt operator -(Pt o) => Pt(x - o.x, y - o.y);
  Pt operator *(double k) => Pt(x * k, y * k);
  double get length => math.sqrt(x * x + y * y);
  double distanceTo(Pt o) => (this - o).length;
  Pt lerp(Pt o, double t) => Pt(x + (o.x - x) * t, y + (o.y - y) * t);

  Map<String, double> toJson() => {'x': x, 'y': y};
  static Pt fromJson(Object? j) => j is Map ? Pt((j['x'] as num).toDouble(), (j['y'] as num).toDouble()) : const Pt(0, 0);

  @override
  String toString() => 'Pt(${x.toStringAsFixed(1)}, ${y.toStringAsFixed(1)})';
}

Pt centroid(List<Pt> pts) {
  if (pts.isEmpty) return const Pt(0, 0);
  var sx = 0.0, sy = 0.0;
  for (final p in pts) {
    sx += p.x;
    sy += p.y;
  }
  return Pt(sx / pts.length, sy / pts.length);
}

/// Hộp bao của một tập điểm: [left, top, right, bottom].
List<double> boundsOf(List<Pt> pts) {
  var l = double.infinity, t = double.infinity, r = -double.infinity, b = -double.infinity;
  for (final p in pts) {
    if (p.x < l) l = p.x;
    if (p.y < t) t = p.y;
    if (p.x > r) r = p.x;
    if (p.y > b) b = p.y;
  }
  return [l, t, r, b];
}

/// Tên các đường viền (cùng tập với ML Kit FaceContourType).
enum Contour {
  face,
  leftEyebrowTop,
  leftEyebrowBottom,
  rightEyebrowTop,
  rightEyebrowBottom,
  leftEye,
  rightEye,
  upperLipTop,
  upperLipBottom,
  lowerLipTop,
  lowerLipBottom,
  noseBridge,
  noseBottom,
  leftCheek,
  rightCheek,
}

/// Một khuôn mặt với toạ độ điểm ảnh của ảnh gốc.
///
/// "Trái/phải" trong lớp này là **trái/phải trên ảnh** (x nhỏ là trái), không
/// phải trái/phải của người trong ảnh. Khi dựng từ ML Kit, hai mắt được sắp
/// lại theo toạ độ x để không phụ thuộc quy ước của thư viện.
class FaceGeometry {
  FaceGeometry({required this.contours, required this.box, this.rollDegrees = 0}) {
    _derive();
  }

  final Map<Contour, List<Pt>> contours;

  /// [left, top, right, bottom] của hộp mặt.
  final List<double> box;
  final double rollDegrees;

  late final Pt leftEye;
  late final Pt rightEye;
  late final double eyeWidth;
  late final Pt eyeMid;
  late final Pt noseTip;
  late final Pt noseTop;
  late final Pt mouthCenter;
  late final Pt mouthLeft;
  late final Pt mouthRight;
  late final double mouthWidth;
  late final Pt chin;
  late final Pt foreheadTop;
  late final Pt faceCenter;
  late final double faceWidth;
  late final double faceHeight;
  late final Pt leftCheek;
  late final Pt rightCheek;

  List<Pt> get oval => contours[Contour.face] ?? const [];

  List<Pt> _c(Contour c) => contours[c] ?? const [];

  void _derive() {
    final eyes = [_c(Contour.leftEye), _c(Contour.rightEye)].where((e) => e.isNotEmpty).map(centroid).toList();
    if (eyes.length == 2) {
      eyes.sort((a, b) => a.x.compareTo(b.x));
      leftEye = eyes[0];
      rightEye = eyes[1];
    } else {
      // Thiếu viền mắt: ước lượng từ hộp mặt.
      final w = box[2] - box[0];
      leftEye = Pt(box[0] + w * 0.32, box[1] + (box[3] - box[1]) * 0.38);
      rightEye = Pt(box[0] + w * 0.68, leftEye.y);
    }
    eyeMid = leftEye.lerp(rightEye, 0.5);
    final eyeBounds = [_c(Contour.leftEye), _c(Contour.rightEye)].where((e) => e.isNotEmpty).map(boundsOf).toList();
    eyeWidth = eyeBounds.isEmpty
        ? (rightEye.x - leftEye.x) * 0.45
        : eyeBounds.map((b) => b[2] - b[0]).reduce((a, b) => a + b) / eyeBounds.length;

    final ovalPts = oval;
    if (ovalPts.isNotEmpty) {
      chin = ovalPts.reduce((a, b) => a.y > b.y ? a : b);
      foreheadTop = ovalPts.reduce((a, b) => a.y < b.y ? a : b);
      final b = boundsOf(ovalPts);
      faceWidth = b[2] - b[0];
      faceHeight = b[3] - b[1];
    } else {
      chin = Pt((box[0] + box[2]) / 2, box[3]);
      foreheadTop = Pt((box[0] + box[2]) / 2, box[1]);
      faceWidth = box[2] - box[0];
      faceHeight = box[3] - box[1];
    }
    faceCenter = Pt(eyeMid.x, (eyeMid.y + chin.y) / 2);

    final nb = _c(Contour.noseBottom);
    final nbr = _c(Contour.noseBridge);
    noseTip = nb.isNotEmpty ? centroid(nb) : eyeMid.lerp(chin, 0.45);
    noseTop = nbr.isNotEmpty ? nbr.first : eyeMid;

    final lipTop = _c(Contour.upperLipTop);
    final lipBottom = _c(Contour.lowerLipBottom);
    final lips = [...lipTop, ...lipBottom];
    if (lips.isNotEmpty) {
      final b = boundsOf(lips);
      mouthLeft = Pt(b[0], (b[1] + b[3]) / 2);
      mouthRight = Pt(b[2], (b[1] + b[3]) / 2);
      mouthCenter = Pt((b[0] + b[2]) / 2, (b[1] + b[3]) / 2);
      mouthWidth = b[2] - b[0];
    } else {
      mouthCenter = eyeMid.lerp(chin, 0.72);
      mouthWidth = faceWidth * 0.38;
      mouthLeft = Pt(mouthCenter.x - mouthWidth / 2, mouthCenter.y);
      mouthRight = Pt(mouthCenter.x + mouthWidth / 2, mouthCenter.y);
    }

    final cheeks = [_c(Contour.leftCheek), _c(Contour.rightCheek)].where((e) => e.isNotEmpty).map((e) => e.first).toList();
    if (cheeks.length == 2) {
      cheeks.sort((a, b) => a.x.compareTo(b.x));
      leftCheek = cheeks[0];
      rightCheek = cheeks[1];
    } else {
      leftCheek = Pt(leftEye.x - eyeWidth * 0.1, noseTip.y);
      rightCheek = Pt(rightEye.x + eyeWidth * 0.1, noseTip.y);
    }
  }

  /// Mép trái và phải của khuôn mặt tại hàng [y] (nội suy trên đường viền).
  /// Trả `null` nếu y nằm ngoài mặt.
  (double, double)? ovalEdgesAt(double y) {
    final pts = oval;
    if (pts.length < 3) return null;
    var left = double.infinity, right = -double.infinity;
    for (var i = 0; i < pts.length; i++) {
      final a = pts[i], b = pts[(i + 1) % pts.length];
      if ((y >= a.y && y <= b.y) || (y >= b.y && y <= a.y)) {
        if ((b.y - a.y).abs() < 1e-6) continue;
        final t = (y - a.y) / (b.y - a.y);
        final x = a.x + (b.x - a.x) * t;
        if (x < left) left = x;
        if (x > right) right = x;
      }
    }
    if (left == double.infinity) return null;
    return (left, right);
  }

  /// Đa giác hai mắt, lông mày, môi — để vẽ trang điểm.
  List<Pt> eyePolygon({required bool left}) {
    final l = _c(Contour.leftEye), r = _c(Contour.rightEye);
    if (l.isEmpty || r.isEmpty) return const [];
    return centroid(l).x < centroid(r).x ? (left ? l : r) : (left ? r : l);
  }

  List<Pt> browPolygon({required bool left}) {
    List<Pt> make(List<Pt> top, List<Pt> bottom) => [...top, ...bottom.reversed];
    final a = make(_c(Contour.leftEyebrowTop), _c(Contour.leftEyebrowBottom));
    final b = make(_c(Contour.rightEyebrowTop), _c(Contour.rightEyebrowBottom));
    if (a.isEmpty || b.isEmpty) return const [];
    return centroid(a).x < centroid(b).x ? (left ? a : b) : (left ? b : a);
  }

  /// Đa giác môi trên: viền ngoài trên + viền trong trên (đảo chiều).
  List<Pt> upperLipPolygon() => [..._c(Contour.upperLipTop), ..._c(Contour.upperLipBottom).reversed];
  List<Pt> lowerLipPolygon() => [..._c(Contour.lowerLipTop), ..._c(Contour.lowerLipBottom).reversed];

  /// Khoảng trong miệng (răng): giữa viền trong môi trên và viền trong môi dưới.
  List<Pt> mouthInnerPolygon() => [..._c(Contour.upperLipBottom), ..._c(Contour.lowerLipTop).reversed];

  /// Co giãn và dịch toàn bộ điểm (khi ảnh được thu nhỏ để xem trước).
  FaceGeometry transformed(double scale, {double dx = 0, double dy = 0}) {
    Pt t(Pt p) => Pt(p.x * scale + dx, p.y * scale + dy);
    return FaceGeometry(
      contours: {
        for (final e in contours.entries) e.key: [for (final p in e.value) t(p)],
      },
      box: [box[0] * scale + dx, box[1] * scale + dy, box[2] * scale + dx, box[3] * scale + dy],
      rollDegrees: rollDegrees,
    );
  }

  Map<String, dynamic> toJson() => {
    'box': box,
    'roll': rollDegrees,
    'contours': {
      for (final e in contours.entries)
        e.key.name: [
          for (final p in e.value) [p.x, p.y],
        ],
    },
  };

  static FaceGeometry fromJson(Map<String, dynamic> j) {
    final raw = (j['contours'] as Map?)?.cast<String, dynamic>() ?? const {};
    final contours = <Contour, List<Pt>>{};
    for (final c in Contour.values) {
      final pts = raw[c.name];
      if (pts is List) {
        contours[c] = [for (final p in pts) Pt(((p as List)[0] as num).toDouble(), (p[1] as num).toDouble())];
      }
    }
    final box = (j['box'] as List).map((v) => (v as num).toDouble()).toList();
    return FaceGeometry(contours: contours, box: box, rollDegrees: (j['roll'] as num?)?.toDouble() ?? 0);
  }

  /// Khuôn mặt giả lập cân đối, để kiểm thử và xem trước khi chưa có ảnh.
  static FaceGeometry synthetic({double cx = 500, double cy = 600, double width = 360}) {
    final h = width * 1.35;
    final oval = <Pt>[];
    for (var i = 0; i < 36; i++) {
      final a = -math.pi / 2 + i * 2 * math.pi / 36;
      // Hơi thon về cằm.
      final narrow = 1 - 0.18 * math.max(0, math.sin(a));
      oval.add(Pt(cx + math.cos(a) * width / 2 * narrow, cy + math.sin(a) * h / 2));
    }
    List<Pt> eye(double ex, double ey) => [
      for (var i = 0; i < 16; i++)
        Pt(ex + math.cos(i * 2 * math.pi / 16) * width * 0.09, ey + math.sin(i * 2 * math.pi / 16) * width * 0.045),
    ];
    final ey = cy - h * 0.12;
    final lipY = cy + h * 0.25;
    List<Pt> arc(double y0, double amp, int n, double w) => [
      for (var i = 0; i < n; i++) Pt(cx - w / 2 + w * i / (n - 1), y0 - amp * math.sin(math.pi * i / (n - 1))),
    ];
    final mw = width * 0.4;
    return FaceGeometry(
      box: [cx - width / 2, cy - h / 2, cx + width / 2, cy + h / 2],
      contours: {
        Contour.face: oval,
        Contour.leftEye: eye(cx - width * 0.2, ey),
        Contour.rightEye: eye(cx + width * 0.2, ey),
        Contour.leftEyebrowTop: arc(ey - width * 0.13, width * 0.03, 5, width * 0.26).map((p) => Pt(p.x - width * 0.2, p.y)).toList(),
        Contour.leftEyebrowBottom: arc(ey - width * 0.1, width * 0.03, 5, width * 0.26).map((p) => Pt(p.x - width * 0.2, p.y)).toList(),
        Contour.rightEyebrowTop: arc(ey - width * 0.13, width * 0.03, 5, width * 0.26).map((p) => Pt(p.x + width * 0.2, p.y)).toList(),
        Contour.rightEyebrowBottom: arc(ey - width * 0.1, width * 0.03, 5, width * 0.26).map((p) => Pt(p.x + width * 0.2, p.y)).toList(),
        Contour.noseBridge: [Pt(cx, ey + width * 0.02), Pt(cx, cy + h * 0.06)],
        Contour.noseBottom: [Pt(cx - width * 0.08, cy + h * 0.08), Pt(cx, cy + h * 0.1), Pt(cx + width * 0.08, cy + h * 0.08)],
        Contour.upperLipTop: arc(lipY - width * 0.02, width * 0.03, 11, mw),
        Contour.upperLipBottom: arc(lipY, 0, 9, mw * 0.9),
        Contour.lowerLipTop: arc(lipY + width * 0.005, 0, 9, mw * 0.9),
        Contour.lowerLipBottom: arc(lipY + width * 0.02, -width * 0.05, 9, mw),
        Contour.leftCheek: [Pt(cx - width * 0.3, cy + h * 0.05)],
        Contour.rightCheek: [Pt(cx + width * 0.3, cy + h * 0.05)],
      },
    );
  }
}
