"""마을 캐릭터, 나무, 집 생성기. STYLE.md 규칙을 따른다."""
from make_assets import ROOT, save_png
from make_animations import INK, hexa, ramp
from make_gear import outline, paint, ellipse, line, sheet_of
from make_village import poly, ROCK, GREEN, BROWN, GOLD, CREAM

SKIN = ramp("a8644c d8926c f2be96 ffdcb8")
SHIRT = ramp("2b2170 3a46a8 3f78d0 56a8e4")
RED = ramp("6b1230 85193c bd2b47 e54b55")


H = 32  # 마을 주민 캔버스 (타일과 같은 32x32, 키 약 28px, 발 바닥 y=29)


def villager(facing, step, arm=True):
    """facing: down, up, right. step: 0 서기, 1·2 걷기."""
    img = [[(0, 0, 0, 0)] * 32 for _ in range(H)]

    def box(x0, y0, x1, y1, color):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                img[y][x] = color

    lift_l, lift_r = (2, 0) if step == 1 else (0, 2) if step == 2 else (0, 0)
    bob = 1 if step else 0
    for x0, lift in ((12, lift_l), (16, lift_r)):  # 다리와 장화
        box(x0, 24 - bob, x0 + 3, 27 - lift, BROWN[1])
        box(x0, 27 - lift, x0 + 3, 29 - lift, BROWN[0])
    box(11, 14 - bob, 20, 23 - bob, SHIRT[2])  # 몸통, 허리띠
    box(17, 14 - bob, 20, 23 - bob, SHIRT[1])
    box(11, 21 - bob, 20, 22 - bob, BROWN[2])
    box(15, 21 - bob, 16, 22 - bob, GOLD[2])
    if not arm:
        pass
    elif facing == "right":
        box(14, 15 - bob, 17, 20 - bob, SHIRT[1])
        box(14, 20 - bob, 17, 22 - bob, SKIN[2])
    else:
        sw_l, sw_r = (step == 2) * 1, (step == 1) * 1
        box(8, 15 - bob, 10, 20 - bob + sw_l, SHIRT[3])
        box(21, 15 - bob, 23, 20 - bob + sw_r, SHIRT[1])
        box(8, 20 - bob + sw_l, 10, 22 - bob + sw_l, SKIN[2])
        box(21, 20 - bob + sw_r, 23, 22 - bob + sw_r, SKIN[2])
    top = 2 - bob  # 머리
    paint(img, ellipse(15.5, top + 6, 5.5, 5.5), SKIN[1:])
    box(14, top + 10, 17, top + 12, SKIN[1])
    hair = ellipse(15.5, top + 4.5, 6.5, 5)
    for y in range(top, top + 12):
        for x in range(32):
            if facing == "up":
                cover = hair(x, y) or ellipse(15.5, top + 7, 5.5, 4.5)(x, y)
            elif facing == "right":
                cover = hair(x, y) and (y < top + 5 or x < 14) or (10 <= x <= 12 and top + 5 <= y <= top + 9)
            else:
                cover = hair(x, y) and (y < top + 5 or x < 11 or x > 20)
            if cover:
                img[y][x] = BROWN[3] if x + y < 20 else BROWN[2]
    for x in {"down": (13, 17), "right": (18,), "up": ()}[facing]:
        box(x, top + 6, x + 1, top + 8, INK)
    return outline(img)


def big(size):
    return [[(0, 0, 0, 0)] * size for _ in range(size)]


def fill(img, shape, color):
    for y in range(len(img)):
        for x in range(len(img)):
            if shape(x, y):
                img[y][x] = color


def tree():
    img = big(64)
    fill(img, poly((27, 36), (37, 36), (38, 56), (42, 60), (22, 60), (26, 56)), BROWN[2])
    fill(img, poly((33, 36), (37, 36), (38, 56), (42, 60), (33, 60)), BROWN[1])
    blobs = ((32, 22, 20), (19, 29, 13), (45, 29, 13), (32, 13, 13))
    for x, y, r in blobs:
        fill(img, ellipse(x, y, r, r * 0.85), GREEN[1])
    for x, y, r in blobs:
        fill(img, ellipse(x - 2, y - 3, r * 0.75, r * 0.6), GREEN[2])
    for x, y, r in ((24, 12, 6), (14, 25, 4), (38, 20, 5)):
        fill(img, ellipse(x, y, r, r * 0.6), GREEN[3])
    return outline(img)


def stump():
    img = big(64)
    fill(img, poly((27, 49), (37, 49), (38, 56), (42, 60), (22, 60), (26, 56)), BROWN[2])
    fill(img, ellipse(32, 49, 5.5, 3), BROWN[4])
    fill(img, ellipse(32, 49, 2.5, 1.3), BROWN[3])
    return outline(img)


def house():
    img = big(96)
    fill(img, poly((14, 44), (82, 44), (82, 90), (14, 90)), CREAM[2])
    fill(img, poly((66, 44), (82, 44), (82, 90), (66, 90)), CREAM[1])
    fill(img, poly((6, 48), (48, 8), (90, 48)), RED[2])
    fill(img, poly((48, 8), (90, 48), (74, 48), (40, 16)), RED[1])
    for y in (22, 32, 42):
        half = y - 8
        fill(img, line(48 - half, y, 48 + half, y, 0.6), RED[0])
    fill(img, poly((40, 62), (56, 62), (56, 90), (40, 90)), BROWN[2])
    fill(img, ellipse(52, 77, 2, 2), GOLD[3])
    for x in (20, 62):
        fill(img, poly((x, 58), (x + 13, 58), (x + 13, 71), (x, 71)), BROWN[1])
        fill(img, poly((x + 2, 60), (x + 11, 60), (x + 11, 69), (x + 2, 69)), hexa("96ebe6"))
        fill(img, line(x + 6, 60, x + 6, 69, 0.6), BROWN[1])
    return outline(img)


if __name__ == "__main__":
    out = ROOT / "characters"
    frames = [[villager(f, s) for s in (0, 1, 2)] for f in ("down", "up", "right")]
    save_png(out / "villager_sheet.png", [sum((img[y] for img in row), []) for row in frames for y in range(H)])
    save_png(out / "preview.png", sheet_of(frames), 4)
    for make in (tree, stump, house):
        save_png(ROOT / "objects" / f"{make.__name__}.png", make())
    print("world ok")
