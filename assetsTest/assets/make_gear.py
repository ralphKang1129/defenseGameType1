"""등급별 도구, 음식, 검 공격 모션 생성기. 실행: python3 make_gear.py"""
import math

from make_assets import ROOT, save_png
from make_animations import INK, hexa, ramp, pick, save_apng

# 등급: 어두움 -> 밝음
TIERS = {
    "wood": ramp("4a2a1c 6e4328 96603a bd8450 dcab72"),
    "stone": ramp("33364a 50566c 747c92 9ca4b6 c8cfda"),
    "iron": ramp("3c4a63 68809c 9fb6cc d3e3ee ffffff"),
    "gold": ramp("7a3b1e b0621f e89e28 ffd140 fff3a8"),
    "crystal": ramp("2b2170 4a48c0 3f9be0 62e0e4 e0fffa"),
}
HANDLE = ramp("3e2420 62392a 8a5636 ad7448")
GRIP = ramp("4e1030 85193c bd2b47 e54b55")


def outline(img):
    h, w = len(img), len(img[0])
    out = [row[:] for row in img]
    for y in range(h):
        for x in range(w):
            if not img[y][x][3] and any(
                    0 <= a < w and 0 <= b < h and img[b][a][3] == 255
                    for a, b in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1))):
                out[y][x] = INK
    return out


def shaded(colors, side, edge):
    """side > 0 이면 빛 받는 쪽, edge 는 가장자리 여부."""
    n = len(colors)
    index = (n - 2 if side > 0 else 1) + (1 if edge and side > 0 else -1 if edge else 0)
    return colors[max(0, min(n - 1, index))]


def sword(u, v, m):
    if math.hypot(u - 1.5, v) <= 2.2:
        return shaded(m, v, False)
    if 2 <= u < 9 and abs(v) <= 1.6:
        return GRIP[1] if int(u) % 2 else GRIP[2 if v > 0 else 0]
    if 9 <= u < 12 and abs(v) <= 6:
        return shaded(TIERS["gold"], v, abs(v) > 4.5)
    if 12 <= u <= 33:
        half = min(3.0, (33 - u) * 0.55 + 0.3)
        if abs(v) <= half:
            if abs(v) < 0.6 and u < 27:
                return m[2]
            return shaded(m, v, abs(v) > half - 1)
    return None


def pickaxe(u, v, m):
    if abs(v) <= 10.5:
        center = 27 - v * v * 0.065
        half = 2.7 - abs(v) * 0.17
        if abs(u - center) <= half:
            return shaded(m, u - center, abs(u - center) > half - 0.9)
    if 0 <= u <= 27 and abs(v) <= 1.5:
        return HANDLE[3 if v > 0 else 1] if int(u) % 7 else HANDLE[0]
    return None


def axe(u, v, m):
    if 0 < v <= 10.5 - (u - 23) ** 2 * 0.07 and abs(u - 23) <= 2.5 + v * 0.45:
        if v > 7.6 - (u - 23) ** 2 * 0.07:
            return m[-1]
        return shaded(m, u - 23, False)
    if -3.5 <= v <= 0 and abs(u - 23) <= 2.5:
        return m[1]
    if 0 <= u <= 29 and abs(v) <= 1.5:
        return HANDLE[3 if v > 0 else 1] if int(u) % 7 else HANDLE[0]
    return None


def draw_tool(shape, tier, size=32, pivot=(4.5, 26.5), degrees=45):
    a = math.radians(degrees)
    img = [[(0, 0, 0, 0)] * size for _ in range(size)]
    for y in range(size):
        for x in range(size):
            dx, dy = x - pivot[0], y - pivot[1]
            u = dx * math.cos(a) - dy * math.sin(a)
            v = -dx * math.sin(a) - dy * math.cos(a)
            color = shape(u, v, TIERS[tier])
            if color:
                img[y][x] = color
    return outline(img)


# ---- 음식 -------------------------------------------------------------

def ellipse(cx, cy, rx, ry, degrees=0):
    a = math.radians(degrees)

    def inside(x, y):
        dx, dy = x - cx, y - cy
        u = dx * math.cos(a) + dy * math.sin(a)
        v = -dx * math.sin(a) + dy * math.cos(a)
        return (u / rx) ** 2 + (v / ry) ** 2 <= 1

    inside.center = (cx, cy, max(rx, ry))
    return inside


