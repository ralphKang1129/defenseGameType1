"""도끼·곡괭이 모션 + 마을 생활 아이템 생성기. 실행: python3 make_village.py"""
import math
import random

from make_assets import ROOT, save_png
from make_animations import INK, hexa, ramp, pick, save_apng
from make_gear import TIERS, HANDLE, outline, draw_tool, axe, pickaxe, paint, ellipse, line, sheet_of

# ---- 도끼·곡괭이 모션 ----------------------------------------------------

ANGLES = [60, 110, 135, 90, 35, -20, -14, 15]
DELAYS = [120, 90, 180, 40, 40, 90, 90, 160]
CHIPS = {"axe": ramp("96603a bd8450 dcab72"), "pickaxe": ramp("747c92 c8cfda ffe478")}


def swing(shape, tier, i, size=64, pivot=(27, 39)):
    face = (lambda u, v, m: axe(u, -v, m)) if shape is axe else shape
    img = draw_tool(face, tier, size, pivot, ANGLES[i])
    m = TIERS[tier]
    if i in (3, 4, 5):
        start, end = ANGLES[i - 1], ANGLES[i]
        for y in range(size):
            for x in range(size):
                radius = math.hypot(x - pivot[0], y - pivot[1])
                angle = math.degrees(math.atan2(pivot[1] - y, x - pivot[0]))
                if not img[y][x][3] and end <= angle <= start:
                    near = (start - angle) / (start - end)
                    if 30 - 9 * near <= radius <= 31:
                        img[y][x] = m[4 if radius > 28 else 3][:3] + (int(50 + 180 * near),)
    if i in (5, 6):  # 부딪힐 때 튀는 조각
        hit = math.radians(ANGLES[5])
        hx, hy = pivot[0] + 28 * math.cos(hit), pivot[1] - 28 * math.sin(hit)
        rnd = random.Random(4)
        for _ in range(9):
            direction, speed = rnd.uniform(0.1, 3.0), rnd.uniform(4, 9) * (i - 4)
            x = int(hx + math.cos(direction) * speed)
            y = int(hy - math.sin(direction) * speed * 0.8)
            color = rnd.choice(CHIPS[shape.__name__])
            for dx, dy in ((0, 0), (1, 0), (0, 1), (1, 1)):
                if 0 <= x + dx < size and 0 <= y + dy < size:
                    img[y + dy][x + dx] = color
    return img


# ---- 아이템 ---------------------------------------------------------------

def poly(*pts):
    def inside(x, y):
        odd = False
        for (x0, y0), (x1, y1) in zip(pts, pts[1:] + pts[:1]):
            if (y0 > y) != (y1 > y) and x < x0 + (y - y0) * (x1 - x0) / (y1 - y0):
                odd = not odd
        return odd

    xs, ys = [p[0] for p in pts], [p[1] for p in pts]
    inside.center = (sum(xs) / len(xs), sum(ys) / len(ys), max(max(xs) - min(xs), max(ys) - min(ys)) / 2)
    return inside


def blank():
    return [[(0, 0, 0, 0)] * 32 for _ in range(32)]


ROCK = ramp("33364a 50566c 747c92 9ca4b6 c8cfda")
GREEN = ramp("17503f 2a8a4c 58bf52 9ae66a")
BROWN = ramp("3e2420 62392a 8a5636 ad7448 d3a06a")
CREAM = ramp("a99480 d8c8ae f2e8d0 fffdf0")
GOLD = TIERS["gold"]


def ore(colors):
    img = blank()
    paint(img, poly((3, 24), (6, 13), (13, 7), (22, 8), (28, 16), (29, 25), (20, 28), (9, 28)), ROCK)
    if colors:
        for x, y, r in ((11, 15, 3), (21, 14, 3.5), (16, 23, 3), (25, 22, 2)):
            paint(img, poly((x - r, y), (x, y - r), (x + r, y), (x, y + r)), colors)
            img[y - 1][x - 1] = colors[-1]
    return outline(img)


def ingot(colors):
    img = blank()
    paint(img, poly((3, 19), (10, 12), (29, 12), (23, 19)), None, colors[3])
    paint(img, poly((3, 19), (23, 19), (23, 26), (3, 26)), None, colors[2])
    paint(img, poly((23, 19), (29, 12), (29, 19), (23, 26)), None, colors[1])
    paint(img, line(10, 14, 18, 14, 0.6), None, colors[4])
    return outline(img)


