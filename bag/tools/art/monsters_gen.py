#!/usr/bin/env python3
"""monsters.json 의 look(body/feat/eyes/mouth) 을 읽어 도트 몬스터를 만든다.
python3 tools/art/monsters_gen.py <assets 폴더> [sheet.png]"""
import sys, os, json
sys.path.insert(0, os.path.dirname(__file__))
from pixel import *

def hexc(h):
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))

def light(c, f):
    return (clamp(c[0] + (255 - c[0]) * f), clamp(c[1] + (255 - c[1]) * f), clamp(c[2] + (255 - c[2]) * f))

# 몸통 템플릿: 얼굴 위치/윗선/폭 (피처 배치에 사용)
BODY = {
    "blob":  dict(cx=16, top=9, hw=12, face=(16, 19), gap=4, mouth=24, mid=20, bot=27),
    "tiny":  dict(cx=16, top=11, hw=6, face=(16, 16), gap=3, mouth=20, mid=17, bot=24),
    "round": dict(cx=16, top=6, hw=11, face=(16, 16), gap=4, mouth=22, mid=17, bot=28),
    "tall":  dict(cx=16, top=3, hw=7, face=(16, 9), gap=3, mouth=13, mid=20, bot=29),
    "box":   dict(cx=16, top=6, hw=10, face=(16, 14), gap=5, mouth=20, mid=17, bot=28),
    "chest": dict(cx=16, top=10, hw=11, face=(16, 21), gap=4, mouth=25, mid=21, bot=28),
    "ghost": dict(cx=16, top=5, hw=10, face=(16, 14), gap=4, mouth=19, mid=16, bot=28),
    "beast": dict(cx=14, top=11, hw=11, face=(24, 14), gap=2, mouth=18, mid=20, bot=28),
    "dragon": dict(cx=14, top=7, hw=9, face=(23, 9), gap=2, mouth=13, mid=19, bot=28),
}

