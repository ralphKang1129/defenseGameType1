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


def slime(m):
    ramp = [hx("2a6b3a"), hx("3c9a4a"), hx("5cc85a"), hx("8fe676")]
    hi, white, ink, pink, mouth = hx("e4ffd0"), (250, 250, 250), hx("1e1424"), hx("ff9fb0"), hx("3a1a2a")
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


HAND = {"mon_slime": slime}
