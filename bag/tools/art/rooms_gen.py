#!/usr/bin/env python3
"""방/전투 배경 도트. python3 tools/art/rooms_gen.py <assets 폴더>
  rooms/room_<속성>.png        던전 화면의 방 배경 (170x40 도트 x4 = 680x160)
  rooms/stage_wall_<속성>.png  전투 화면 벽 (180x72 x4)
  rooms/stage_floor_<속성>.png 전투 화면 바닥 (180x125 x4)"""
import sys, os, random, zlib, struct

PAL = {
    "lava":  dict(brick=(92, 44, 36), light=(122, 62, 46), mortar=(40, 18, 16), glow=(255, 130, 50), glow2=(255, 210, 100)),
    "ice":   dict(brick=(74, 112, 140), light=(112, 160, 188), mortar=(36, 58, 80), glow=(190, 235, 255), glow2=(255, 255, 255)),
    "swamp": dict(brick=(58, 84, 52), light=(84, 116, 66), mortar=(24, 38, 26), glow=(150, 210, 90), glow2=(210, 240, 140)),
    "dark":  dict(brick=(60, 46, 86), light=(86, 66, 120), mortar=(24, 18, 40), glow=(170, 110, 255), glow2=(220, 190, 255)),
}

def mul(c, f):
    return tuple(max(0, min(255, int(v * f))) for v in c)

def mix(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))

def bricks(w, h, p, rng, bh=8, bw=16):
    g = [[p["mortar"]] * w for _ in range(h)]
    row = 0
    for y0 in range(0, h, bh):
        off = 0 if row % 2 == 0 else bw // 2
        for x0 in range(-off, w, bw):
            tint = rng.uniform(0.86, 1.1)
            base = mul(p["brick"], tint)
            for y in range(y0 + 1, min(h, y0 + bh)):
                for x in range(max(0, x0 + 1), min(w, x0 + bw)):
                    c = base
                    if y == y0 + 1:
                        c = mul(p["light"], tint)       # 윗면 하이라이트
                    elif y == y0 + bh - 1:
                        c = mul(base, 0.75)
                    if x == x0 + 1:
                        c = mix(c, p["light"], 0.3)
                    if rng.random() < 0.05:
                        c = mul(c, 0.88)
                    g[y][x] = c
        row += 1
    return g

def put(g, x, y, c):
    if 0 <= y < len(g) and 0 <= x < len(g[0]):
        g[y][x] = c

def decorate(g, el, rng, p, density=1.0):
    h, w = len(g), len(g[0])
    n = int(w * h / 260 * density)
    for _ in range(n):
        x, y = rng.randrange(w), rng.randrange(h)
        if el == "lava":
            L = rng.randrange(3, 8)
            for i in range(L):                      # 용암 균열
                put(g, x + i, y + (i // 2) % 2, p["glow"])
                put(g, x + i, y + (i // 2) % 2 + 1, mul(p["glow"], 0.55))
            put(g, x + L // 2, y - 1, p["glow2"])
        elif el == "ice":
            put(g, x, y, p["glow2"]); put(g, x - 1, y, p["glow"]); put(g, x + 1, y, p["glow"]); put(g, x, y - 1, p["glow"]); put(g, x, y + 1, p["glow"])
        elif el == "swamp":
            for i in range(rng.randrange(3, 7)):
                put(g, x + i, y, mix(p["glow"], p["brick"], rng.random() * 0.5))
                if rng.random() < 0.5:
                    put(g, x + i, y - 1, p["glow"])
            if rng.random() < 0.4:
                put(g, x, y - 2, p["glow2"])
        else:
            put(g, x, y, p["glow"]); put(g, x, y + 1, p["glow"]); put(g, x + 1, y + 1, p["glow"]); put(g, x - 1, y + 1, p["glow"]); put(g, x, y + 2, p["glow2"])

def vignette(g, strength=0.35):
    h, w = len(g), len(g[0])
    for y in range(h):
        for x in range(w):
            dx = (x - w / 2) / (w / 2); dy = (y - h / 2) / (h / 2)
            f = 1.0 - strength * max(0.0, (dx * dx + dy * dy) - 0.45)
            g[y][x] = mul(g[y][x], max(0.55, f))

def save(g, scale, path):
    h, w = len(g), len(g[0])
    rows = bytearray()
    for y in range(h * scale):
        rows.append(0)
        for x in range(w * scale):
            rows.extend(g[y // scale][x // scale])
    def chunk(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xffffffff)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    open(path, "wb").write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w * scale, h * scale, 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(bytes(rows), 9)) + chunk(b"IEND", b""))

def make(el, w, h, seed, density=1.0, bh=8, bw=16):
    rng = random.Random(seed)
    p = PAL[el]
    g = bricks(w, h, p, rng, bh, bw)
    decorate(g, el, rng, p, density)
    return g

if __name__ == "__main__":
    root = sys.argv[1]
    for i, el in enumerate(PAL):
        g = make(el, 170, 40, 10 + i)
        vignette(g, 0.4)
        save(g, 4, os.path.join(root, "rooms", "room_%s.png" % el))
        wall = make(el, 180, 72, 20 + i, 0.3, 9, 18)
        for x in range(180):                         # 벽 아래로 갈수록 어둡게 (바닥과 구분)
            for y in range(72):
                wall[y][x] = mul(wall[y][x], 0.82 + 0.18 * (1 - y / 72.0))
        save(wall, 4, os.path.join(root, "rooms", "stage_wall_%s.png" % el))
        floor = make(el, 180, 125, 30 + i, 0.25, 12, 24)
        vignette(floor, 0.3)
        save(floor, 4, os.path.join(root, "rooms", "stage_floor_%s.png" % el))
    print("rooms done")