def log():
    img = blank()
    paint(img, line(9, 22, 22, 11, 6), None, BROWN[2])
    for dx in (-3, 2):
        paint(img, line(9 + dx, 21 + dx, 20 + dx, 12 + dx, 0.6), None, BROWN[1])
    for r, color in ((6, BROWN[3]), (4.5, BROWN[4]), (2.5, BROWN[3]), (1, BROWN[4])):
        paint(img, ellipse(9, 22, r, r), None, color)
    return outline(img)


def berry():
    img = blank()
    paint(img, line(16, 12, 16, 5, 0.8), None, BROWN[2])
    paint(img, ellipse(21, 7, 5, 2.8, -20), GREEN)
    for x, y in ((11, 17), (20, 16), (16, 23)):
        paint(img, ellipse(x, y, 5.5, 5.5), ramp("2b1a5c 4a2f8f 6e4cc0 9a7ce8 d8c8ff"))
        img[y - 2][x - 2] = hexa("ffffff")
    return outline(img)


def herb():
    img = blank()
    paint(img, line(16, 29, 16, 8, 0.9), None, GREEN[1])
    for y, w in ((22, 7), (16, 6), (10, 4)):
        paint(img, ellipse(16 - w * 0.8, y, w, 2.8, 30), GREEN)
        paint(img, ellipse(16 + w * 0.8, y, w, 2.8, -30), GREEN)
    paint(img, ellipse(16, 6, 2.5, 3.5), GREEN)
    return outline(img)


def flower():
    img = blank()
    paint(img, line(16, 29, 16, 15, 1), None, GREEN[1])
    paint(img, ellipse(21, 23, 5, 2.5, -30), GREEN)
    for k in range(5):
        a = math.tau * k / 5 - math.pi / 2
        paint(img, ellipse(16 + 6 * math.cos(a), 11 + 6 * math.sin(a), 4.5, 4.5),
              ramp("a82c6c d84c8c f47cac ffb4d0"))
    paint(img, ellipse(16, 11, 3.2, 3.2), GOLD)
    return outline(img)


def bow():
    img = blank()
    paint(img, line(7, 5, 25, 27, 0.5), None, CREAM[2])
    for p, q in (((7, 5), (19, 6)), ((19, 6), (26, 13)), ((26, 13), (25, 27))):
        paint(img, line(*p, *q, 1.7), BROWN[1:])
    paint(img, line(22, 9, 24, 11, 2), None, hexa("bd2b47"))
    return outline(img)


def arrow():
    img = blank()
    paint(img, line(7, 25, 23, 9, 0.9), None, BROWN[3])
    paint(img, poly((19, 6), (28, 4), (26, 13)), TIERS["iron"])
    paint(img, poly((3, 23), (9, 19), (10, 23), (6, 26)), None, hexa("d93a45"))
    paint(img, poly((9, 29), (13, 23), (9, 22), (6, 26)), None, hexa("a81f3c"))
    return outline(img)


def leather():
    img = blank()
    paint(img, poly((5, 5), (12, 8), (20, 8), (27, 5), (24, 13), (25, 20), (29, 27), (20, 24),
                    (12, 24), (3, 27), (7, 20), (8, 13)), BROWN[1:])
    for x, y in ((12, 13), (19, 18), (14, 20)):
        paint(img, ellipse(x, y, 1.4, 1), None, BROWN[2])
    return outline(img)


def feather():
    img = blank()
    paint(img, ellipse(18, 13, 13, 5.5, -45), ramp("5a6a8c 8ea0bc c4d4e4 f4faff"))
    paint(img, line(5, 27, 25, 6, 0.6), None, BROWN[2])
    for x, y in ((14, 21), (21, 14)):
        paint(img, line(x, y, x + 5, y + 1, 0.7), None, (0, 0, 0, 0))
    return outline(img)


def raw_meat():
    img = blank()
    paint(img, ellipse(16, 17, 13, 9.5, -20), ramp("6b1230 a81f3c d93a45 f4695a ffb59a"))
    paint(img, ellipse(21, 14, 4, 3.5), CREAM)
    paint(img, ellipse(21, 14, 1.6, 1.4), None, hexa("d93a45"))
    paint(img, line(8, 20, 16, 16, 0.8), None, hexa("ffd8c8"))
    return outline(img)


def bone():
    img = blank()
    paint(img, line(9, 23, 23, 9, 2.4), None, CREAM[2])
    for x, y in ((6, 22), (10, 26), (22, 6), (26, 10)):
        paint(img, ellipse(x, y, 3.4, 3.4), CREAM)
    return outline(img)