def paint(img, shape, colors, flat=None):
    cx, cy, r = getattr(shape, "center", (15.5, 15.5, 12))
    for y in range(32):
        for x in range(32):
            if shape(x, y):
                light = 0.55 - ((x - cx) + (y - cy)) / (r * 2.6)
                img[y][x] = flat or pick(colors, light)


def line(x0, y0, x1, y1, width):
    def inside(x, y):
        dx, dy = x1 - x0, y1 - y0
        t = max(0, min(1, ((x - x0) * dx + (y - y0) * dy) / (dx * dx + dy * dy)))
        return math.hypot(x - x0 - t * dx, y - y0 - t * dy) <= width

    inside.center = ((x0 + x1) / 2, (y0 + y1) / 2, math.hypot(x1 - x0, y1 - y0) / 2 + width)
    return inside


def food(name):
    img = [[(0, 0, 0, 0)] * 32 for _ in range(32)]
    red = ramp("6b1230 a81f3c d93a45 f4695a ffb59a")
    green = ramp("17503f 2a8a4c 58bf52 9ae66a")
    bread = ramp("7a3f1f a9622a d18a3a ecb25a fbd98c")
    cream = ramp("a99480 d8c8ae f2e8d0 fffdf0")
    if name == "apple":
        paint(img, ellipse(12, 19, 8, 9), red)
        paint(img, ellipse(19, 19, 8, 9), red)
        paint(img, line(16, 11, 18, 5, 1.2), HANDLE)
        paint(img, ellipse(21, 7, 4, 2.3, -25), green)
        paint(img, ellipse(10, 15, 1.6, 2.4, 35), None, hexa("ffe0d0"))
    elif name == "bread":
        paint(img, ellipse(16, 18, 13, 8.5, -18), bread)
        for x in (10, 16, 22):
            paint(img, line(x - 2, 20 - (x - 10) * 0.3, x + 1, 13 - (x - 10) * 0.3, 1.1), None, bread[4])
    elif name == "meat":
        paint(img, line(17, 15, 25, 7, 1.8), cream)
        paint(img, ellipse(24, 5, 2.6, 2.6), cream)
        paint(img, ellipse(27, 8, 2.6, 2.6), cream)
        paint(img, ellipse(12, 20, 10, 8, -40), ramp("5a2416 8c3c1e b85a28 da8238 f4b05c"))
        paint(img, ellipse(9, 16, 2.5, 1.5, -40), None, hexa("f4b05c"))
    elif name == "cheese":
        yellow = ramp("b87018 e09c20 f8c838 ffe468 fff6b0")

        def top(x, y):
            return 4 <= x <= 28 and 16 - (x - 4) * 0.37 <= y <= 16

        def side(x, y):
            return 4 <= x <= 28 and 16 < y <= 26

        paint(img, side, None, yellow[2])
        paint(img, top, None, yellow[3])
        for hole in ((9, 21, 2.2), (19, 23, 1.7), (23, 19, 2.4)):
            paint(img, ellipse(hole[0], hole[1], hole[2], hole[2]), None, yellow[1])
    elif name == "mushroom":
        paint(img, line(16, 18, 16, 25, 4.2), cream)
        cap = ellipse(16, 16, 12.5, 10)

        def top(x, y):
            return y <= 17 and cap(x, y)

        top.center = (16, 12, 12)
        paint(img, top, red)
        for spot in ((11, 11, 2.2), (20, 9, 1.8), (23, 15, 1.5), (15, 15, 1.2)):
            paint(img, ellipse(spot[0], spot[1], spot[2], spot[2]), cream)
    elif name == "fish":
        blue = ramp("1c4a70 2e78a0 52a8c0 8ed4d4 d8fff4")

        def tail(x, y):
            return 22 <= x <= 29 and abs(y - 16) <= (x - 21)

        paint(img, tail, None, blue[1])
        paint(img, ellipse(14, 16, 11.5, 7), blue)
        paint(img, line(14, 13, 16, 19, 0.6), None, blue[1])
        paint(img, ellipse(8, 14, 1.8, 1.8), None, INK)
        img[13][7] = (255, 255, 255, 255)
    elif name == "carrot":
        orange = ramp("8c3414 c0561a ea7c24 ffa43c ffd078")
        for k in range(20):
            t = k / 19
            paint(img, ellipse(7 + 13 * t, 26 - 13 * t, 1 + 3.8 * t, 1 + 3.8 * t), None,
                  orange[2])
        paint(img, line(9, 22, 19, 11, 1), None, orange[3])
        for x, y in ((13, 22), (18, 17), (12, 18)):
            paint(img, line(x, y, x + 2, y + 1, 0.6), None, orange[1])
        for x, y in ((21, 5), (26, 7), (27, 12)):
            paint(img, line(21, 12, x, y, 1.4), green)
    elif name == "cake":
        def sponge(x, y):
            return 5 <= x <= 27 and 14 <= y <= 26

        paint(img, sponge, None, bread[3])
        for y0, color in ((14, cream[3]), (15, cream[3]), (16, cream[2]), (20, red[2]), (21, cream[2])):
            paint(img, lambda x, y: 5 <= x <= 27 and y == y0, None, color)
        for x in (8, 13, 19, 24):
            paint(img, line(x, 16, x, 18, 0.8), None, cream[2])
        paint(img, ellipse(16, 10, 3.8, 3.8), red)
        paint(img, line(17, 7, 20, 4, 0.6), green)
    return outline(img)


