"""몬스터 개별 디자인 (손으로 설계한 모양 + 셀 셰이딩). make_monsters.py 가 id 가 있으면 이쪽을 우선 쓴다.
각 함수는 Canvas 를 돌려주고, 모든 픽셀은 fixed(색 그대로)라 자동 명암을 거치지 않는다. 외곽선만 자동."""
import math
from make_monsters import Canvas, PH, N


def hx(code):
    return tuple(int(code[i:i + 2], 16) for i in (0, 2, 4))


def cel(cv, inside, cx, cy, rx, ry, ramp, light=(-0.55, -0.75), rim=0.0):
    """inside(x,y) 안쪽을 빛 방향에 따라 ramp(어두움→밝음) 단계로 칠한다."""
    for y in range(N):
        for x in range(N):
            if not inside(x + .5, y + .5):
                continue
            nx, ny = (x + .5 - cx) / rx, (y + .5 - cy) / ry
            v = -(nx * light[0] + ny * light[1])          # 빛 쪽이 클수록 밝음
            v += rim * (1 - min(1, math.hypot(nx, ny)))   # 가장자리 어둡게(음수)
            i = 0 if v < -0.45 else 1 if v < 0.05 else 2 if v < 0.55 else 3
            cv.set(x, y, ramp[i], True)


def px(cv, pts, c):
    for x, y in pts:
        cv.set(x, y, c, True)



from make_monsters import tones, INK


def rp(code, extra=True):
    """기본색 하나에서 4단계(어두움→밝음) + 하이라이트 5번째."""
    c = hx(code) if isinstance(code, str) else code
    t = tones(c)
    return t + [tuple(int(v + (255 - v) * .6) for v in t[3])]


def E(cx, cy, rx, ry):
    return lambda x, y: ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1


def R(x0, y0, x1, y1):
    return lambda x, y: x0 <= x < x1 + 1 and y0 <= y < y1 + 1


def P(pts):
    def f(x, y):
        inside = False
        j = len(pts) - 1
        for i in range(len(pts)):
            xi, yi = pts[i]
            xj, yj = pts[j]
            if (yi > y) != (yj > y) and x < (xj - xi) * (y - yi) / (yj - yi) + xi:
                inside = not inside
            j = i
        return inside
    return f


def U(*ms):
    return lambda x, y: any(m(x, y) for m in ms)


def D(a, b):
    return lambda x, y: a(x, y) and not b(x, y)


def mir(pts):
    return [(32 - x, y) for x, y in pts]


def part(cv, mask, ramp, rim=-0.2, light=(-.55, -.75), levels=4):
    """마스크 영역을 셀 셰이딩. ramp 는 어두움→밝음 (4개 이상이면 앞 4개 + 마지막이 하이라이트)."""
    pts = [(x, y) for y in range(N) for x in range(N) if mask(x + .5, y + .5)]
    if not pts:
        return
    xs = [p[0] for p in pts]
    ys = [p[1] for p in pts]
    cx, cy = (min(xs) + max(xs) + 1) / 2, (min(ys) + max(ys) + 1) / 2
    rx, ry = max(1.0, (max(xs) - min(xs) + 1) / 2), max(1.0, (max(ys) - min(ys) + 1) / 2)
    for x, y in pts:
        nx, ny = (x + .5 - cx) / rx, (y + .5 - cy) / ry
        v = -(nx * light[0] + ny * light[1]) + rim * (1 - min(1, math.hypot(nx, ny)))
        i = 0 if v < -0.45 else 1 if v < 0.05 else 2 if v < 0.6 else 3
        cv.set(x, y, ramp[i], True)


def fill(cv, mask, c):
    for y in range(N):
        for x in range(N):
            if mask(x + .5, y + .5):
                cv.set(x, y, c, True)


def ln(cv, x0, y0, x1, y1, c):
    cv.line(x0, y0, x1, y1, c, True)


WHITE = (250, 250, 250)
DARK = hx("1e1424")


def eye(cv, x, y, kind="cute", col=WHITE, flip=1):
    """눈 하나 (x,y 는 중심). 깜빡이면 감은 눈."""
    if PH["blink"] and kind != "hollow":
        px(cv, [(x - 1, y), (x, y), (x + 1, y)], DARK)
        return
    if kind == "cute":
        fill(cv, R(x - 1, y - 2, x + 1, y + 2), DARK)
        px(cv, [(x - 1, y - 1), (x - 1, y)], WHITE)
        px(cv, [(x, y + 1)], hx("5a4a8a"))
    elif kind == "angry":
        fill(cv, R(x - 1, y - 1, x + 1, y + 1), col)
        px(cv, [(x, y)], DARK)
        px(cv, [(x - 2, y - 2 - (flip < 0)), (x - 1, y - 2 - (flip < 0)), (x, y - 2), (x + 1, y - 2 + (flip > 0)), (x + 2, y - 2 + (flip > 0))] if False else [(x - 1 * flip, y - 2), (x, y - 2), (x + 1 * flip, y - 1), (x + 2 * flip, y - 1)], DARK)
    elif kind == "glow":
        fill(cv, R(x - 1, y - 1, x + 1, y), tuple(int(v * .6) for v in col))
        px(cv, [(x - 1, y - 1), (x, y - 1), (x + 1, y - 1), (x, y)], col)
        px(cv, [(x, y - 1)], WHITE)
    elif kind == "slit":
        px(cv, [(x - 1, y), (x, y), (x + 1, y)], col)
        px(cv, [(x, y - 1), (x, y + 1)], DARK)
        px(cv, [(x, y)], DARK if False else col)
    elif kind == "hollow":
        fill(cv, R(x - 1, y - 1, x + 1, y + 1), DARK)
        px(cv, [(x, y)], col)


def mouth(cv, x, y, kind="grin", w=3):
    d = hx("3a1a2a")
    if kind == "grin":
        fill(cv, R(x - w, y, x + w, y + 1), d)
        px(cv, [(x - w + 1, y), (x - w + 3, y), (x + w - 1, y), (x + w - 3, y)], WHITE)
    elif kind == "fangs":
        ln(cv, x - w, y, x + w, y, d)
        px(cv, [(x - w + 1, y + 1), (x + w - 1, y + 1)], WHITE)
    elif kind == "smile":
        px(cv, [(x - 2, y), (x - 1, y + 1), (x, y + 1), (x + 1, y + 1), (x + 2, y)], d)
    elif kind == "tongue":
        ln(cv, x - w, y, x + w, y, d)
        fill(cv, R(x, y + 1, x + 1, y + 2), hx("f07088"))
    elif kind == "line":
        ln(cv, x - w, y, x + w, y, d)


def glow_dots(cv, pts, c):
    px(cv, pts, c)

