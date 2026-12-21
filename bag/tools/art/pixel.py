#!/usr/bin/env python3
"""도트 스프라이트 생성기 (외부 라이브러리 없음). 32x32 격자에 도형으로 찍고,
자동으로 명암(왼쪽 위 빛)과 아웃라인을 넣은 뒤 8배 확대(nearest)해 256x256 PNG 로 저장한다.
사용: python3 tools/art/pixel.py <출력폴더>   (assets/monsters, assets/heroes 에 같은 이름으로 넣으면 게임이 자동 사용)"""
import sys, zlib, struct, math, os

N = 32
SCALE = 8

class Canvas:
    def __init__(self):
        self.px = [[None] * N for _ in range(N)]   # (r,g,b) 또는 None
        self.fixed = set()                         # 자동 명암을 건너뛰는 픽셀(눈 등)

    def set(self, x, y, c, fixed=False):
        if 0 <= x < N and 0 <= y < N:
            self.px[y][x] = c
            if fixed:
                self.fixed.add((x, y))
            else:
                self.fixed.discard((x, y))

    def rect(self, x0, y0, x1, y1, c, fixed=False):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                self.set(x, y, c, fixed)

    def ellipse(self, cx, cy, rx, ry, c, fixed=False, clip=None):
        for y in range(N):
            for x in range(N):
                if ((x + .5 - cx) / rx) ** 2 + ((y + .5 - cy) / ry) ** 2 <= 1.0:
                    if clip is None or clip(x, y):
                        self.set(x, y, c, fixed)

    def poly(self, pts, c, fixed=False):
        for y in range(N):
            for x in range(N):
                px, py = x + .5, y + .5
                inside = False
                j = len(pts) - 1
                for i in range(len(pts)):
                    xi, yi = pts[i]
                    xj, yj = pts[j]
                    if (yi > py) != (yj > py) and px < (xj - xi) * (py - yi) / (yj - yi) + xi:
                        inside = not inside
                    j = i
                if inside:
                    self.set(x, y, c, fixed)

    def line(self, x0, y0, x1, y1, c, fixed=False):
        steps = int(max(abs(x1 - x0), abs(y1 - y0), 1))
        for i in range(steps + 1):
            self.set(round(x0 + (x1 - x0) * i / steps), round(y0 + (y1 - y0) * i / steps), c, fixed)

def clamp(v):
    return max(0, min(255, int(v)))

def shade(c, f):
    return (clamp(c[0] * f), clamp(c[1] * f), clamp(c[2] * f))

def finish(cv, outline_tint=0.28):
    """명암(왼쪽 위 빛) + 아웃라인."""
    src = cv.px
    out = [[None] * N for _ in range(N)]
    def solid(x, y):
        return 0 <= x < N and 0 <= y < N and src[y][x] is not None
    for y in range(N):
        for x in range(N):
            c = src[y][x]
            if c is None:
                continue
            if (x, y) in cv.fixed:
                out[y][x] = c
                continue
            f = 1.0
            if not solid(x - 1, y - 1) or not solid(x, y - 1) and not solid(x - 1, y):
                f = 1.22          # 빛 받는 가장자리
            if not solid(x + 1, y + 1) or not solid(x, y + 1):
                f = 0.78          # 그림자 쪽
            if not solid(x, y + 1) and not solid(x, y + 2):
                f = 0.7
            out[y][x] = shade(c, f)
    # 아웃라인: 투명 픽셀 중 4방향에 불투명이 있으면 어두운 윤곽
    for y in range(N):
        for x in range(N):
            if src[y][x] is not None:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                if solid(x + dx, y + dy):
                    base = src[y + dy][x + dx]
                    out[y][x] = (clamp(base[0] * outline_tint + 8), clamp(base[1] * outline_tint + 6), clamp(base[2] * outline_tint + 14))
                    break
    return out

def save_png(grid, path):
    w = N * SCALE
    rows = bytearray()
    for y in range(w):
        rows.append(0)
        for x in range(w):
            c = grid[y // SCALE][x // SCALE]
            rows.extend((c[0], c[1], c[2], 255) if c else (0, 0, 0, 0))
    def chunk(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xffffffff)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, w, 8, 6, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(bytes(rows), 9)) + chunk(b"IEND", b"")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    open(path, "wb").write(png)

W = (250, 250, 250)
K = (24, 20, 36)
