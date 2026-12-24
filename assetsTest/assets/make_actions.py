"""캐릭터가 도구를 잡고 움직이는 행동 시트 (96x96 x 8프레임, 오른쪽 방향, 발 위치 (48,72))."""
import math
import random

from make_assets import ROOT, save_png
from make_animations import hexa
from make_gear import TIERS, outline, axe, pickaxe, sword, sheet_of
from make_village import CHIPS, BROWN, CREAM
from make_world import villager, SHIRT, SKIN

W = 96
SCALE = 0.62  # 캐릭터 키에 맞춘 도구 크기

SWINGS = {
    #          도구 각도                              몸 기울기
    "pickaxe": (pickaxe, [50, 100, 130, 85, 25, -38, -34, 0], [0, -1, -2, 0, 2, 3, 3, 1]),
    "axe": (lambda u, v, m: axe(u, -v, m), [50, 120, 160, 100, 45, -4, -2, 20], [0, -1, -3, 0, 2, 3, 3, 1]),
    "sword": (sword, [50, 115, 140, 95, 20, -30, -35, 0], [0, -1, -2, 0, 2, 3, 2, 1]),
}
IMPACT = 5


def empty():
    return [[(0, 0, 0, 0)] * W for _ in range(W)]


def over(base, layer):
    for y in range(W):
        for x in range(W):
            if layer[y][x][3]:
                base[y][x] = layer[y][x]


def body(lean):
    """팔 없는 옆모습. 윗몸만 lean 만큼 움직이고 발은 고정."""
    img = empty()
    for y, row in enumerate(villager("right", 0, arm=False)):
        dx = lean if y < 23 else 0
        for x, color in enumerate(row):
            if color[3]:
                img[42 + y][32 + x + dx] = color
    return img


def arm(shoulder, hand):
    img = empty()
    for i in range(13):
        t = i / 12
        cx = shoulder[0] + (hand[0] - shoulder[0]) * t
        cy = shoulder[1] + (hand[1] - shoulder[1]) * t
        for y in range(round(cy) - 1, round(cy) + 2):
            for x in range(round(cx) - 1, round(cx) + 2):
                img[y][x] = SHIRT[1]
    for y in range(round(hand[1]) - 2, round(hand[1]) + 2):
        for x in range(round(hand[0]) - 2, round(hand[0]) + 2):
            img[y][x] = SKIN[2]
    return outline(img)


def tool_layer(shape, hand, degrees):
    a = math.radians(degrees)
    img = empty()
    for y in range(W):
        for x in range(W):
            dx, dy = x - hand[0], y - hand[1]
            u = (dx * math.cos(a) - dy * math.sin(a)) / SCALE + 5  # 손잡이 아래쪽을 쥔다
            v = (-dx * math.sin(a) - dy * math.cos(a)) / SCALE
            color = shape(u, v, TIERS["iron"])
            if color:
                img[y][x] = color
    return outline(img)


def hand_at(shoulder, degrees):
    a = math.radians(max(-35, min(115, degrees)))
    return (shoulder[0] + 3 + 6 * math.cos(a), shoulder[1] + 1 - 6 * math.sin(a))


def swing_frame(name, i):
    shape, angles, leans = SWINGS[name]
    shoulder = (47 + leans[i], 57)
    hand = hand_at(shoulder, angles[i])
    img = empty()
    if i in (3, 4, 5):  # 궤적
        start, end = angles[i - 1], angles[i]
        for y in range(W):
            for x in range(W):
                radius = math.hypot(x - hand[0], y - hand[1])
                angle = math.degrees(math.atan2(hand[1] - y, x - hand[0]))
                if end <= angle <= start:
                    near = (start - angle) / (start - end)
                    if 23 - 8 * near <= radius <= 24:
                        img[y][x] = (210, 225, 240, int(40 + 160 * near))
    layers = [body(leans[i]), tool_layer(shape, hand, angles[i])]
    if angles[i] > 70:  # 뒤로 들어 올릴 때는 도구가 머리 뒤로 간다
        layers.reverse()
    for layer in layers:
        over(img, layer)
    over(img, arm(shoulder, hand))
    if name in CHIPS and i in (5, 6):
        a = math.radians(angles[IMPACT])
        hx, hy = hand[0] + 20 * math.cos(a), hand[1] - 20 * math.sin(a)
        rnd = random.Random(4)
        for _ in range(10):
            d, speed = rnd.uniform(0.3, 2.9), rnd.uniform(4, 8) * (i - 4)
            x, y = int(hx + math.cos(d) * speed), int(hy - math.sin(d) * speed * 0.8)
            color = rnd.choice(CHIPS[name])
            for px, py in ((x, y), (x + 1, y), (x, y + 1), (x + 1, y + 1)):
                if 0 <= px < W and 0 <= py < W:
                    img[py][px] = color
    return img


def stroke(img, p, q, color, size=1):
    for i in range(41):
        x = int(p[0] + (q[0] - p[0]) * i / 40)
        y = int(p[1] + (q[1] - p[1]) * i / 40)
        for dx in range(size):
            for dy in range(size):
                if 0 <= x + dx < W and 0 <= y + dy < W:
                    img[y + dy][x + dx] = color


def fishing_frame(i):
    angle = [45, 100, 130, 80, 35, 30, 32, 30][i]
    lean = [0, -1, -2, 1, 3, 1, 1, 1][i]
    bobber = [None, None, None, (66, 34), (80, 50), (84, 74), (84, 77), (84, 74)][i]
    shoulder = (47 + lean, 57)
    hand = hand_at(shoulder, angle)
    a = math.radians(angle)
    tip = (hand[0] + 22 * math.cos(a), hand[1] - 22 * math.sin(a))
    rod = empty()
    stroke(rod, hand, tip, BROWN[3], 2)
    stroke(rod, (hand[0] - 4 * math.cos(a), hand[1] + 4 * math.sin(a)), hand, BROWN[1], 2)
    img = empty()
    layers = [body(lean), outline(rod)]
    if angle > 70:
        layers.reverse()
    for layer in layers:
        over(img, layer)
    over(img, arm(shoulder, hand))
    end = bobber or (tip[0] + (-3 if i == 2 else 2), tip[1] + 10)
    stroke(img, tip, end, CREAM[2])
    stroke(img, (end[0] - 1, end[1]), (end[0] + 1, end[1]), hexa("e54b55"), 3)
    if i >= 5:
        stroke(img, (76, 79), (93, 79), hexa("d8fff4"))
        if i == 5:
            for dx, dy in ((-7, -4), (-3, -8), (5, -7), (8, -3)):
                stroke(img, (84 + dx, 76 + dy), (84 + dx, 76 + dy), hexa("d8fff4"), 2)
    return img


if __name__ == "__main__":
    out = ROOT / "animations" / "villager"
    rows = []
    for name in (*SWINGS, "fishing"):
        frames = [fishing_frame(i) if name == "fishing" else swing_frame(name, i) for i in range(8)]
        save_png(out / f"{name}_sheet.png", [sum((f[y] for f in frames), []) for y in range(W)])
        rows.append(frames)
    save_png(out / "frames_check.png", sheet_of(rows), 2)
    print("actions ok")