def draw_body(cv, kind, col, acc):
    b = BODY[kind]
    if kind == "blob":
        cv.ellipse(16, 19.5, 12.5, 11, col, clip=lambda x, y: y <= 27)
        cv.rect(5, 25, 26, 27, col)
    elif kind == "tiny":
        cv.ellipse(16, 17, 6.5, 7.5, col)
    elif kind == "round":
        cv.ellipse(16, 17, 11.5, 11.5, col)
    elif kind == "tall":
        cv.rect(12, 28, 14, 30, shade(col, .7)); cv.rect(18, 28, 20, 30, shade(col, .7))
        cv.ellipse(16, 21, 7, 8.5, col)
        cv.ellipse(16, 9.5, 6.5, 6.5, col)
    elif kind == "box":
        cv.rect(7, 7, 24, 27, col)
        for p in [(7, 7), (24, 7), (7, 27), (24, 27)]:
            cv.px[p[1]][p[0]] = None
        cv.rect(10, 28, 14, 29, shade(col, .7)); cv.rect(17, 28, 21, 29, shade(col, .7))
    elif kind == "chest":
        cv.rect(5, 17, 26, 28, col)
        cv.ellipse(15.5, 17.5, 10.5, 8, shade(col, 1.12), clip=lambda x, y: y <= 17)
        cv.rect(5, 17, 26, 18, shade(col, .6), True)
        cv.rect(14, 17, 17, 22, acc if acc != col else (240, 200, 70), True)   # 자물쇠 띠
    elif kind == "ghost":
        cv.ellipse(16, 14, 10, 9.5, col, clip=lambda x, y: y <= 15)
        cv.rect(6, 14, 25, 26, col)
        for x in range(6, 26):
            wave = 27 + (1 if (x // 3) % 2 == 0 else 0)
            cv.rect(x, 26, x, wave, col)
    elif kind == "beast":
        cv.rect(9, 25, 11, 29, shade(col, .75)); cv.rect(17, 25, 19, 29, shade(col, .75))
        cv.rect(14, 25, 16, 29, shade(col, .85)); cv.rect(5, 25, 7, 29, shade(col, .85))
        cv.ellipse(13, 20, 10, 7, col)
        cv.ellipse(23, 15, 6, 5.5, col)
        cv.rect(25, 15, 29, 18, col)          # 주둥이
    elif kind == "dragon":
        cv.rect(9, 25, 12, 29, shade(col, .75)); cv.rect(15, 25, 18, 29, shade(col, .75))
        cv.ellipse(13, 20, 9, 7.5, col)
        cv.poly([(18, 18), (22, 8), (26, 9), (22, 20)], col)         # 목
        cv.ellipse(24, 9.5, 5.5, 4.5, col)
        cv.rect(26, 9, 30, 12, col)           # 주둥이

def feat_back(cv, f, kind, col, acc, b):
    cx, top, hw, mid = b["cx"], b["top"], b["hw"], b["mid"]
    if f in ("wings_bat", "wings_dragon", "wings_fire"):
        wc = {"wings_bat": shade(col, .72), "wings_dragon": shade(col, .62), "wings_fire": acc}[f]
        ln = {"wings_bat": shade(col, .45), "wings_dragon": shade(acc, .9), "wings_fire": (255, 240, 170)}[f]
        big = f != "wings_bat"
        y0 = mid - 7
        if kind in ("beast", "dragon"):
            pts = [(11, 17), (3, 2), (8, 7), (10, 0), (15, 7), (19, 15)]
            cv.poly(pts, wc)
            cv.line(11, 16, 4, 3, ln, True); cv.line(12, 16, 10, 2, ln, True); cv.line(14, 16, 15, 8, ln, True)
        else:
            s = 1.0 if big else 0.85
            for sd in (-1, 1):
                x0 = cx + sd * (hw - 1)
                pts = [(x0, y0 + 4), (x0 + sd * 11 * s, y0 - 8 * s), (x0 + sd * 12 * s, y0 + 1), (x0 + sd * 9 * s, y0 + 1),
                       (x0 + sd * 9 * s, y0 + 9), (x0 + sd * 5 * s, y0 + 5), (x0 + sd * 2, y0 + 11)]
                cv.poly(pts, wc)
                cv.line(x0, y0 + 4, x0 + sd * 10 * s, y0 - 7 * s, ln, True)
                cv.line(x0, y0 + 5, x0 + sd * 9 * s, y0 + 8, ln, True)
    elif f == "cape":
        cv.poly([(cx - hw - 1, mid - 5), (cx + hw + 1, mid - 5), (cx + hw + 4, 30), (cx - hw - 4, 30)], shade(acc, .8))
    elif f in ("tail", "tail_bushy"):
        if kind in ("beast", "dragon"):
            if f == "tail_bushy":
                cv.ellipse(4, 18, 3.5, 6, shade(col, 1.05))
            else:
                cv.poly([(5, 21), (1, 17), (2, 13), (5, 17), (8, 22)], col)
                cv.poly([(2, 13), (0, 10), (4, 12)], acc, True)
        else:
            cv.poly([(cx + hw - 2, 25), (cx + hw + 4, 22), (cx + hw + 6, 18), (cx + hw + 3, 21), (cx + hw - 1, 22)], col)
    elif f == "scythe":
        cv.line(27, 6, 27, 30, (110, 80, 50), True)
        cv.poly([(27, 5), (21, 4), (17, 8), (21, 7), (26, 8)], (210, 220, 235), True)
    elif f == "hood":
        pass

def feat_front(cv, f, kind, col, acc, b):
    cx, top, hw, mid, bot = b["cx"], b["top"], b["hw"], b["mid"], b["bot"]
    fx, fy = b["face"]
    side = kind in ("beast", "dragon")
    hx = fx - 1 if side else cx           # 머리 중심 x
    ht = top if kind != "beast" else 9    # 머리 윗선
    if kind == "dragon": ht = 5
    if f == "belly":
        cv.ellipse(cx, mid + 3, hw * 0.55, 5, light(col, .45))
    elif f == "arms":
        cv.ellipse(cx - hw - 0.5, mid + 1, 2.2, 4.2, shade(col, 1.05)); cv.ellipse(cx + hw + 0.5, mid + 1, 2.2, 4.2, shade(col, 1.05))
    elif f == "ears_pointed":
        for sd in (-1, 1):
            x = hx + sd * (4 if side else hw * 0.7)
            cv.poly([(x - 2, ht + 3), (x + sd * 1.5, ht - 4), (x + 2.5, ht + 3)], col)
            cv.poly([(x - 0.5, ht + 2), (x + sd * 1, ht - 2), (x + 1.5, ht + 2)], (255, 160, 190), True)
    elif f == "ears_round":
        for sd in (-1, 1):
            cv.ellipse(hx + sd * hw * 0.72, ht + 1, 3, 3, col)
            cv.ellipse(hx + sd * hw * 0.72, ht + 1, 1.5, 1.5, light(col, .5), True)
    elif f == "flame_hair":
        for i, dx in enumerate((-4, 0, 4)):
            h = 7 - abs(dx) // 2
            cv.poly([(hx + dx - 3, ht + 2), (hx + dx, ht - h), (hx + dx + 3, ht + 2)], acc)
            cv.poly([(hx + dx - 1.5, ht + 2), (hx + dx, ht - h + 3), (hx + dx + 1.5, ht + 2)], (255, 240, 150), True)
    elif f == "snowcap":
        cv.ellipse(hx, ht + 3, hw * 0.85, 4.2, (245, 250, 255), clip=lambda x, y: y <= ht + 4)
        for x in (hx - 3, hx + 1, hx + 4):
            cv.set(x, ht + 5, (245, 250, 255))
    elif f == "cracks":
        for (x0, y0, x1, y1) in [(cx - 3, mid - 5, cx - 1, mid + 1), (cx - 1, mid + 1, cx - 4, mid + 6), (cx + 3, mid, cx + 5, mid + 5)]:
            cv.line(x0, y0, x1, y1, acc, True)
    elif f in ("horns", "horns_big"):
        big = f == "horns_big"
        for sd in (-1, 1):
            x = hx + sd * (hw * 0.55 if not side else 3)
            cv.poly([(x - 2, ht + 3), (x + sd * (3 if big else 1.5), ht - (8 if big else 5)), (x + 2, ht + 3)], (235, 224, 190), True)
    elif f == "scars":
        cv.line(fx - 5, fy - 4, fx - 3, fy + 1, (60, 30, 40), True)
        cv.line(fx + 3, fy + 3, fx + 5, fy + 6, (60, 30, 40), True)
    elif f == "icicles":
        for x in (hx - 5, hx - 1, hx + 3, hx + 6):
            cv.poly([(x - 1.5, ht + 3), (x, ht - 4 - (x % 3)), (x + 1.5, ht + 3)], light(acc, .2), True)
    elif f == "moss":
        cv.ellipse(hx - 2, ht + 2, 5, 2.6, (90, 170, 70))
        cv.ellipse(hx + 4, ht + 3, 3.5, 2.2, (110, 190, 80))
        for p in [(hx - 4, ht - 1), (hx + 1, ht - 1), (hx + 5, ht)]:
            cv.set(*p, (140, 220, 100), True)
    elif f == "spikes":
        for i in range(4):
            x = hx - 6 + i * 4
            cv.poly([(x - 1.5, ht + 3), (x, ht - 3), (x + 1.5, ht + 3)], acc)
    elif f == "crown":
        y = ht - 1
        cv.poly([(hx - 5, y + 3), (hx - 5, y - 3), (hx - 2.5, y), (hx, y - 4), (hx + 2.5, y), (hx + 5, y - 3), (hx + 5, y + 3)], (250, 205, 70), True)
        cv.set(hx, y - 1, (230, 70, 80), True)
    elif f == "tusks":
        for sd in (-1, 1):
            cv.poly([(fx + sd * 5 - 1, b["mouth"] - 1), (fx + sd * 5 + sd * 1, b["mouth"] - 6), (fx + sd * 5 + 1.5, b["mouth"] - 1)], (250, 245, 225), True)
    elif f == "gems":
        for (x, y, c) in [(cx - 5, mid + 3, (230, 70, 80)), (cx + 4, mid + 1, (80, 170, 255)), (cx, mid + 6, (90, 220, 130))]:
            cv.rect(int(x), int(y), int(x) + 1, int(y) + 1, c, True)
            cv.set(int(x), int(y), W, True)
    elif f == "halo":
        for a in range(0, 360, 20):
            import math
            cv.set(round(hx + math.cos(math.radians(a)) * 6), round(ht - 3 + math.sin(math.radians(a)) * 2), (255, 235, 140), True)
    elif f == "hood":
        # 얼굴 주변을 어둡게 감싼다
        hc = shade(col, .55)
        cv.ellipse(hx, ht + 7, hw * 0.95, 8.5, hc, clip=lambda x, y: y <= fy + 4)
        cv.ellipse(hx, fy + 1, hw * 0.62, 5.5, (22, 16, 34), True)

def draw_eyes(cv, style, b, ecol):
    fx, fy = b["face"]
    gap = b["gap"]
    xs = (fx - gap, fx + gap) if b is not BODY["beast"] and b is not BODY["dragon"] else (fx - 1, fx + 2)
    for i, ex in enumerate(xs):
        if style == "cute":
            cv.rect(ex - 1, fy - 2, ex + 1, fy + 2, W, True)
            cv.rect(ex, fy - 1, ex + 1, fy + 2, K, True)
            cv.set(ex, fy - 1, W, True)
        elif style == "angry":
            cv.rect(ex - 1, fy - 1, ex + 1, fy + 1, ecol, True)
            cv.set(ex, fy, K, True)
            sd = -1 if i == 0 else 1
            cv.line(ex - 2, fy - 2 - (1 if sd < 0 else 0), ex + 2, fy - 2 - (0 if sd < 0 else 1), K, True)
        elif style == "glow":
            cv.rect(ex - 1, fy - 1, ex + 1, fy + 1, ecol, True)
            cv.set(ex, fy, W, True)
        elif style == "hollow":
            cv.rect(ex - 1, fy - 2, ex + 1, fy + 2, (14, 10, 22), True)
            cv.set(ex, fy, ecol, True)
        elif style == "slit":
            cv.rect(ex - 1, fy - 1, ex + 1, fy + 1, ecol, True)
            cv.set(ex, fy - 1, K, True); cv.set(ex, fy, K, True); cv.set(ex, fy + 1, K, True)

def draw_mouth(cv, style, b, side):
    fx, fy = b["face"]
    my = b["mouth"]
    mx = fx if not side else fx + 3
    dk = (40, 20, 40)
    if style == "smile":
        cv.line(mx - 2, my - 1, mx - 1, my, dk, True); cv.line(mx - 1, my, mx + 1, my, dk, True); cv.line(mx + 1, my, mx + 2, my - 1, dk, True)
    elif style == "grin":
        cv.line(mx - 3, my - 1, mx + 3, my - 1, dk, True)
        cv.rect(mx - 2, my, mx + 2, my + 1, (250, 245, 235), True)
    elif style == "fangs":
        cv.line(mx - 3, my - 1, mx + 3, my - 1, dk, True)
        cv.set(mx - 2, my, W, True); cv.set(mx - 2, my + 1, W, True); cv.set(mx + 2, my, W, True); cv.set(mx + 2, my + 1, W, True)
    elif style == "tongue":
        cv.line(mx - 2, my - 1, mx + 2, my - 1, dk, True)
        cv.rect(mx, my, mx + 1, my + 2, (240, 110, 130), True)
    elif style == "line":
        cv.line(mx - 2, my, mx + 2, my, dk, True)

def make(m):
    look = m["look"]
    col = hexc(m["color"])
    acc = hexc(look["acc"]) if "acc" in look else shade(col, .8)
    ecol = hexc(look["ecol"]) if "ecol" in look else (255, 255, 255)
    kind = look["body"]
    b = BODY[kind]
    cv = Canvas()
    feats = look.get("feat", [])
    for f in feats:
        feat_back(cv, f, kind, col, acc, b)
    draw_body(cv, kind, col, acc)
    for f in feats:
        feat_front(cv, f, kind, col, acc, b)
    side = kind in ("beast", "dragon")
    draw_eyes(cv, look.get("eyes", "cute"), b, ecol if "ecol" in look else (255, 255, 255))
    draw_mouth(cv, look.get("mouth", "none"), b, side)
    if kind == "blob":
        for p in [(9, 12), (10, 11), (11, 10), (12, 10)]:
            cv.set(*p, light(col, .75), True)
    return cv

def sheet(grids, cols, path):
    sc = 3
    rows = (len(grids) + cols - 1) // cols
    W_ = cols * N * sc
    H_ = rows * N * sc
    g = [[(34, 30, 52)] * W_ for _ in range(H_)]
    for i, gr in enumerate(grids):
        ox, oy = (i % cols) * N * sc, (i // cols) * N * sc
        for y in range(N):
            for x in range(N):
                c = gr[y][x]
                if c:
                    for dy in range(sc):
                        for dx in range(sc):
                            g[oy + y * sc + dy][ox + x * sc + dx] = c
    rows_b = bytearray()
    for y in range(H_):
        rows_b.append(0)
        for x in range(W_):
            rows_b.extend(g[y][x])
    def chunk(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xffffffff)
    open(path, "wb").write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", W_, H_, 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(bytes(rows_b), 9)) + chunk(b"IEND", b""))

if __name__ == "__main__":
    root = sys.argv[1]
    data = json.load(open(os.path.join(os.path.dirname(__file__), "..", "..", "data", "monsters.json")))
    items = list(data.values()) if isinstance(data, dict) else data
    grids = []
    for m in items:
        g = finish(make(m))
        grids.append(g)
        save_png(g, os.path.join(root, "monsters", m["id"] + ".png"))
    if len(sys.argv) > 2:
        sheet(grids, 8, sys.argv[2])
    print(len(items), "monsters")
