#!/usr/bin/env python3
"""Tạo fixture khuôn mặt cho bộ kiểm thử dựng hình (không dùng trong app).

Chạy MediaPipe Face Mesh trên ảnh và xuất đường viền theo đúng cấu trúc ML Kit
mà `FaceGeometry.fromJson` đọc, để `flutter test` dựng được giai đoạn tạo hình
và trang điểm trên máy tính (không có ML Kit).

    python3 tool/fixtures/make_face_fixtures.py <ảnh.jpg> <tên> [max_side=1024]
Ghi test/fixtures/<tên>.jpg và test/fixtures/<tên>.faces.json
"""
import json, sys
from pathlib import Path

import cv2
import numpy as np
from ai_edge_litert.interpreter import Interpreter

# Mô hình Face Mesh của MediaPipe (tag v0.8.9 của kho google-ai-edge/mediapipe,
# mediapipe/modules/face_landmark/face_landmark.tflite). Không đi kèm kho này.
MODEL = Path(__file__).with_name('face_landmark.tflite')

OVAL = [10,338,297,332,284,251,389,356,454,323,361,288,397,365,379,378,400,377,152,148,176,149,150,136,172,58,132,93,234,127,162,21,54,103,67,109]
EYE_A = [33,7,163,144,145,153,154,155,133,173,157,158,159,160,161,246]
EYE_B = [362,382,381,380,374,373,390,249,263,466,388,387,386,385,384,398]
BROW_A_TOP = [70,63,105,66,107]
BROW_A_BOT = [46,53,52,65,55]
BROW_B_TOP = [336,296,334,293,300]
BROW_B_BOT = [285,295,282,283,276]
UP_TOP = [61,185,40,39,37,0,267,269,270,409,291]
UP_BOT = [78,191,80,81,82,13,312,311,310,415,308]
LO_TOP = [78,95,88,178,87,14,317,402,318,324,308]
LO_BOT = [61,146,91,181,84,17,314,405,321,375,291]
NOSE_BRIDGE = [6, 4]
NOSE_BOTTOM = [98, 2, 327]
CHEEK_A = [50]
CHEEK_B = [280]


def run_mesh(interp, crop_bgr):
    """Chạy face_landmark.tflite trên một ô vuông; trả 468 điểm theo px của ô."""
    inp = interp.get_input_details()[0]
    x = cv2.cvtColor(cv2.resize(crop_bgr, (192, 192), interpolation=cv2.INTER_AREA), cv2.COLOR_BGR2RGB).astype(np.float32) / 255.0
    interp.set_tensor(inp['index'], x[None])
    interp.invoke()
    outs = {o['name']: interp.get_tensor(o['index']) for o in interp.get_output_details()}
    mesh = [v for v in outs.values() if v.size == 1404][0].reshape(468, 3)
    score = float([v for v in outs.values() if v.size == 1][0].ravel()[0])
    k = crop_bgr.shape[1] / 192.0
    return mesh[:, :2] * k, score


def detect_landmarks(img):
    """Face Mesh trên vài ô khởi đầu, lặp thu ô quanh điểm mặt (cách MediaPipe
    theo dõi giữa các khung); giữ ô có điểm tin cậy cao nhất. Đủ tốt cho ảnh
    chân dung có một mặt chiếm phần lớn khung."""
    interp = Interpreter(model_path=str(MODEL))
    interp.allocate_tensors()
    h, w = img.shape[:2]
    m = min(w, h)
    starts = [(w / 2, h / 2, m), (w / 2, h * 0.35, m * 0.8), (w / 2, h * 0.3, m * 0.6), (w / 2, h * 0.45, m * 0.7)]
    best = None
    for (cx, cy, size) in starts:
        pts, score = None, 0.0
        for _ in range(5):
            x0, y0 = int(round(cx - size / 2)), int(round(cy - size / 2))
            s_ = max(32, int(round(size)))
            pad = max(0, -x0, -y0, x0 + s_ - w, y0 + s_ - h)
            padded = cv2.copyMakeBorder(img, pad, pad, pad, pad, cv2.BORDER_REPLICATE)
            crop = padded[y0 + pad:y0 + pad + s_, x0 + pad:x0 + pad + s_]
            mesh, score = run_mesh(interp, crop)
            pts = mesh + np.array([x0, y0])
            lo, hi = pts.min(0), pts.max(0)
            cx, cy = (lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2
            size = max(hi[0] - lo[0], hi[1] - lo[1]) * 1.5
        if pts is not None and (best is None or score > best[1]):
            best = (pts, score)
    if best is None or best[1] < 0.5:
        print('score thấp', best[1] if best else None)
        return []
    return [[(float(p[0]), float(p[1])) for p in best[0]]]


def main():
    src, name = sys.argv[1], sys.argv[2]
    max_side = int(sys.argv[3]) if len(sys.argv) > 3 else 1024
    img = cv2.imread(src)
    h, w = img.shape[:2]
    k = min(1.0, max_side / max(h, w))
    if k < 1:
        img = cv2.resize(img, (int(w * k) & ~1, int(h * k) & ~1), interpolation=cv2.INTER_AREA)
        h, w = img.shape[:2]
    out_dir = Path('test/fixtures')
    cv2.imwrite(str(out_dir / f'{name}.jpg'), img, [cv2.IMWRITE_JPEG_QUALITY, 92])
    landmarks = detect_landmarks(img)
    faces = []
    for P in landmarks:
        def pts(idx): return [[round(P[i][0], 1), round(P[i][1], 1)] for i in idx]
        oval = np.array(pts(OVAL))
        faces.append({
            'box': [float(oval[:, 0].min()), float(oval[:, 1].min()), float(oval[:, 0].max()), float(oval[:, 1].max())],
            'roll': 0,
            'contours': {
                'face': pts(OVAL),
                'leftEye': pts(EYE_A), 'rightEye': pts(EYE_B),
                'leftEyebrowTop': pts(BROW_A_TOP), 'leftEyebrowBottom': pts(BROW_A_BOT),
                'rightEyebrowTop': pts(BROW_B_TOP), 'rightEyebrowBottom': pts(BROW_B_BOT),
                'upperLipTop': pts(UP_TOP), 'upperLipBottom': pts(UP_BOT),
                'lowerLipTop': pts(LO_TOP), 'lowerLipBottom': pts(LO_BOT),
                'noseBridge': pts(NOSE_BRIDGE), 'noseBottom': pts(NOSE_BOTTOM),
                'leftCheek': pts(CHEEK_A), 'rightCheek': pts(CHEEK_B),
            },
        })
    (out_dir / f'{name}.faces.json').write_text(json.dumps({'width': w, 'height': h, 'faces': faces}, ensure_ascii=False))
    print(f'{name}: {w}x{h}, {len(faces)} mặt')


if __name__ == '__main__':
    main()