def fishing_rod():
    img = blank()
    paint(img, line(4, 28, 24, 4, 1.1), None, BROWN[3])
    paint(img, line(4, 28, 9, 22, 1.8), None, BROWN[1])
    paint(img, ellipse(12, 23, 3, 3), TIERS["iron"])
    paint(img, line(24, 4, 27, 22, 0.4), None, CREAM[2])
    paint(img, ellipse(27, 24, 2.5, 3), ramp("85193c bd2b47 e54b55 ff8a7a"))
    return outline(img)


def hoe():
    img = blank()
    paint(img, line(5, 28, 22, 8, 1.5), None, BROWN[2])
    paint(img, poly((17, 4), (25, 6), (29, 16), (23, 17), (21, 10), (18, 9)), TIERS["iron"])
    return outline(img)


def watering_can():
    img = blank()
    blue = ramp("1c4a70 2e78a0 52a8c0 8ed4d4 d8fff4")
    for p, q in (((9, 14), (11, 7)), ((11, 7), (19, 7)), ((19, 7), (21, 14))):
        paint(img, line(*p, *q, 1.3), None, blue[1])
    paint(img, line(20, 21, 28, 11, 1.6), None, blue[2])
    paint(img, poly((25, 8), (30, 11), (29, 14), (26, 12)), None, blue[3])
    paint(img, poly((7, 14), (23, 14), (22, 27), (8, 27)), blue)
    paint(img, line(8, 17, 22, 17, 0.6), None, blue[3])
    return outline(img)


def seeds():
    img = blank()
    paint(img, poly((9, 10), (23, 10), (28, 27), (4, 27)), BROWN[2:])
    paint(img, poly((11, 4), (16, 7), (21, 4), (20, 10), (12, 10)), BROWN[2:])
    paint(img, line(11, 10, 21, 10, 1), None, hexa("bd2b47"))
    paint(img, line(16, 24, 16, 18, 0.8), None, GREEN[1])
    paint(img, ellipse(13, 17, 3.5, 2, 30), GREEN)
    paint(img, ellipse(19, 17, 3.5, 2, -30), GREEN)
    return outline(img)


def wheat():
    img = blank()
    for tip_x in (8, 16, 24):
        paint(img, line(16, 28, tip_x, 12, 0.7), None, GOLD[1])
        for k in range(3):
            y = 14 - k * 4
            x = tip_x + (tip_x - 16) * k * 0.12
            paint(img, ellipse(x - 2, y, 2.6, 1.6, 50), GOLD[1:])
            paint(img, ellipse(x + 2, y, 2.6, 1.6, -50), GOLD[1:])
    paint(img, line(13, 24, 19, 24, 1.2), None, hexa("bd2b47"))
    return outline(img)


ITEMS = {
    "mining": {
        "stone": ore(None), "coal": ore(ramp("14101c 221c2c 38304a 8a84a0")),
        "iron_ore": ore(ramp("8a5a48 b88870 e0b8a0 fff0e4")), "gold_ore": ore(GOLD),
        "crystal_ore": ore(TIERS["crystal"]), "iron_ingot": ingot(TIERS["iron"]),
        "gold_ingot": ingot(GOLD),
    },
    "gathering": {"log": log(), "berry": berry(), "herb": herb(), "flower": flower()},
    "hunting": {"bow": bow(), "arrow": arrow(), "leather": leather(), "feather": feather(),
                "raw_meat": raw_meat(), "bone": bone()},
    "fishing": {"fishing_rod": fishing_rod()},
    "farming": {"hoe": hoe(), "watering_can": watering_can(), "seeds": seeds(), "wheat": wheat()},
}


if __name__ == "__main__":
    for category, items in ITEMS.items():
        for name, img in items.items():
            save_png(ROOT / "items" / category / f"{name}.png", img)
    save_png(ROOT / "preview_village.png", sheet_of([list(i.values()) for i in ITEMS.values()]), 4)

    for shape in (axe, pickaxe):
        out = ROOT / "animations" / f"{shape.__name__}_swing"
        out.mkdir(parents=True, exist_ok=True)
        swings = {t: [swing(shape, t, i) for i in range(len(ANGLES))] for t in TIERS}
        for tier, frames in swings.items():
            save_png(out / f"{tier}_sheet.png",
                     [sum((f[y] for f in frames), []) for y in range(64)])
        save_apng(out / "showcase.png",
                  [sheet_of([[swings[t][i] for t in TIERS]]) for i in range(len(ANGLES))],
                  scale=3, delays=DELAYS)
        save_png(out / "frames_check.png", sheet_of([swings["iron"]]), 2)
    print({c: len(i) for c, i in ITEMS.items()})
