"""32x32 공통 스타일로 통일하는 생성기 (STYLE.md 참고). make_all.py 가 마지막에 실행한다."""
import math
import random

from make_assets import ROOT, save_png
from make_animations import INK, ramp, coin, gem, heart, potion, torch
from make_gear import TIERS, outline, draw_tool, paint, ellipse, line, sheet_of
from make_village import poly, ROCK, GREEN, BROWN, GOLD
import make_motions as motions


def blank():
    return [[(0, 0, 0, 0)] * 32 for _ in range(32)]


def crop(img, x0, y0):
    return [row[x0:x0 + 32] for row in img[y0:y0 + 32]]


# ---- 아이콘 ---------------------------------------------------------------

def key():
    img = blank()
    paint(img, line(13, 18, 26, 5, 1.6), None, GOLD[3])
    paint(img, line(21, 10, 25, 14, 1.4), None, GOLD[2])
    paint(img, line(25, 6, 29, 10, 1.4), None, GOLD[2])
    ring, hole = ellipse(10, 22, 7, 7), ellipse(10, 22, 3, 3)

    def donut(x, y):
        return ring(x, y) and not hole(x, y)

    donut.center = ring.center
    paint(img, donut, GOLD)
    return outline(img)


def shield():
    img = blank()
    paint(img, poly((4, 4), (28, 4), (27, 18), (16, 29), (5, 18)), TIERS["iron"])
    paint(img, poly((7, 7), (25, 7), (24, 17), (16, 25), (8, 17)), ramp("2b2170 3a46a8 3f78d0 56a8e4 8ed4f4"))
    paint(img, line(16, 8, 16, 23, 1.4), None, GOLD[3])
    paint(img, line(9, 13, 23, 13, 1.4), None, GOLD[3])
    return outline(img)


def chest():
    img = blank()
    paint(img, poly((4, 14), (6, 8), (10, 6), (22, 6), (26, 8), (28, 14)), None, BROWN[3])
    paint(img, poly((4, 14), (28, 14), (28, 27), (4, 27)), None, BROWN[2])
    for y in (10, 20, 24):
        paint(img, line(6, y, 26, y, 0.5), None, BROWN[1])
    paint(img, poly((4, 14), (28, 14), (28, 17), (4, 17)), None, GOLD[2])
    for x in (7, 24):
        paint(img, line(x + 0.5, 8, x + 0.5, 26, 0.9), None, GOLD[2])
    paint(img, poly((13, 14), (20, 14), (20, 21), (13, 21)), None, GOLD[3])
    paint(img, line(16, 17, 16, 19, 0.8), None, INK)
    return outline(img)


def icons():
    """모션에서 쓰는 모양 그대로 아이콘을 만든다."""
    return {
        "items/farming/hoe": draw_tool(motions.hoe_shape, "iron"),
        "items/hunting/bow": crop(motions.bow()[0][0], 20, 16),
        "items/fishing/fishing_rod": crop(motions.fishing()[0][0], 16, 18),
        "items/collectibles/coin": coin(0),
        "items/collectibles/gem": gem(0),
        "items/collectibles/key": key(),
        "items/consumables/heart": heart(0),
        "items/consumables/potion": potion(0),
        "items/equipment/shield": shield(),
        "objects/chest": chest(),
        "objects/torch": torch(0),
    }


# ---- 타일 -----------------------------------------------------------------

def speckle(base, dark, light, seed):
    """가장자리를 넘는 얼룩은 반대편으로 이어져서 반복해도 티가 안 난다."""
    rnd = random.Random(seed)
    img = [[base] * 32 for _ in range(32)]
    for color, count in ((dark, 22), (light, 16)):
        for _ in range(count):
            x, y = rnd.randrange(32), rnd.randrange(32)
            for dx, dy in ((0, 0), (1, 0), (0, 1))[:rnd.randint(2, 3)]:
                img[(y + dy) % 32][(x + dx) % 32] = color
    return img


def blocks(colors, w, h):
    mortar, dark, face, light = colors
    img = blank()
    for y in range(32):
        for x in range(32):
            bx, by = (x + (y // h % 2) * (w // 2)) % w, y % h
            img[y][x] = (mortar if bx == 0 or by == 0 else light if by == 1 or bx == 1
                         else dark if by == h - 1 or bx == w - 1 else face)
    return img


def tiles():
    grass = speckle(GREEN[2], GREEN[1], GREEN[3], 1)
    dirt = speckle(BROWN[2], BROWN[1], BROWN[3], 2)
    side = [row[:] for row in dirt]
    for x in range(32):
        depth = 8 + round(2 * math.sin(x * math.tau / 16) + math.sin(x * math.tau / 5.333))
        for y in range(depth + 1):
            side[y][x] = BROWN[0] if y == depth else GREEN[1] if y >= depth - 2 else grass[y][x]
    water = [[TIERS["crystal"][2]] * 32 for _ in range(32)]
    for x0, y0 in ((3, 6), (19, 14), (8, 25)):
        for i in range(9):
            water[y0 - round(2 * math.sin(math.pi * i / 8))][(x0 + i) % 32] = TIERS["crystal"][3]
    wood = blank()
    for y in range(32):
        for x in range(32):
            seam = y % 8 == 0 or x == (y // 8 * 11 + 5) % 32
            wood[y][x] = BROWN[1] if seam else BROWN[3] if y % 8 == 1 else BROWN[2]
    return {
        "grass": grass, "grass_side": side, "dirt": dirt, "water": water, "wood": wood,
        "sand": speckle(GOLD[4], GOLD[3], GOLD[5] if len(GOLD) > 5 else (255, 255, 224, 255), 4),
        "stone_floor": blocks(ROCK[:4], 16, 16),
        "brick_wall": blocks(ramp("3a1c28 85193c bd2b47 e54b55"), 16, 8),
    }


if __name__ == "__main__":
    made = icons()
    for name, img in made.items():
        save_png(ROOT / f"{name}.png", img)
    floor = tiles()
    for name, img in floor.items():
        save_png(ROOT / "tiles" / f"{name}.png", img)
    values = list(made.values())
    save_png(ROOT / "preview_unified.png",
             sheet_of([values[:6], values[6:], list(floor.values())]), 4)
    print(len(made), "icons,", len(floor), "tiles")
