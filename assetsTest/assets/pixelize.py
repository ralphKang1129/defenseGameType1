"""그림(PNG) -> 도트 변환기. 실행: python3 pixelize.py 입력.png 출력.png [너비=112] [색수=22] [캔버스=128]
배경(밝고 채도 낮은 부분)을 지우고, 박스 평균으로 줄인 뒤, k-means 로 색을 줄이고 1px 외곽선을 두른다.
표준 라이브러리만 사용. 입력은 8비트 PNG(sips -s format png 로 변환)."""
import colorsys
import random
import struct
import sys
import zlib
from pathlib import Path

from make_assets import save_png

INK = (30, 20, 36, 255)


def read_png(path):
    data = Path(path).read_bytes()
    assert data[:8] == b"\x89PNG\r\n\x1a\n", "PNG 가 아니다 (sips -s format png 로 변환)"
    pos, idat, w = 8, b"", 0
    while pos < len(data):
        n, typ = struct.unpack(">I4s", data[pos:pos + 8])
        body = data[pos + 8:pos + 8 + n]
        if typ == b"IHDR":
            w, h, depth, ctype, _, _, inter = struct.unpack(">IIBBBBB", body)
            assert depth == 8 and inter == 0 and ctype in (2, 6), "8비트 RGB/RGBA 비인터레이스만 지원"
        elif typ == b"IDAT":
            idat += body
        pos += 12 + n
    ch = 4 if ctype == 6 else 3
    raw = zlib.decompress(idat)
    stride = w * ch
    rows, prev = [], bytearray(stride)
    p = 0
    for _ in range(h):
        f = raw[p]
        line = bytearray(raw[p + 1:p + 1 + stride])
        p += 1 + stride
        for i in range(stride):
            a = line[i - ch] if i >= ch else 0
            b = prev[i]
            c = prev[i - ch] if i >= ch else 0
            if f == 1:
                line[i] = (line[i] + a) & 255
            elif f == 2:
                line[i] = (line[i] + b) & 255
            elif f == 3:
                line[i] = (line[i] + (a + b) // 2) & 255
            elif f == 4:
                pa, pb, pc = abs(b - c), abs(a - c), abs(a + b - 2 * c)
                pr = a if pa <= pb and pa <= pc else b if pb <= pc else c
                line[i] = (line[i] + pr) & 255
        rows.append(line)
        prev = line
    return w, h, [[tuple(r[x * ch:x * ch + 3]) for x in range(w)] for r in rows]


def is_bg(c, max_s=0.13, min_v=0.74):
    h, s, v = colorsys.rgb_to_hsv(c[0] / 255, c[1] / 255, c[2] / 255)
    return v > min_v and s < max_s


def keep_largest(mask, w, h):
    seen, best = set(), set()
    for sy in range(h):
        for sx in range(w):
            if mask[sy][sx] and (sx, sy) not in seen:
                comp, stack = set(), [(sx, sy)]
                seen.add((sx, sy))
                while stack:
                    x, y = stack.pop()
                    comp.add((x, y))
                    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (-1, -1), (1, -1), (-1, 1)):
                        q = (x + dx, y + dy)
                        if 0 <= q[0] < w and 0 <= q[1] < h and mask[q[1]][q[0]] and q not in seen:
                            seen.add(q)
                            stack.append(q)
                if len(comp) > len(best):
                    best = comp
    return best


def kmeans(points, k, iters=12, seed=3):
    rnd = random.Random(seed)
    cent = rnd.sample(points, k)
    for _ in range(iters):
        groups = [[] for _ in range(k)]
        for p in points:
            groups[min(range(k), key=lambda i: sum((p[j] - cent[i][j]) ** 2 for j in range(3)))].append(p)
        for i, g in enumerate(groups):
            if g:
                cent[i] = tuple(sum(p[j] for p in g) / len(g) for j in range(3))
    return [tuple(int(v) for v in c) for c in cent]


