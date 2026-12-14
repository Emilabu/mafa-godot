"""Generate normal maps for every atlas page from sprite alpha (domed relief) plus luminance detail."""
import json, cv2, numpy as np, os, sys
ART = os.path.join(os.path.dirname(__file__), '..', 'art')
meta = json.load(open(f'{ART}/atlas.json'))
FLAT = ('T:g', 'T:r', 'T:w', 'T:s', 'T:c', 'T:t', 'T:f', 'T:shadow', 'FIRE', 'I:')
pages = {}
for key, f in meta['frames'].items():
    pages.setdefault(f'{f[0]}_{int(f[1])}', []).append((key, f))
for page, frames in pages.items():
    if page.startswith('icons') or page.startswith('pw'):
        continue
    img = cv2.imread(f'{ART}/{page}.png', cv2.IMREAD_UNCHANGED).astype(np.float32) / 255.0
    H, W = img.shape[:2]
    out = np.zeros((H, W, 3), np.float32); out[..., 2] = 1.0
    for key, f in frames:
        x, y, w, h = int(f[2]), int(f[3]), int(f[4]), int(f[5])
        p = 6
        x0, y0, x1, y1 = max(0, x - p), max(0, y - p), min(W, x + w + p), min(H, y + h + p)
        reg = img[y0:y1, x0:x1]
        a = reg[..., 3]
        lum = reg[..., 0] * 0.114 + reg[..., 1] * 0.587 + reg[..., 2] * 0.299
        det = lum - cv2.GaussianBlur(lum, (0, 0), 2.0)
        if key.startswith(FLAT) and not key.startswith('T:shadow'):
            hgt = cv2.GaussianBlur(det, (0, 0), 0.7) * 0.8
            s = 2.0
        else:
            inside = (a > 0.5).astype(np.uint8)
            dist = cv2.distanceTransform(inside, cv2.DIST_L2, 3)
            scale = float(f[8]) if len(f) > 8 else 2.0
            R = 5.0 * scale
            t = np.clip(dist / R, 0, 1)
            hgt = np.sqrt(1 - (1 - t) ** 2) * 0.9 + det * 0.9
            hgt = cv2.GaussianBlur(hgt, (0, 0), 0.8)
            s = 3.2 / scale
        gx = cv2.Sobel(hgt, cv2.CV_32F, 1, 0, ksize=3)
        gy = cv2.Sobel(hgt, cv2.CV_32F, 0, 1, ksize=3)
        n = np.dstack([-gx * s, -gy * s, np.ones_like(gx)])
        n /= np.linalg.norm(n, axis=2, keepdims=True)
        m = (a > 0.01)[..., None]
        reg_out = out[y0:y1, x0:x1]
        out[y0:y1, x0:x1] = np.where(m, n, reg_out)
    enc = ((out + 1) * 0.5 * 255).clip(0, 255).astype(np.uint8)
    # OpenCV writes BGR: we want R=x, G=y, B=z
    cv2.imwrite(f'{ART}/{page}_n.png', enc[..., ::-1])
    print(page, 'ok')
