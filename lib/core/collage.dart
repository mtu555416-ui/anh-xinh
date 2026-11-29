/// Bố cục ghép ảnh: mỗi mẫu là danh sách ô theo tỉ lệ 0..1 của khung.
library;

class CollageCell {
  const CollageCell(this.left, this.top, this.width, this.height);
  final double left;
  final double top;
  final double width;
  final double height;
}

class CollageLayout {
  const CollageLayout(this.id, this.name, this.cells);
  final String id;
  final String name;
  final List<CollageCell> cells;
  int get count => cells.length;
}

List<CollageCell> _grid(int cols, int rows) => [
  for (var r = 0; r < rows; r++)
    for (var c = 0; c < cols; c++) CollageCell(c / cols, r / rows, 1 / cols, 1 / rows),
];

final List<CollageLayout> kCollageLayouts = [
  CollageLayout('2h', '2 ngang', _grid(2, 1)),
  CollageLayout('2v', '2 dọc', _grid(1, 2)),
  const CollageLayout('2big', '1 lớn + 1 nhỏ', [CollageCell(0, 0, 1, 0.66), CollageCell(0, 0.66, 1, 0.34)]),
  CollageLayout('3h', '3 ngang', _grid(3, 1)),
  CollageLayout('3v', '3 dọc', _grid(1, 3)),
  const CollageLayout('3L', '1 trái + 2 phải', [CollageCell(0, 0, 0.5, 1), CollageCell(0.5, 0, 0.5, 0.5), CollageCell(0.5, 0.5, 0.5, 0.5)]),
  const CollageLayout('3T', '1 trên + 2 dưới', [CollageCell(0, 0, 1, 0.5), CollageCell(0, 0.5, 0.5, 0.5), CollageCell(0.5, 0.5, 0.5, 0.5)]),
  CollageLayout('4', '4 ô', _grid(2, 2)),
  const CollageLayout('4L', '1 lớn + 3 nhỏ', [
    CollageCell(0, 0, 0.66, 1),
    CollageCell(0.66, 0, 0.34, 0.333),
    CollageCell(0.66, 0.333, 0.34, 0.334),
    CollageCell(0.66, 0.667, 0.34, 0.333),
  ]),
  CollageLayout('6', '6 ô', _grid(2, 3)),
  CollageLayout('9', '9 ô', _grid(3, 3)),
];

/// Các mẫu có đúng [n] ô, hoặc gần nhất nếu không có.
List<CollageLayout> layoutsFor(int n) {
  final exact = kCollageLayouts.where((l) => l.count == n).toList();
  if (exact.isNotEmpty) return exact;
  return kCollageLayouts.where((l) => l.count >= n).toList();
}

/// Tỉ lệ khung của bản ghép.
enum CollageRatio {
  square('1:1', 1),
  portrait('3:4', 3 / 4),
  story('9:16', 9 / 16),
  landscape('4:3', 4 / 3);

  const CollageRatio(this.label, this.value);
  final String label;
  final double value;
}
