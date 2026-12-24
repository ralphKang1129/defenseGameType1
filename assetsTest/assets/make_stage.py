"""전투 배경(벽/바닥)과 방 카드 질감을 tiles/ 의 타일로 만든다. 속성별로 색을 입힌다.
실행: python3 make_stage.py  → stage/ 에 저장 (bag/assets/rooms 로 복사해서 쓴다)"""
import random
import struct
import zlib

from make_assets import ROOT, save_png

ELEMENTS = {  # 어두움, 중간, 밝음
    "lava": ("2a0e10", "7a2a1a", "e0803e"),
    "ice": ("14284a", "4a7aa8", "d0f0ff"),
    "swamp": ("14281a", "3a6a3a", "a8d878"),
    "dark": ("140e24", "3a2a5a", "9a7ad0"),
}


def hexc(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def load_png(path):
    """이 폴더의 생성기가 만든 PNG(8비트 RGBA, 필터 0)만 읽는다."""
    d = path.read_bytes()
    w, h = struct.unpack(">II", d[16:24])
    pos, raw = 8, b""
    while pos < len(d):
        n, tag = struct.unpack(">I4s", d[pos:pos + 8])
        if tag == b"IDAT":
            raw += d[pos + 8:pos + 8 + n]
        pos += 12 + n
    raw = zlib.decompress(raw)
    stride = w * 4 + 1
    img = []
    for y in range(h):
        row = raw[y * stride + 1:(y + 1) * stride]
        img.append([tuple(row[x * 4:x * 4 + 4]) for x in range(w)])
    return img


def tint(img, el, boost=1.0):
    dk, md, lt = (hexc(c) for c in ELEMENTS[el])
    out = []
    for row in img:
        r = []
        for p in row:
            lum = (0.3 * p[0] + 0.59 * p[1] + 0.11 * p[2]) / 255 * boost
            lum = max(0.0, min(1.0, lum))
            a, b, t = (dk, md, lum * 2) if lum < 0.5 else (md, lt, (lum - 0.5) * 2)
            r.append(tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3)) + (255,))
        out.append(r)
    return out


def flip(img):
    return [row[::-1] for row in img]


def darker(img, f):
    return [[(int(p[0] * f), int(p[1] * f), int(p[2] * f), p[3]) for p in row] for row in img]


def tile_area(tiles, w, h, seed):
    """타일 여러 장(뒤집기·밝기 변화)으로 w x h 를 채운다."""
    rng = random.Random(seed)
    out = [[(0, 0, 0, 255)] * w for _ in range(h)]
    for ty in range(0, h, 32):
        for tx in range(0, w, 32):
            t = rng.choice(tiles)
            if rng.random() < .5:
                t = flip(t)
            if rng.random() < .35:
                t = darker(t, .88)
            for y in range(min(32, h - ty)):
                for x in range(min(32, w - tx)):
                    out[ty + y][tx + x] = t[y][x]
    return out


def sprinkle(img, el, n, seed, color, size=1):
    rng = random.Random(seed)
    h, w = len(img), len(img[0])
    for _ in range(n):
        x, y = rng.randrange(w - 1), rng.randrange(h - 1)
        for dy in range(size):
            for dx in range(size):
                img[y + dy][x + dx] = color + (255,)


def main():
    tl = ROOT / "tiles"
    brick, stone, dirt, grass = (load_png(tl / f"{n}.png") for n in ("brick_wall", "stone_floor", "dirt", "grass"))
    out = ROOT / "stage"
    for i, el in enumerate(ELEMENTS):
        _, md, lt = (hexc(c) for c in ELEMENTS[el])
        wall = tile_area([tint(brick, el)], 240, 96, i)
        floor_src = [tint(stone, el), tint(stone, el, .85)]
        if el == "swamp":
            floor_src = [tint(dirt, el, 1.2), tint(dirt, el, 1.0), tint(grass, el, .9)]
        floor = tile_area(floor_src, 240, 167, 10 + i)
        if el == "lava":
            sprinkle(floor, el, 26, 5, hexc("ff9a3a"), 1)
            sprinkle(floor, el, 10, 6, hexc("ffd36a"), 1)
        elif el == "ice":
            sprinkle(floor, el, 22, 7, hexc("ffffff"), 1)
        elif el == "dark":
            sprinkle(floor, el, 18, 8, hexc("b08aff"), 1)
        else:
            sprinkle(floor, el, 18, 9, hexc("c8f088"), 1)
        card = tile_area([tint(brick, el, 1.1)], 170, 40, 20 + i)
        save_png(out / f"stage_wall_{el}.png", wall, 3)
        save_png(out / f"stage_floor_{el}.png", floor, 3)
        save_png(out / f"room_{el}.png", card, 4)
    print("stage:", len(ELEMENTS) * 3)


if __name__ == "__main__":
    main()