# ---- 검 공격 모션 --------------------------------------------------------

#        준비      휘두르기           마무리
ANGLES = [60, 125, 150, 105, 40, -15, -45, -50]
DELAYS = [120, 90, 160, 40, 40, 40, 90, 200]


def attack_frame(tier, i, size=64, pivot=(29, 35)):
    img = draw_tool(sword, tier, size, pivot, ANGLES[i])
    if i not in (3, 4, 5, 6):
        return img
    start, end = ANGLES[i - 1], ANGLES[i]
    m = TIERS[tier]
    for y in range(size):
        for x in range(size):
            if img[y][x][3]:
                continue
            radius = math.hypot(x - pivot[0], y - pivot[1])
            angle = math.degrees(math.atan2(pivot[1] - y, x - pivot[0]))
            if end <= angle <= start:
                near = (start - angle) / (start - end)  # 1 = 칼날 바로 뒤
                if 32 - 17 * near <= radius <= 33:
                    color = m[4] if radius > 29 else m[3]
                    fade = 0.45 if i == 6 else 1
                    img[y][x] = color[:3] + (int((60 + 190 * near) * fade),)
    return img


def sheet_of(rows, gap=4, bg=(44, 38, 58, 255)):
    ph, size = len(rows[0][0]), len(rows[0][0][0])
    width = max(len(r) for r in rows) * (size + gap) + gap
    out = [[bg] * width for _ in range(len(rows) * (ph + gap) + gap)]
    for r, row in enumerate(rows):
        for c, img in enumerate(row):
            for y in range(ph):
                for x in range(size):
                    px = img[y][x]
                    if px[3]:
                        k = px[3] / 255
                        mixed = tuple(int(px[n] * k + bg[n] * (1 - k)) for n in range(3))
                        out[gap + r * (ph + gap) + y][gap + c * (size + gap) + x] = mixed + (255,)
    return out


if __name__ == "__main__":
    tools = []
    for shape in (sword, pickaxe, axe):
        row = []
        for tier in TIERS:
            img = draw_tool(shape, tier)
            save_png(ROOT / "items" / "tools" / f"{shape.__name__}_{tier}.png", img)
            row.append(img)
        tools.append(row)

    names = ["apple", "bread", "meat", "cheese", "mushroom", "fish", "carrot", "cake"]
    foods = [food(n) for n in names]
    for name, img in zip(names, foods):
        save_png(ROOT / "items" / "food" / f"{name}.png", img)

    out = ROOT / "animations" / "sword_attack"
    out.mkdir(parents=True, exist_ok=True)
    attacks = {t: [attack_frame(t, i) for i in range(len(ANGLES))] for t in TIERS}
    for tier, frames in attacks.items():
        save_png(out / f"{tier}_sheet.png",
                 [sum((f[y] for f in frames), []) for y in range(64)])
    save_apng(out / "showcase.png",
              [sheet_of([[attacks[t][i] for t in TIERS]]) for i in range(len(ANGLES))],
              scale=3, delays=DELAYS)
    save_png(out / "frames_check.png", sheet_of([attacks["iron"]]), 2)
    save_png(ROOT / "preview_gear.png", sheet_of(tools + [foods[:5], foods[5:]]), 4)
    print("tools:", sum(map(len, tools)), "foods:", len(foods))
