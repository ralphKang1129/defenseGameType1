"""괭이, 물뿌리개, 활, 낚시, 채집 모션. 실행: python3 make_motions.py"""
import math
import random

from make_assets import ROOT, save_png
from make_animations import hexa, save_apng
from make_gear import TIERS, HANDLE, outline, draw_tool, sheet_of
from make_village import ITEMS, BROWN, CREAM

SIZE = 64
WATER = [hexa(c) for c in ("2e78a0", "52a8c0", "8ed4d4", "d8fff4")]
DIRT = BROWN[1:4]


def blank():
    return [[(0, 0, 0, 0)] * SIZE for _ in range(SIZE)]


def dot(img, x, y, color, size=1):
    for dx in range(size):
        for dy in range(size):
            px, py = int(round(x)) + dx, int(round(y)) + dy
            if 0 <= px < SIZE and 0 <= py < SIZE:
                img[py][px] = color


def stroke(img, p, q, color, size=1):
    steps = int(max(abs(q[0] - p[0]), abs(q[1] - p[1]))) + 1
    for i in range(steps + 1):
        t = i / steps
        dot(img, p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t, color, size)


def stamp(img, icon, ox, oy, degrees=0, center=(15, 20)):
    """아이콘을 (ox, oy)에 붙인다. degrees > 0 이면 시계 방향으로 기울인다."""
    a = math.radians(degrees)
    for y in range(SIZE):
        for x in range(SIZE):
            dx, dy = x - ox - center[0], y - oy - center[1]
            sx = round(center[0] + dx * math.cos(a) + dy * math.sin(a))
            sy = round(center[1] - dx * math.sin(a) + dy * math.cos(a))
            if 0 <= sx < 32 and 0 <= sy < 32 and icon[sy][sx][3]:
                img[y][x] = icon[sy][sx]


def hoe_shape(u, v, m):
    if 23 <= u <= 28 and -10 <= v <= 1:
        return m[4] if v < -8 else m[3 if u > 25 else 1]
    if 0 <= u <= 28 and abs(v) <= 1.5:
        return HANDLE[3 if v > 0 else 1]
    return None


def hoe():
    angles = [60, 105, 130, 90, 35, -18, -14, 20]
    frames = []
    for i, angle in enumerate(angles):
        img = draw_tool(hoe_shape, "iron", SIZE, (24, 40), angle)
        if i in (5, 6):
            rnd = random.Random(2)
            for _ in range(12):
                a, speed = rnd.uniform(0.4, 2.7), rnd.uniform(4, 8) * (i - 4)
                dot(img, 50 + math.cos(a) * speed, 52 - math.sin(a) * speed * 0.7, rnd.choice(DIRT), 2)
        frames.append(img)
    return frames, [120, 90, 180, 40, 40, 100, 90, 160]


def watering():
    can = ITEMS["farming"]["watering_can"]
    tilts = [0, 15, 32, 40, 40, 40, 20, 0]
    frames = []
    for i, tilt in enumerate(tilts):
        img = blank()
        stamp(img, can, 8, 10, tilt)
        if 2 <= i <= 5:
            a = math.radians(tilt)
            sx = 8 + 15 + 14 * math.cos(a) + 9 * math.sin(a)
            sy = 10 + 20 + 14 * math.sin(a) - 9 * math.cos(a)
            for k in range(9):
                for spread in (-1, 0, 1):
                    t = ((k + i * 1.5 + spread * 0.4) % 9) / 9
                    dot(img, sx + t * (12 + spread * 4), sy + t * t * 28, WATER[(k + spread) % 4], 2)
        frames.append(img)
    return frames, [120, 90, 90, 90, 90, 90, 90, 160]