def slime(m, base="5cc85a", angry=False):
    rr = rp(base)
    ramp = rr[:4]
    hi, white, ink, pink, mouth = rr[4], (250, 250, 250), hx("1e1424"), hx("ff9fb0"), hx("3a1a2a")
    cv = Canvas()
    cy = 20.0

    def prof(y):
        t = (y - 11.0) / 18.5
        if t < 0 or t > 1:
            return -1
        w = 13.2 * (1 - (1 - t) ** 2.3) ** 0.5
        if t > 0.82:
            w *= 1 - ((t - 0.82) / 0.18) ** 2 * 0.28
        return w

    def inside(x, y):
        w = prof(y)
        return (w > 0 and abs(x - 16) <= w) or ((x - 17) / 2.0) ** 2 + ((y - 10.2) / 2.6) ** 2 <= 1
    cel(cv, inside, 16.5, 21, 13, 11, ramp, rim=-0.25)
    # 바닥 그림자 쪽 한 줄 더 어둡게
    for x in range(N):
        if cv.px[29][x] is not None:
            cv.set(x, 29, ramp[0], True)
    # 광택
    px(cv, [(10, 15), (10, 16), (10, 17), (11, 14), (11, 15), (11, 16), (12, 13), (12, 14)], hi)
    px(cv, [(11, 15), (11, 16)], white)
    px(cv, [(14, 12), (15, 12)], hi)
    # 안쪽 배(밝은 아랫부분)
    for y in range(25, 28):
        for x in range(11, 23):
            if cv.px[y][x] is not None and cv.px[y][x] != ramp[0]:
                cv.set(x, y, ramp[2] if y == 25 else ramp[3] if y == 26 else ramp[2], True)
    # 얼굴
    blink = PH["blink"]
    for ex in (12, 20):
        if blink:
            px(cv, [(ex - 1, 21), (ex, 22), (ex + 1, 21)], ink)
        else:
            for y in range(19, 24):
                for x in (ex - 1, ex, ex + 1):
                    cv.set(x, y, ink, True)
            px(cv, [(ex - 1, 19), (ex + 1, 19), (ex - 1, 23), (ex + 1, 23)], cv.px[19][ex] if False else ramp[2])
            px(cv, [(ex - 1, 20), (ex - 1, 21)], white)
            px(cv, [(ex, 22)], hx("4a3a6a"))
    px(cv, [(9, 24), (10, 24), (22, 24), (23, 24)], pink)
    px(cv, [(15, 25), (16, 26), (17, 26), (18, 25)], mouth)
    return cv