def pixelize(src, width=112, colors=22, canvas=128, foot=120, bg_s=0.13, bg_v=0.74, blue_shadow=False):
    w, h, img = read_png(src)
    # 배경 = 가장자리에서 이어지는 밝고 채도 낮은 영역 (안쪽의 흰 무늬는 살린다)
    cand = [[is_bg(img[y][x], bg_s, bg_v) for x in range(w)] for y in range(h)]
    bg = [[False] * w for _ in range(h)]
    stack = [(x, y) for x in range(w) for y in (0, h - 1)] + [(x, y) for y in range(h) for x in (0, w - 1)]
    while stack:
        x, y = stack.pop()
        if 0 <= x < w and 0 <= y < h and cand[y][x] and not bg[y][x]:
            bg[y][x] = True
            stack += [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]
    fg = [[not bg[y][x] for x in range(w)] for y in range(h)]
    if blue_shadow:   # 흰 몸 아래 푸른 회색 그림자 제거
        for y in range(h):
            for x in range(w):
                hh, ss, vv = colorsys.rgb_to_hsv(*(v / 255 for v in img[y][x]))
                if fg[y][x] and 0.52 <= hh <= 0.68 and 0.05 <= ss <= 0.28 and vv > 0.62:
                    fg[y][x] = False
    keep = keep_largest(fg, w, h)
    # 잘라낼 범위(전경의 경계 상자)
    xs = [p[0] for p in keep]
    ys = [p[1] for p in keep]
    x0, x1, y0, y1 = min(xs), max(xs) + 1, min(ys), max(ys) + 1
    bw, bh = x1 - x0, y1 - y0
    scale = width / bw
    tw, th = width, max(1, round(bh * scale))
    cells = {}
    for ty in range(th):
        for tx in range(tw):
            sx0, sx1 = x0 + tx / scale, x0 + (tx + 1) / scale
            sy0, sy1 = y0 + ty / scale, y0 + (ty + 1) / scale
            tot = [0, 0, 0]
            n = cover = 0
            for y in range(int(sy0), max(int(sy0) + 1, int(sy1))):
                for x in range(int(sx0), max(int(sx0) + 1, int(sx1))):
                    if (x, y) in keep:
                        c = img[y][x]
                        # 어두운 선(외곽선)을 더 무겁게 반영해 윤곽이 살아남게 한다
                        wgt = 2.0 if sum(c) < 200 else 1.0
                        tot = [tot[i] + c[i] * wgt for i in range(3)]
                        n += wgt
                        cover += 1
                    else:
                        n += 0
            area = max(1, (int(sy1) - int(sy0)) * (int(sx1) - int(sx0)))
            if cover / area >= 0.45 and n:
                cells[(tx, ty)] = tuple(int(v / n) for v in tot)
    cent = kmeans(list(cells.values()), colors)
    # 채도를 조금 올려 도트답게
    def punch(c):
        h_, s_, v_ = colorsys.rgb_to_hsv(c[0] / 255, c[1] / 255, c[2] / 255)
        r, g, b = colorsys.hsv_to_rgb(h_, min(1, s_ * 1.3), max(0, min(1, (v_ - 0.5) * 1.12 + 0.52)))
        return (int(r * 255), int(g * 255), int(b * 255))
    cent = [punch(c) for c in cent]
    pal = {}
    for p, c in cells.items():
        pal[p] = min(cent, key=lambda q: sum((c[j] - q[j]) ** 2 for j in range(3)))
    # 캔버스에 배치: 가로 가운데, 발 바닥을 foot 에
    ox = (canvas - tw) // 2
    oy = foot + 1 - th
    out = [[(0, 0, 0, 0)] * canvas for _ in range(canvas)]
    for (x, y), c in pal.items():
        X, Y = x + ox, y + oy
        if 0 <= X < canvas and 0 <= Y < canvas:
            out[Y][X] = c + (255,)
    for y in range(canvas):
        for x in range(canvas):
            if out[y][x][3] == 0 and any(0 <= x + dx < canvas and 0 <= y + dy < canvas and out[y + dy][x + dx][3] == 255
                                          and out[y + dy][x + dx] != INK
                                          for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                out[y][x] = INK
    return out, sorted(set(pal.values()))


if __name__ == "__main__":
    src, dst = sys.argv[1], Path(sys.argv[2])
    width = int(sys.argv[3]) if len(sys.argv) > 3 else 112
    colors = int(sys.argv[4]) if len(sys.argv) > 4 else 22
    canvas = int(sys.argv[5]) if len(sys.argv) > 5 else 128
    img, pal = pixelize(src, width, colors, canvas, canvas - 8)
    save_png(dst, img)
    save_png(dst.with_name(dst.stem + "_x6.png"), img, 6)
    print(len(pal), "colors")