def bow():
    pulls = [0, 4, 8, 11, 11, 0, 0, 0]
    flights = [0, 0, 0, 0, 0, 14, 30, None]
    frames = []
    for pull, flight in zip(pulls, flights):
        img = blank()
        top, bottom = (24, 15), (24, 49)
        limb = [(34 - 10 * ((y - 32) / 17) ** 2, y) for y in range(15, 50)]
        for x, y in limb:
            dot(img, x, y, BROWN[2] if abs(y - 32) > 4 else hexa("bd2b47"), 3)
        nock = (25 - pull, 32)
        img = outline(img)
        stroke(img, top, nock, CREAM[2])
        stroke(img, nock, bottom, CREAM[2])
        if flight is not None:
            x = (nock[0] if flight == 0 else 25) + flight
            stroke(img, (x, 31), (x + 21, 31), BROWN[3], 2)
            for k in range(6):
                stroke(img, (x + 21 + k, 27 + k), (x + 21 + k, 36 - k), TIERS["iron"][3])
            for k in range(4):
                stroke(img, (x + k, 28 + k), (x + k, 35 - k), hexa("d93a45"))
            if flight:
                for dy, length in ((-4, 8), (5, 12)):
                    stroke(img, (x - length - 3, 32 + dy), (x - 3, 32 + dy), (244, 244, 240, 130))
        frames.append(img)
    return frames, [160, 80, 80, 100, 220, 40, 50, 200]


def fishing():
    pivot = (20, 46)
    angles = [55, 100, 125, 80, 38, 32, 34, 32]
    bobbers = [None, None, None, (38, 6), (52, 20), (56, 50), (56, 53), (56, 50)]
    frames = []
    for i, (angle, bobber) in enumerate(zip(angles, bobbers)):
        a = math.radians(angle)
        tip = (pivot[0] + 30 * math.cos(a), pivot[1] - 30 * math.sin(a))
        img = blank()
        stroke(img, pivot, tip, BROWN[3], 2)
        stroke(img, pivot, (pivot[0] + 7 * math.cos(a), pivot[1] - 7 * math.sin(a)), BROWN[1], 3)
        img = outline(img)
        end = bobber or (tip[0] + (-3 if i == 2 else 2), tip[1] + 12)
        stroke(img, tip, end, CREAM[2])
        dot(img, end[0] - 2, end[1] - 1, hexa("e54b55"), 4)
        dot(img, end[0] - 1, end[1], hexa("ff8a7a"), 2)
        if i >= 5:
            for x in range(46, 64):
                dot(img, x, 55, WATER[1 if (x + i) % 5 else 3], 2)
            if i == 5:
                for dx, dy in ((-7, -5), (-4, -9), (5, -8), (7, -4)):
                    dot(img, 56 + dx, 53 + dy, WATER[3], 2)
        frames.append(img)
    return frames, [150, 90, 200, 50, 50, 90, 300, 300]


def gather():
    plant = ITEMS["gathering"]["berry"]
    frames = []
    for shake in (0, -3, 3, -2):
        img = blank()
        stamp(img, plant, 16 + shake, 28)
        frames.append(img)
    for i, height in enumerate((12, 24, 28, 24)):
        img = blank()
        stamp(img, plant, 16, 28 - height)
        for x, y in ((12, 52), (50, 48), (48, 24), (14, 22)):
            r = (i + x) % 3 + 1
            stroke(img, (x - r, y - height // 3), (x + r, y - height // 3), hexa("fff6b8"))
            stroke(img, (x, y - r - height // 3), (x, y + r - height // 3), hexa("fff6b8"))
        frames.append(img)
    return frames, [200, 70, 70, 70, 60, 70, 120, 300]


if __name__ == "__main__":
    check = []
    for motion in (hoe, watering, bow, fishing, gather):
        frames, delays = motion()
        out = ROOT / "animations" / motion.__name__
        out.mkdir(parents=True, exist_ok=True)
        save_png(out / "sheet.png", [sum((f[y] for f in frames), []) for y in range(SIZE)])
        save_apng(out / "showcase.png", [sheet_of([[f]]) for f in frames], scale=4, delays=delays)
        check.append(frames)
        print(motion.__name__, delays)
    save_png(ROOT / "animations" / "motions_check.png", sheet_of(check), 2)