def bat(m, col="9a6ad8", wcol="6a3fa8", belly="d8b8ff", ecol="fff3a0"):
    cv = Canvas()
    body, wing = rp(col), rp(wcol)
    f = PH["wing"] * 3
    for sd in (1, -1):
        pts = [(11, 16), (3, 9 + f), (0, 11 + f), (1, 15 + f), (3, 14 + f), (4, 18 + f // 2), (7, 17), (8, 21), (11, 20)]
        pts = pts if sd > 0 else mir(pts)
        part(cv, P(pts), wing, rim=-0.1)
        tip = (3, 9 + f) if sd > 0 else (29, 9 + f)
        for tx, ty in (tip, (1, 15 + f) if sd > 0 else (31, 15 + f)):
            ln(cv, 11 if sd > 0 else 21, 16, tx, ty, wing[0])
    part(cv, E(16, 20, 6, 6.5), body)
    part(cv, E(16, 22.5, 3.5, 3.5), rp(belly), rim=0)
    part(cv, P([(11, 15), (11, 8), (15, 13)]), body)
    part(cv, P(mir([(11, 15), (11, 8), (15, 13)])), body)
    fill(cv, P([(12, 14), (12, 10), (14, 13)]), hx("ff9fb0"))
    fill(cv, P(mir([(12, 14), (12, 10), (14, 13)])), hx("ff9fb0"))
    eye(cv, 13, 18, "slit", hx(ecol))
    eye(cv, 19, 18, "slit", hx(ecol))
    mouth(cv, 16, 22, "fangs", 2)
    fill(cv, R(12, 26, 13, 28), body[1])
    fill(cv, R(19, 26, 20, 28), body[1])
    return cv


def flame(m):
    cv = Canvas()
    body = rp("ff8a3d")
    fk = PH["flick"]
    # 불꽃 머리 (뒤)
    for i, (dx, h) in enumerate(((-5, 6), (0, 9), (5, 6))):
        hh = h + fk * (1 if i % 2 else -1)
        part(cv, P([(16 + dx - 3.5, 11), (16 + dx - 1, 11 - hh * .6), (16 + dx, 11 - hh), (16 + dx + 1.5, 11 - hh * .6), (16 + dx + 3.5, 11)]), rp("ff5a2a"), rim=0)
        fill(cv, P([(16 + dx - 1.5, 11), (16 + dx, 11 - hh * .65), (16 + dx + 1.5, 11)]), hx("ffd36a"))
    # 다리와 몸
    part(cv, R(11, 25, 14, 29), body, rim=0)
    part(cv, R(18, 25, 21, 29), body, rim=0)
    part(cv, E(16, 21, 7, 6.5), body)
    part(cv, R(9, 20, 23, 22), rp("5a2a1a"), rim=0)
    px(cv, [(16, 21), (15, 21), (17, 21)], hx("ffd36a"))
    # 팔
    part(cv, E(7.5, 20, 2.5, 4.5), body, rim=0)
    part(cv, E(24.5, 20, 2.5, 4.5), body, rim=0)
    # 머리
    part(cv, E(16, 13, 7, 6), body)
    eye(cv, 13, 12, "angry", hx("ffd36a"))
    eye(cv, 19, 12, "angry", hx("ffd36a"), -1)
    mouth(cv, 16, 16, "grin", 3)
    # 불똥
    px(cv, [(5 + fk, 11), (27 - fk, 9)], hx("ffd36a"))
    return cv


def yeti(m):
    cv = Canvas()
    body = rp("bfe8f5")
    # 발
    part(cv, E(11, 28, 3.5, 2), rp("9ad0ea"), rim=0)
    part(cv, E(21, 28, 3.5, 2), rp("9ad0ea"), rim=0)
    # 털 덩어리 몸(가장자리가 울퉁불퉁)
    part(cv, U(E(16, 19, 11, 9.5), E(8, 21, 3.5, 3.5), E(24, 21, 3.5, 3.5), E(10, 14, 4, 4), E(22, 14, 4, 4), E(16, 11, 6, 4)), body, rim=-0.15)
    # 귀
    part(cv, E(7, 9, 3, 3), body, rim=0)
    part(cv, E(25, 9, 3, 3), body, rim=0)
    fill(cv, E(7, 9, 1.5, 1.5), hx("9ad0ea"))
    fill(cv, E(25, 9, 1.5, 1.5), hx("9ad0ea"))
    # 눈 덮인 머리
    part(cv, U(E(16, 8, 8, 3.5), E(10, 10, 3, 2.5), E(22, 10, 3, 2.5), E(14, 11, 3, 2.5)), rp("f4fcff"), rim=0)
    # 배
    part(cv, E(16, 23, 6.5, 5), rp("e8f8ff"), rim=0)
    # 팔
    part(cv, E(5.5, 22, 2.8, 4.5), body, rim=0)
    part(cv, E(26.5, 22, 2.8, 4.5), body, rim=0)
    eye(cv, 12, 16, "cute")
    eye(cv, 20, 16, "cute")
    fill(cv, R(15, 18, 16, 19), hx("5a7a9a"))
    mouth(cv, 16, 20, "tongue", 2)
    px(cv, [(9, 19), (10, 19), (22, 19), (23, 19)], hx("ffb0c0"))
    return cv


def frog(m, col="4f9a3a", bel="c8e87a", angry=False):
    cv = Canvas()
    body = rp(col)
    belly = rp(bel)
    # 뒷다리
    part(cv, E(7, 25, 4.5, 4.5), body, rim=0)
    part(cv, E(25, 25, 4.5, 4.5), body, rim=0)
    part(cv, E(5, 28.5, 4, 1.5), body, rim=0)
    part(cv, E(27, 28.5, 4, 1.5), body, rim=0)
    # 몸
    part(cv, E(16, 22, 10.5, 7.5), body)
    part(cv, E(16, 24, 7, 5), belly, rim=0)
    # 머리와 큰 입
    part(cv, E(16, 16, 9.5, 6), body)
    # 튀어나온 눈
    for ex in (10, 22):
        part(cv, E(ex, 10.5, 4, 4), body, rim=0)
        fill(cv, E(ex, 10.5, 3, 3), hx("f4f0c0"))
        fill(cv, R(ex - 1, 9, ex + 1, 12), DARK)
        px(cv, [(ex - 1, 9)], WHITE)
    if PH["blink"]:
        for ex in (10, 22):
            fill(cv, R(ex - 3, 8, ex + 3, 11), body[2])
            px(cv, [(ex - 2, 11), (ex - 1, 11), (ex, 11), (ex + 1, 11), (ex + 2, 11)], DARK)
    px(cv, [(15, 14), (17, 14)], body[0])
    ln(cv, 8, 19, 24, 19, hx("2a4a2a"))
    px(cv, [(7, 18), (25, 18)], hx("2a4a2a"))
    fill(cv, R(14, 20, 17, 22), hx("f07088"))
    # 등 반점
    px(cv, [(9, 15), (10, 15), (22, 15), (23, 16), (13, 13), (19, 13)], body[0])
    return cv


def golem(m, st="a8825a", dk="7a5c3a", lv="ffb347", eyec="ffe07a"):
    cv = Canvas()
    stone = rp(st)
    dark = rp(dk)
    lava = hx(lv)
    part(cv, R(9, 24, 14, 29), dark, rim=0)
    part(cv, R(18, 24, 23, 29), dark, rim=0)
    part(cv, U(R(8, 12, 24, 26), R(6, 13, 9, 17), R(23, 13, 26, 17)), stone)
    # 어깨 바위
    part(cv, E(7, 14, 4, 3.5), dark, rim=0)
    part(cv, E(25, 14, 4, 3.5), dark, rim=0)
    # 팔과 주먹
    part(cv, R(3, 15, 7, 24), stone, rim=0)
    part(cv, R(25, 15, 29, 24), stone, rim=0)
    part(cv, E(5, 25, 3.5, 3), dark, rim=0)
    part(cv, E(27, 25, 3.5, 3), dark, rim=0)
    # 머리
    part(cv, R(10, 3, 22, 13), stone)
    part(cv, R(9, 5, 10, 11), dark, rim=0)
    part(cv, R(22, 5, 23, 11), dark, rim=0)
    # 균열(용암빛)
    for pts in (((16, 14), (14, 17), (15, 20), (13, 23)), ((20, 15), (22, 18), (21, 22)), ((12, 4), (13, 6), (12, 8))):
        for a, b in zip(pts, pts[1:]):
            ln(cv, a[0], a[1], b[0], b[1], lava)
    px(cv, [(16, 17), (21, 19)], hx("ffe07a"))
    eye(cv, 13, 8, "glow", hx(eyec))
    eye(cv, 19, 8, "glow", hx(eyec))
    ln(cv, 13, 11, 19, 11, DARK)
    return cv


def mimic(m):
    cv = Canvas()
    wood = rp("c9873a")
    metal = rp("a8b0c0")
    jaw = PH["wing"] * 0 + (2 if PH["flick"] > 0 else 0)
    # 다리
    part(cv, R(7, 27, 11, 29), rp("7a4a2a"), rim=0)
    part(cv, R(21, 27, 25, 29), rp("7a4a2a"), rim=0)
    # 아래 상자
    part(cv, R(5, 19, 26, 27), wood)
    part(cv, R(5, 19, 26, 20), rp("5a2a1a"), rim=0)
    for x in (8, 23):
        part(cv, R(x - 1, 19, x + 1, 27), metal, rim=0)
    # 입 안
    fill(cv, R(7, 19 - 0, 24, 21), hx("5a1a2a"))
    fill(cv, R(11, 20, 20, 22), hx("f07088"))
    for x in range(7, 25, 3):
        fill(cv, P([(x, 19), (x + 1.5, 22), (x + 3, 19)]), WHITE)
    # 위 뚜껑 (약간 열림)
    part(cv, U(R(5, 10 - jaw, 26, 18 - jaw), E(15.5, 11 - jaw, 10.5, 5)), wood)
    for x in (8, 23):
        part(cv, R(x - 1, 8 - jaw, x + 1, 18 - jaw), metal, rim=0)
    part(cv, R(13, 15 - jaw, 18, 18 - jaw), rp("f0c040"), rim=0)
    fill(cv, R(15, 16 - jaw, 16, 17 - jaw), DARK)
    # 눈
    eye(cv, 12, 13 - jaw, "cute")
    eye(cv, 20, 13 - jaw, "cute")
    # 혀
    px(cv, [(16, 22), (16, 23), (17, 24)], hx("f07088"))
    return cv


def ghoul(m):
    cv = Canvas()
    skin = rp("7a8a7a")
    cloth = rp("5a4a3a")
    sw = PH["sway"]
    # 다리
    part(cv, R(11, 24, 14, 29), skin, rim=0)
    part(cv, R(18, 24, 21, 29), skin, rim=0)
    # 허리천
    part(cv, P([(10, 21), (22, 21), (23, 27), (20, 25), (16, 28), (12, 25), (9, 27)]), cloth, rim=0)
    # 구부정한 몸통
    part(cv, E(16, 17, 7, 6.5), skin)
    for y in (15, 17, 19):
        ln(cv, 13, y, 19, y, skin[0])
    # 긴 팔과 손톱
    part(cv, P([(9, 13), (6, 14), (3 + sw, 25), (6 + sw, 26), (9, 18)]), skin, rim=0)
    part(cv, P([(23, 13), (26, 14), (29 - sw, 25), (26 - sw, 26), (23, 18)]), skin, rim=0)
    for x in (3, 4, 6):
        px(cv, [(x + sw, 26), (x + sw, 27)], WHITE)
    for x in (25, 27, 28):
        px(cv, [(x - sw, 26), (x - sw, 27)], WHITE)
    # 머리와 뾰족 귀
    part(cv, P([(8, 9), (4, 4), (11, 7)]), skin, rim=0)
    part(cv, P([(24, 9), (28, 4), (21, 7)]), skin, rim=0)
    part(cv, E(16, 9, 7, 6), skin)
    eye(cv, 13, 8, "hollow", hx("d8ff8a"))
    eye(cv, 19, 8, "hollow", hx("d8ff8a"))
    mouth(cv, 16, 12, "grin", 3)
    ln(cv, 11, 5, 13, 8, hx("5a2a3a"))
    ln(cv, 19, 14, 21, 17, hx("5a2a3a"))
    return cv


def wraith(m):
    cv = Canvas()
    robe = rp("8a7ac8")
    hood = rp("5a4a98")
    sw = PH["sway"]
    # 찢어진 아래 자락(흔들림)
    tail = [(8, 17), (24, 17), (26 + sw, 24), (23 + sw, 29), (20, 26), (17 - sw, 30), (14, 26), (10 - sw, 29), (7, 24)]
    part(cv, P(tail), robe)
    # 후드
    part(cv, U(E(16, 11, 8.5, 8), P([(7, 14), (25, 14), (24, 20), (8, 20)])), hood)
    fill(cv, E(16, 12, 5.5, 5), hx("14102a"))
    eye(cv, 13, 12, "glow", hx("c8a8ff"))
    eye(cv, 19, 12, "glow", hx("c8a8ff"))
    # 소매와 손(유령 불꽃)
    part(cv, P([(8, 19), (4, 23 + sw), (7, 24 + sw), (11, 21)]), robe, rim=0)
    part(cv, P([(24, 19), (28, 23 - sw), (25, 24 - sw), (21, 21)]), robe, rim=0)
    px(cv, [(4, 24 + sw), (3, 25 + sw), (28, 24 - sw), (29, 25 - sw)], hx("c8a8ff"))
    px(cv, [(16, 5), (16, 3 - PH["flick"])], hx("c8a8ff"))
    return cv


def steam(m):
    cv = Canvas()
    b = rp("d8e8f0")
    fk = PH["flick"]
    # 위로 피어오르는 김
    for dx, h in ((-6, 5), (0, 7), (6, 5)):
        part(cv, E(16 + dx, 8 - fk * (1 if dx else -1), 3.2, h * .6 + 1), rp("f0f8ff"), rim=0)
    part(cv, U(E(16, 18, 10.5, 9), E(8, 21, 4, 4), E(24, 21, 4, 4)), b)
    part(cv, U(E(10, 27, 4, 2.5), E(16, 27, 4, 2.8), E(22, 27, 4, 2.5)), b, rim=0)
    part(cv, E(16, 21, 6, 5), rp("ffffff"), rim=0)
    eye(cv, 12, 17, "cute")
    eye(cv, 20, 17, "cute")
    mouth(cv, 16, 22, "smile")
    px(cv, [(9, 20), (10, 20), (22, 20), (23, 20)], hx("ffc0d0"))
    px(cv, [(6, 11 + fk), (26, 12 - fk)], hx("ffffff"))
    return cv


def vampire(m):
    cv = bat(m, "8a2a4a", "5a1a3a", "e8c8d0", "ff5a7a")
    # 망토 깃과 이빨
    cape = rp("c02a4a")
    part(cv, P([(10, 23), (22, 23), (21, 27), (16, 29), (11, 27)]), cape, rim=0)
    part(cv, P([(10, 22), (16, 25), (10, 26)]), rp("f0e0e8"), rim=0)
    part(cv, P([(22, 22), (16, 25), (22, 26)]), rp("f0e0e8"), rim=0)
    fill(cv, R(15, 24, 17, 25), hx("e5484d"))
    return cv


def magmaslime(m):
    cv = slime(m, "ff6a3d")
    lava = hx("ffd36a")
    for a, b in (((16, 14), (14, 18)), ((14, 18), (16, 22)), ((22, 17), (21, 21)), ((10, 22), (12, 26))):
        ln(cv, a[0], a[1], b[0], b[1], lava)
    fk = PH["flick"]
    for dx, h in ((-3, 6), (1, 9), (5, 6)):
        part(cv, P([(16 + dx - 2.5, 11), (16 + dx, 11 - h - fk), (16 + dx + 2.5, 11)]), rp("ff5a2a"), rim=0)
        fill(cv, P([(16 + dx - 1, 11), (16 + dx, 11 - h * .6 - fk), (16 + dx + 1, 11)]), hx("ffe07a"))
    return cv


def frostbat(m):
    cv = bat(m, "8fd8ff", "5aa8d8", "e8f8ff", "ffffff")
    for dx, h in ((-3, 5), (0, 7), (3, 5)):
        part(cv, P([(16 + dx - 1.5, 13), (16 + dx, 13 - h), (16 + dx + 1.5, 13)]), rp("dff6ff"), rim=0)
    px(cv, [(5, 12), (27, 12), (3, 18), (29, 18)], WHITE)
    return cv


def moss(m):
    cv = golem(m, "5f8f4a", "3f6a38", "7bd05a", "d8ff8a")
    mo = rp("5fbf50")
    part(cv, U(E(12, 5, 4, 2), E(19, 6, 4, 2.4), E(10, 15, 3, 2), E(23, 22, 3.5, 2.2)), mo, rim=0)
    for x, y in ((9, 4), (14, 3), (21, 5), (8, 14)):
        px(cv, [(x, y), (x, y - 1)], hx("8fe070"))
    for sd in (1, -1):
        part(cv, P([(16 + sd * 4, 4), (16 + sd * 7, -1 if False else 0), (16 + sd * 6, 5)]), rp("e8e0be"), rim=0)
    return cv


def toxfrog(m):
    cv = frog(m, "6adf6a", "d8ff8a")
    pu = hx("c06aff")
    px(cv, [(9, 15), (10, 15), (22, 15), (23, 16), (13, 13), (19, 13), (7, 23), (8, 23), (25, 23), (16, 24)], pu)
    for x in (10, 14, 18, 22):
        fill(cv, P([(x - 1.5, 13), (x, 10), (x + 1.5, 13)]), rp("c06aff")[2]) if False else None
    return cv


def beast(m, fur, belly, mane, eyec, fire=True):
    cv = Canvas()
    f, bl = rp(fur), rp(belly)
    fk = PH["flick"]
    sw = PH["sway"]
    # 꼬리
    if fire:
        part(cv, P([(6, 20), (1, 16 - sw), (0, 10 - sw), (4, 14), (8, 17)]), rp("ff5a2a"), rim=0)
        fill(cv, P([(5, 17), (2, 13 - sw), (2, 11 - sw), (5, 15)]), hx("ffd36a"))
    else:
        part(cv, E(4, 17 - sw, 3.5, 6.5), rp("e8f8ff"), rim=0)
    # 먼 쪽 다리
    part(cv, R(8, 24, 10, 29), rp(fur)[:4], rim=0)
    part(cv, R(20, 25, 22, 29), rp(fur)[:4], rim=0)
    # 몸통과 가슴
    part(cv, U(E(13, 20, 9.5, 6.2), E(20, 18.5, 5.5, 6.5)), f)
    part(cv, E(15, 24, 6, 2.6), bl, rim=0)
    # 가까운 다리 + 발톱
    part(cv, R(5, 24, 8, 29), f, rim=0)
    part(cv, R(16, 24, 19, 29), f, rim=0)
    for x in (5, 6, 7, 16, 17, 18):
        px(cv, [(x, 29)], WHITE) if x in (5, 7, 16, 18) else None
    # 갈기
    for i in range(5):
        x = 9 + i * 3
        h = 5 + (i % 3) + (fk if i % 2 else -fk)
        if fire:
            part(cv, P([(x - 2, 15), (x + .5, 14 - h), (x + 3, 15)]), rp("ff5a2a"), rim=0)
            fill(cv, P([(x - .5, 15), (x + .5, 14 - h * .55), (x + 1.5, 15)]), hx("ffd36a"))
        else:
            part(cv, P([(x - 1.8, 15), (x + .5, 14 - h), (x + 2.8, 15)]), rp("dff6ff"), rim=0)
    # 머리, 주둥이, 귀
    part(cv, P([(22, 10), (21, 3), (26, 8)]), f, rim=0)
    part(cv, E(24.5, 14, 5.5, 5), f)
    part(cv, P([(26, 12), (31, 14), (31, 18), (25, 19)]), f)
    fill(cv, R(26, 18, 30, 18), hx("3a1a2a"))
    px(cv, [(27, 19), (30, 19)], WHITE)
    px(cv, [(31, 14), (30, 14)], DARK)
    eye(cv, 25, 12, "angry", hx(eyec))
    ln(cv, 20, 17, 22, 21, hx("5a2a3a") if fire else hx("5a7a9a"))
    return cv


def inferno(m):
    cv = beast(m, "ff5a2a", "ffb347", "fire", "ffe07a", True)
    lava = hx("ffd36a")
    for a, b in (((9, 18), (11, 21)), ((11, 21), (10, 24)), ((15, 17), (17, 20))):
        ln(cv, a[0], a[1], b[0], b[1], lava)
    for x in (10, 14, 18):  # 등 뼈 가시
        fill(cv, P([(x - 1, 15), (x, 12), (x + 1, 15)]), hx("e8e0be"))
    return cv


def frostwolf(m):
    return beast(m, "b8e8ff", "f4fcff", "ice", "8fd8ff", False)


def bogking(m):
    cv = frog(m, "3f7a30", "a8d05a")
    gold = rp("f7c23c")
    # 사나운 눈썹
    for ex, sd in ((10, 1), (22, -1)):
        ln(cv, ex - 3 * sd, 6 if sd > 0 else 7, ex + 3 * sd, 8 if sd > 0 else 6, DARK) if False else None
    ln(cv, 6, 7, 13, 9, DARK)
    ln(cv, 26, 7, 19, 9, DARK)
    # 왕관
    part(cv, P([(10, 8), (10, 2), (13, 5), (16, 0), (19, 5), (22, 2), (22, 8)]), gold, rim=0)
    px(cv, [(16, 4), (11, 5), (21, 5)], hx("e5484d"))
    # 엄니
    fill(cv, P([(9, 19), (8, 14), (11, 19)]), hx("f4f0d8"))
    fill(cv, P([(23, 19), (24, 14), (21, 19)]), hx("f4f0d8"))
    px(cv, [(5, 16), (6, 16), (26, 16), (27, 16), (4, 18), (28, 18)], hx("8fe070"))
    # 망토 자락
    part(cv, P([(6, 24), (2, 29), (8, 29)]), rp("8a1a3a"), rim=0)
    part(cv, P([(26, 24), (30, 29), (24, 29)]), rp("8a1a3a"), rim=0)
    return cv


def glacier(m):
    cv = golem(m, "9ad0ea", "5aa0c8", "dff6ff", "8fd8ff")
    ice = rp("dff6ff")
    for x, h in ((6, 6), (10, 8), (22, 8), (26, 6)):
        part(cv, P([(x - 2, 14), (x, 14 - h), (x + 2, 14)]), ice, rim=0)
    part(cv, U(E(16, 4, 7, 2.5), E(11, 6, 3, 2), E(21, 6, 3, 2)), rp("f4fcff"), rim=0)
    for x, h in ((12, 5), (16, 7), (20, 5)):
        fill(cv, P([(x - 1.5, 4), (x, 4 - h * .6), (x + 1.5, 4)]), hx("dff6ff"))
    return cv


def treasuregolem(m):
    cv = golem(m, "d9b24a", "9a7a2a", "ffe07a", "ffffff")
    for (x, y, c) in ((11, 15, "e5484d"), (20, 14, "3fa0ff"), (15, 21, "3fd070"), (22, 21, "e5484d"), (10, 22, "3fa0ff")):
        fill(cv, R(x - 1, y - 1, x + 1, y + 1), hx(c))
        px(cv, [(x - 1, y - 1)], WHITE)
    part(cv, P([(10, 3), (10, -3 + 0), (13, 1), (16, -3 + 0), (19, 1), (22, -3 + 0), (22, 3)]), rp("f7c23c"), rim=0) if False else None
    part(cv, P([(11, 3), (11, 0), (13, 2), (16, -1 + 1), (19, 2), (21, 0), (21, 3)]), rp("f7c23c"), rim=0)
    px(cv, [(3, 28), (4, 28), (27, 28), (28, 27), (29, 28)], hx("f7c23c"))
    return cv


def storm(m):
    cv = Canvas()
    cl = rp("aab8ff")
    dk = rp("6a78c8")
    sw = PH["sway"]
    fk = PH["flick"]
    # 회오리 아래 몸
    for i, (y, w) in enumerate(((19, 9), (22, 7), (25, 5), (28, 3))):
        part(cv, E(16 + sw * (i % 2 * 2 - 1), y, w, 2.6), dk if i % 2 else cl, rim=0)
    # 구름 머리/어깨
    part(cv, U(E(16, 13, 9, 6), E(9, 15, 4.5, 4), E(23, 15, 4.5, 4), E(12, 9, 4, 3.5), E(20, 9, 4, 3.5)), cl)
    # 뿔
    part(cv, P([(10, 8), (8, 2), (13, 6)]), rp("e8e0be"), rim=0)
    part(cv, P([(22, 8), (24, 2), (19, 6)]), rp("e8e0be"), rim=0)
    eye(cv, 13, 13, "glow", hx("ffffaa"))
    eye(cv, 19, 13, "glow", hx("ffffaa"))
    mouth(cv, 16, 17, "grin", 3)
    # 번개
    bolt = [(0, 0), (3, 4), (1, 4), (4, 9), (-1, 5), (1, 5), (-2, 0)]
    for ox, oy, on in ((2, 12, True), (27, 11, fk >= 0)):
        if on:
            fill(cv, P([(ox + x * .8, oy + y * .9) for x, y in bolt]), hx("ffff88"))
    return cv


def count(m):
    cv = Canvas()
    cape = rp("6a1a3a")
    coat = rp("2a2038")
    skin = rp("e8d8e0")
    sw = PH["sway"]
    # 망토(뒤)
    part(cv, P([(16, 8), (4, 14), (1 + sw, 29), (31 - sw, 29), (28, 14)]), cape)
    # 다리, 코트
    part(cv, R(12, 25, 15, 29), rp("14101e"), rim=0)
    part(cv, R(17, 25, 20, 29), rp("14101e"), rim=0)
    part(cv, P([(10, 14), (22, 14), (23, 26), (9, 26)]), coat)
    part(cv, P([(14, 14), (18, 14), (16, 24)]), rp("f0e8f0"), rim=0)
    px(cv, [(16, 18), (16, 21)], hx("e5484d"))
    # 높은 칼라
    part(cv, P([(8, 5), (8, 14), (13, 14)]), rp("a8284a"), rim=0)
    part(cv, P([(24, 5), (24, 14), (19, 14)]), rp("a8284a"), rim=0)
    # 팔
    part(cv, R(6, 15, 9, 25), coat, rim=0)
    part(cv, R(23, 15, 26, 25), coat, rim=0)
    fill(cv, R(6, 25, 9, 27), skin[2])
    fill(cv, R(23, 25, 26, 27), skin[2])
    # 머리
    part(cv, E(16, 9, 5.2, 6), skin)
    part(cv, U(E(16, 4.5, 6, 3), P([(10, 6), (16, 10), (22, 6)])), rp("1a1428"), rim=0)
    px(cv, [(9, 9), (23, 9)], skin[2])
    part(cv, P([(10, 10), (7, 6), (12, 8)]), skin, rim=0)
    part(cv, P([(22, 10), (25, 6), (20, 8)]), skin, rim=0)
    eye(cv, 14, 9, "slit", hx("ff5a7a"))
    eye(cv, 18, 9, "slit", hx("ff5a7a"))
    mouth(cv, 16, 13, "fangs", 1)
    return cv


def dragon(m, col, belly, wcol, eyec, horn="e8e0be", tail_fire=False, big=False, crown=False, cape=None, spikec=None):
    cv = Canvas()
    b, bl, w = rp(col), rp(belly), rp(wcol)
    f = PH["wing"] * 3
    fk = PH["flick"]
    sw = PH["sway"]
    sc = 1.0 if not big else 1.12
    # 망토(맨 뒤)
    if cape:
        part(cv, P([(9, 14), (21, 14), (24, 29), (4, 29)]), rp(cape), rim=0)
    # 날개
    wp = [(14, 18), (11, 7 + f // 2), (2, 2 + f), (5, 8 + f), (3, 13 + f), (8, 12 + f // 2), (7, 17), (11, 15)]
    part(cv, P(wp), w, rim=-0.1)
    for tx, ty in ((2, 2 + f), (5, 8 + f), (3, 13 + f), (7, 17)):
        ln(cv, 13, 16, tx, ty, w[0])
    # 꼬리
    part(cv, P([(8, 20), (3, 21 + sw), (0, 17 + sw), (2, 16 + sw), (4, 19), (9, 17)]), b, rim=0)
    if tail_fire:
        part(cv, P([(0, 17 + sw), (-1 + 1, 13 + sw), (3, 16 + sw)]), rp("ff5a2a"), rim=0)
        fill(cv, P([(1, 16 + sw), (1, 14 + sw - fk), (3, 16 + sw)]), hx("ffd36a"))
    else:
        part(cv, P([(0, 17 + sw), (-1 + 1, 14 + sw), (4, 17 + sw)]), rp(spikec or belly), rim=0)
    # 다리
    part(cv, R(8, 24, 11, 29), b, rim=0)
    part(cv, R(17, 25, 20, 29), b, rim=0)
    for x in (8, 10, 17, 19):
        px(cv, [(x, 29)], WHITE)
    # 몸통, 배
    part(cv, E(14, 20.5, 8.8, 6.8), b)
    part(cv, E(15, 24, 7, 3), bl, rim=0)
    for y in (23, 24, 25):
        ln(cv, 9, y, 21, y, bl[1]) if y == 24 else None
    # 비늘 질감
    for y in range(14, 28):
        for x in range(4, 24):
            if cv.px[y][x] == b[2] and (x * 2 + y) % 5 == 0:
                cv.set(x, y, b[1], True)
    # 등 가시
    sp = rp(spikec or horn)
    for x in (9, 12, 15, 18):
        fill(cv, P([(x - 1.2, 14.5), (x, 11.5 - (1 if big else 0)), (x + 1.2, 14.5)]), sp[2])
    # 목과 머리
    part(cv, P([(17, 18), (20, 8), (25, 9), (22, 21)]), b)
    part(cv, E(23.5, 8.3, 4.8, 3.9), b)
    part(cv, P([(26, 6.5), (30.5, 8), (30.5, 12), (25, 12)]), b)
    fill(cv, R(26, 11, 30, 11), hx("3a1a2a"))
    px(cv, [(27, 12), (29, 12)], WHITE)
    px(cv, [(30, 8), (29, 8)], DARK)
    # 뿔
    hc = rp(horn)
    part(cv, P([(22, 6), (17, 0 if big else 2), (24, 5)]), hc, rim=0)
    part(cv, P([(24, 5), (21, -1 if False else 1), (27, 5)]), hc, rim=0) if big else None
    # 눈
    eye(cv, 26, 7, "slit" if not big else "glow", hx(eyec))
    # 왕관
    if crown:
        part(cv, P([(20, 5), (20, 1), (22, 3), (24, 0), (26, 3), (28, 1), (28, 5)]), rp("f7c23c"), rim=0)
        px(cv, [(24, 2)], hx("e5484d"))
    return cv


def drake(m):
    cv = dragon(m, "ff8a1a", "ffd890", "ff5a2a", "ffe07a", tail_fire=True)
    for i, (x, y) in enumerate(((7, 17), (4, 14), (9, 10))):
        pass
    px(cv, [(31, 12), (32 - 1, 13)], hx("ffd36a"))
    return cv


def overdragon(m):
    cv = dragon(m, "553090", "9a6ad0", "7a3ac0", "ff3a5a", horn="d8c8e8", big=True, spikec="9a6ae8")
    px(cv, [(8, 21), (11, 18), (14, 22), (17, 19)], hx("9a6ae8"))
    return cv


def abyss(m):
    cv = dragon(m, "2a1a50", "6a3ab0", "5a2ac0", "ff3a5a", horn="b09ae8", big=True, crown=True, cape="2a1050", spikec="7a2aff")
    fk = PH["flick"]
    px(cv, [(3, 8 + fk), (28, 17 - fk), (6, 26), (30, 22 + fk), (12, 4 - fk)], hx("7a2aff"))
    return cv


def phoenix(m):
    cv = Canvas()
    f = PH["wing"] * 2
    fk = PH["flick"]
    red, org, yel = rp("ff5a2a"), rp("ffb03a"), rp("ffe07a")
    # 꼬리 깃털(뒤)
    for dx, ln_ in ((-4, 28), (0, 30), (4, 28)):
        part(cv, P([(16 + dx - 2.5, 22), (16 + dx * 1.6, ln_ + fk * (1 if dx else -1) * 0), (16 + dx + 2.5, 22)]), red if dx else org, rim=0)
    # 날개 (불꽃 깃털)
    for sd in (1, -1):
        pts = [(16 + sd * 4, 14), (16 + sd * 14, 3 + f), (16 + sd * 15, 8 + f), (16 + sd * 11, 8 + f), (16 + sd * 13, 13 + f // 2), (16 + sd * 9, 13), (16 + sd * 10, 18), (16 + sd * 4, 19)]
        part(cv, P(pts), red, rim=-0.1)
        part(cv, P([(16 + sd * 4, 15), (16 + sd * 12, 6 + f), (16 + sd * 9, 12), (16 + sd * 4, 18)]), org, rim=0)
        fill(cv, P([(16 + sd * 4, 16), (16 + sd * 9, 9 + f // 2), (16 + sd * 7, 14), (16 + sd * 4, 18)]), hx("ffe07a"))
    # 몸
    part(cv, E(16, 18, 5.5, 7.5), org)
    part(cv, E(16, 20, 3, 4.5), yel, rim=0)
    # 머리와 볏
    part(cv, E(16, 10, 4.5, 4.2), org)
    for dx, h in ((-3, 4), (0, 6), (3, 4)):
        part(cv, P([(16 + dx - 1.5, 7), (16 + dx, 7 - h - fk), (16 + dx + 1.5, 7)]), red, rim=0)
    fill(cv, P([(14.5, 7), (16, 3 - fk), (17.5, 7)]), hx("ffe07a"))
    part(cv, P([(14, 11), (16, 14), (18, 11)]), rp("ffd36a"), rim=0)
    eye(cv, 13, 9, "glow", hx("fff3a0"))
    eye(cv, 19, 9, "glow", hx("fff3a0"))
    # 광륜
    for a in range(0, 360, 12):
        cv.set(round(16 + math.cos(math.radians(a)) * 7), round(2 + math.sin(math.radians(a)) * 1.6), hx("fff3a0"), True)
    # 발
    px(cv, [(14, 26), (14, 27), (18, 26), (18, 27)], hx("5a3a1a"))
    return cv


def reaper(m):
    cv = Canvas()
    robe, hood = rp("6a4a9a"), rp("3a2a5a")
    sw = PH["sway"]
    # 낫 (뒤)
    ln(cv, 27, 5, 27, 29, hx("4a3020"))
    ln(cv, 28, 5, 28, 29, hx("2a1a14"))
    part(cv, P([(27, 3), (20, 2), (14, 6), (13, 9), (18, 6), (24, 6), (28, 8)]), rp("d8e0f0"), rim=0)
    fill(cv, P([(26, 4), (21, 3.5), (16, 6), (21, 5), (26, 6)]), hx("ffffff"))
    # 찢어진 도포
    part(cv, P([(7, 16), (23, 16), (25 + sw, 25), (22 + sw, 29), (19, 26), (16 - sw, 30), (13, 26), (9 - sw, 29), (6, 25)]), robe)
    # 후드
    part(cv, U(E(16, 10, 8, 7.5), P([(7, 13), (25, 13), (24, 19), (8, 19)])), hood)
    # 해골 얼굴
    part(cv, E(16, 11.5, 4.8, 5), rp("e8e0d0"), rim=0)
    fill(cv, R(11, 9, 14, 12), hx("1a1020"))
    fill(cv, R(18, 9, 21, 12), hx("1a1020"))
    eye(cv, 12, 10, "glow", hx("ff5a7a"))
    eye(cv, 20, 10, "glow", hx("ff5a7a"))
    px(cv, [(16, 13)], hx("3a2a2a"))
    for x in (13, 15, 17, 19):
        px(cv, [(x, 15)], hx("3a2a2a"))
    # 소매와 해골 손
    part(cv, P([(8, 18), (4, 22), (7, 24), (11, 21)]), robe, rim=0)
    part(cv, P([(24, 18), (26, 20), (27, 24), (23, 22)]), robe, rim=0)
    px(cv, [(4, 24), (5, 24), (6, 24), (27, 24)], hx("e8e0d0"))
    px(cv, [(16, 3 - PH["flick"]), (16, 4 - PH["flick"])], hx("b08aff"))
    return cv


def deathknight(m):
    cv = Canvas()
    steel, dk = rp("4a5a8a"), rp("2a3558")
    cyan = hx("8fd8ff")
    sw = PH["sway"]
    # 망토
    part(cv, P([(9, 12), (23, 12), (26, 29), (6, 29)]), rp("1a2548"), rim=0)
    # 대낫 (오른쪽)
    ln(cv, 28, 4, 28, 29, hx("3a4a6a"))
    part(cv, P([(28, 2), (22, 1), (17, 5), (16, 8), (21, 5), (27, 5)]), rp("c8e8ff"), rim=0)
    # 다리
    part(cv, R(11, 23, 15, 29), steel, rim=0)
    part(cv, R(17, 23, 21, 29), steel, rim=0)
    part(cv, R(10, 28, 15, 29), dk, rim=0)
    part(cv, R(17, 28, 22, 29), dk, rim=0)
    # 흉갑
    part(cv, P([(10, 13), (22, 13), (21, 24), (11, 24)]), steel)
    ln(cv, 16, 14, 16, 23, dk[0])
    fill(cv, E(16, 18, 2, 2), cyan)
    part(cv, R(10, 22, 22, 24), dk, rim=0)
    # 어깨 갑옷 + 고드름
    for sd, cx in ((-1, 8), (1, 24)):
        part(cv, E(cx, 14, 4, 3.5), steel, rim=0)
        part(cv, P([(cx - 1.5, 16), (cx, 20), (cx + 1.5, 16)]), rp("dff6ff"), rim=0)
        part(cv, P([(cx - 2, 12), (cx, 6), (cx + 2, 12)]), rp("dff6ff"), rim=0)
    # 팔
    part(cv, R(4, 16, 7, 24), steel, rim=0)
    part(cv, R(25, 16, 28, 24), steel, rim=0) if False else None
    # 투구
    part(cv, U(E(16, 8, 6, 6.5), R(10, 8, 22, 14)), steel)
    fill(cv, R(12, 8, 20, 11), hx("0e1426"))
    eye(cv, 14, 9, "glow", cyan)
    eye(cv, 18, 9, "glow", cyan)
    part(cv, P([(11, 5), (8, -1 if False else 0), (13, 3)]), rp("dff6ff"), rim=0)
    part(cv, P([(21, 5), (24, 0), (19, 3)]), rp("dff6ff"), rim=0)
    px(cv, [(16, 1 - PH["flick"] if False else 1)], cyan)
    return cv


def witch(m):
    cv = Canvas()
    robe, skin = rp("7a3a9a"), rp("8ad06a")
    fk = PH["flick"]
    glow = hx("8aff6a")
    # 로브 (뒤)
    part(cv, P([(9, 16), (23, 16), (26, 28), (6, 28)]), robe)
    # 솥
    part(cv, U(E(16, 25, 9, 4.5), R(7, 22, 25, 25)), rp("2a2a38"))
    part(cv, E(16, 22, 8.5, 2.2), rp("4aff6a"), rim=0)
    px(cv, [(12 + fk, 21), (19 - fk, 22), (16, 20 - fk)], hx("d8ffb0"))
    for bx, by in ((11, 18 - fk), (21, 17 + fk), (16, 15 - fk)):
        px(cv, [(bx, by)], glow)
    px(cv, [(8, 24), (24, 24)], hx("5a5a70"))
    part(cv, R(9, 28, 12, 29), hx("1a1a24") and rp("1a1a24"), rim=0)
    part(cv, R(20, 28, 23, 29), rp("1a1a24"), rim=0)
    # 팔 (솥을 휘젓는)
    part(cv, P([(10, 17), (7, 21 + fk), (10, 22), (13, 18)]), robe, rim=0)
    part(cv, P([(22, 17), (26, 19), (24, 21), (20, 18)]), robe, rim=0)
    fill(cv, R(6, 21 + fk, 8, 22 + fk), skin[2])
    # 머리
    part(cv, E(16, 11.5, 5, 5), skin)
    part(cv, P([(15, 12), (17, 12), (16, 16)]), skin, rim=0) if False else None
    px(cv, [(16, 13), (16, 14)], skin[3])
    # 모자
    part(cv, E(16, 8, 9.5, 2), rp("3a1a58"), rim=0)
    part(cv, P([(11, 8), (15, -1 if False else 0), (20, 1), (21, 8)]), rp("3a1a58"))
    fill(cv, R(11, 6, 21, 7), rp("e5484d")[2])
    px(cv, [(17, 0), (18, 0)], rp("3a1a58")[2])
    eye(cv, 14, 11, "glow", glow)
    eye(cv, 19, 11, "glow", glow)
    mouth(cv, 16, 15, "grin", 2)
    # 머리카락
    fill(cv, R(10, 11, 11, 15), rp("e8e8e8")[2])
    fill(cv, R(21, 11, 22, 15), rp("e8e8e8")[2])
    return cv


def titan(m):
    cv = golem(m, "c8502a", "7a2a1a", "ffd36a", "ffe07a")
    fk = PH["flick"]
    horn = rp("e8e0be")
    part(cv, P([(11, 5), (5, -1 if False else 0), (9, 1), (13, 4)]), horn, rim=0)
    part(cv, P([(21, 5), (27, 0), (23, 1), (19, 4)]), horn, rim=0)
    for x in (9, 12, 20, 23):
        fill(cv, P([(x - 1.5, 13), (x, 9), (x + 1.5, 13)]), hx("5a1a10"))
    for dx, h in ((-2, 4), (2, 5)):
        part(cv, P([(16 + dx - 1.5, 4), (16 + dx, 4 - h - fk), (16 + dx + 1.5, 4)]), rp("ff5a2a"), rim=0)
    px(cv, [(7, 26), (7, 28), (25, 27)], hx("ffd36a"))
    return cv


def hoarder(m):
    cv = mimic(m)
    # 금빛 상자 위에 쏟아지는 금화
    gold = hx("f7c23c")
    part(cv, U(E(9, 9, 3, 2), E(23, 9, 3, 2), E(16, 8, 4, 2.5)), rp("f7c23c"), rim=0)
    px(cv, [(9, 8), (16, 7), (23, 8), (12, 5), (20, 6)], hx("fff3a0"))
    sp = PH["flick"]
    px(cv, [(4, 8 + sp), (28, 11 - sp), (6, 3), (27, 5)], hx("fff3a0"))
    return cv


def fairy(m):
    cv = Canvas()
    f = PH["wing"]
    wc = rp("fff3a0")
    # 날개 4장
    for sd in (1, -1):
        part(cv, P([(16 + sd * 3, 15), (16 + sd * 13, 6 + f), (16 + sd * 12, 14), (16 + sd * 3, 18)]), wc, rim=0)
        part(cv, P([(16 + sd * 3, 18), (16 + sd * 10, 18 + f), (16 + sd * 8, 24), (16 + sd * 3, 21)]), rp("d8ffb0"), rim=0)
    # 몸/치마
    part(cv, P([(13, 18), (19, 18), (22, 25), (10, 25)]), rp("5cc85a"))
    part(cv, E(16, 17.5, 3.2, 3.5), rp("ffe0b8"), rim=0)
    px(cv, [(13, 26), (13, 27), (13, 28), (19, 26), (19, 27), (19, 28)], hx("ffe0b8"))
    # 머리
    part(cv, E(16, 11, 6, 6), rp("ffe0b8"))
    part(cv, U(E(16, 7, 7, 3.5), R(9, 7, 11, 14), R(21, 7, 23, 14)), rp("f3e27a"), rim=0)
    eye(cv, 13, 11, "cute")
    eye(cv, 19, 11, "cute")
    mouth(cv, 16, 15, "smile")
    px(cv, [(11, 14), (21, 14)], hx("ffb0b8"))
    # 광륜, 지팡이 별
    for a in range(0, 360, 20):
        cv.set(round(16 + math.cos(math.radians(a)) * 6), round(2 + math.sin(math.radians(a)) * 1.3), hx("fff3a0"), True)
    px(cv, [(27, 20 + PH["flick"]), (26, 21 + PH["flick"]), (28, 21 + PH["flick"]), (27, 22 + PH["flick"])], hx("fff3a0"))
    return cv


HAND = {"mon_drake": drake, "mon_overdragon": overdragon, "mon_abyss": abyss, "mon_phoenix": phoenix, "mon_reaper": reaper, "mon_deathknight": deathknight, "mon_witch": witch, "mon_titan": titan, "mon_hoarder": hoarder, "mon_fairy": fairy, "mon_inferno": inferno, "mon_frostwolf": frostwolf, "mon_bogking": bogking, "mon_glacier": glacier, "mon_treasuregolem": treasuregolem, "mon_storm": storm, "mon_count": count, "mon_ghoul": ghoul, "mon_wraith": wraith, "mon_steam": steam, "mon_vampire": vampire, "mon_magmaslime": magmaslime, "mon_frostbat": frostbat, "mon_moss": moss, "mon_toxfrog": toxfrog, "mon_slime": slime, "mon_bat": bat, "mon_flame": flame, "mon_yeti": yeti, "mon_frog": frog, "mon_golem": golem, "mon_mimic": mimic}
