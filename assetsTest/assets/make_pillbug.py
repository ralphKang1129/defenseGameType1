"""귀여운 콩벌레 (128x128). 실행: python3 make_pillbug.py
걷는 모습(4프레임)과 동그랗게 만 모습. 둥근 갑옷 판을 구 모양 명암으로 칠한다. 오른쪽을 본다, 바닥 y=118."""
import math
from make_assets import ROOT, save_png

S = 128
OUT = ROOT / "dinos"
INK = (30, 20, 36)


def hx(c):
    return tuple(int(c[i:i + 2], 16) for i in (0, 2, 4))


def ramp(codes):
    return [hx(c) for c in codes.split()]


SHELL = ramp("27345e 3d5694 5a7cc2 86a6e6 bcd6ff")      # 푸른 갑옷
SHELL2 = ramp("2c2d5e 46489a 6468c8 8c92ec c4caff")      # 교차 판(살짝 보랏빛)
SKIN = ramp("9a6a5a c88e74 efb894 ffd7b4 fff0dc")        # 얼굴·다리
BLUSH = hx("ff8ca0")
LIGHT = (-0.5, -0.65, 0.58)


def lambert(nx, ny, nz):
    ll = math.sqrt(sum(v * v for v in LIGHT))
    return max(0.0, (nx * LIGHT[0] + ny * LIGHT[1] + nz * LIGHT[2]) / ll)


def tone(l, steps=5, lo=0.1, hi=0.95):
    return max(0, min(steps - 1, int((l - lo) / (hi - lo) * steps)))


class Img:
    def __init__(self):
        self.px = {}

    def dot(self, x, y, c):
        if 0 <= x < S and 0 <= y < S:
            self.px[(x, y)] = c

    def dome(self, cx, cy, rx, ry, ramp_, flat_bottom=True, plates=None, fn=None):
        """반타원 돔. plates=[(x0,x1)...] 이 있으면 판마다 번갈아 색과 겹침 그림자를 준다."""
        for y in range(S):
            for x in range(S):
                dx, dy = (x + .5 - cx) / rx, (y + .5 - cy) / ry
                if dx * dx + dy * dy > 1 or (flat_bottom and dy > 0):
                    continue
                nz = math.sqrt(max(0, 1 - dx * dx - dy * dy))
                l = lambert(dx, dy, nz)
                r = ramp_
                if plates:
                    for k, (a, b) in enumerate(plates):
                        if a <= x + (y - cy) * 0.32 < b:
                            r = SHELL if k % 2 == 0 else SHELL2
                            t = (x + (y - cy) * 0.32 - a) / max(1, b - a)
                            l *= 0.72 + 0.38 * (1 - t) ** 0.5 if t > 0.78 else 1.0   # 판 뒤쪽 가장자리 어둡게
                            if t < 0.07:
                                l = min(1.0, l + 0.18)                                # 판 앞쪽 가장자리 하이라이트
                            break
                self.px[(x, y)] = r[tone(l, len(r))]

    def ellipse(self, cx, cy, rx, ry, ramp_, shade=True):
        for y in range(S):
            for x in range(S):
                dx, dy = (x + .5 - cx) / rx, (y + .5 - cy) / ry
                if dx * dx + dy * dy <= 1:
                    nz = math.sqrt(max(0, 1 - dx * dx - dy * dy))
                    self.px[(x, y)] = ramp_[tone(lambert(dx, dy, nz), len(ramp_))] if shade else ramp_[2]

    def line(self, x0, y0, x1, y1, c, w=1):
        n = int(max(abs(x1 - x0), abs(y1 - y0), 1) * 2)
        for i in range(n + 1):
            x, y = x0 + (x1 - x0) * i / n, y0 + (y1 - y0) * i / n
            for ox in range(w):
                for oy in range(w):
                    self.dot(round(x) + ox, round(y) + oy, c)

    def outline(self):
        out = {}
        for (x, y) in self.px:
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                q = (x + dx, y + dy)
                if q not in self.px:
                    out[q] = INK
        self.px.update(out)

    def image(self):
        img = [[(0, 0, 0, 0)] * S for _ in range(S)]
        for (x, y), c in self.px.items():
            if 0 <= x < S and 0 <= y < S:
                img[y][x] = tuple(c) + (255,)
        return img


def face(im, ex, ey, blink=False, scale=1.0):
    """큰 눈 두 개, 볼터치, 작은 웃음."""
    s = scale
    for k, (ox, oy) in enumerate(((0, 0), (int(17 * s), 1))):
        cx, cy = ex + ox, ey + oy
        rx, ry = 7.5 * s, 9 * s
        if blink:
            im.line(cx - rx, cy, cx + rx, cy, INK, 2)
            continue
        for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
            for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
                if ((x + .5 - cx) / rx) ** 2 + ((y + .5 - cy) / ry) ** 2 <= 1:
                    im.dot(x, y, hx("fafcff") if (y - cy) / ry < 0.55 else hx("c8d4ee"))
        # 눈동자(크고 까맣게) + 하이라이트 2개
        px_, py_ = cx + 1.5 * s, cy + 1.5 * s
        for y in range(int(py_ - 6 * s), int(py_ + 6 * s) + 1):
            for x in range(int(px_ - 5 * s), int(px_ + 5 * s) + 1):
                if ((x + .5 - px_) / (5 * s)) ** 2 + ((y + .5 - py_) / (6 * s)) ** 2 <= 1:
                    im.dot(x, y, hx("1a1830"))
        for y in range(int(py_ - 3 * s), int(py_ - 3 * s) + 3):
            for x in range(int(px_ - 3 * s), int(px_ - 3 * s) + 3):
                im.dot(x, y, hx("ffffff"))
        im.dot(int(px_ + 2 * s), int(py_ + 3 * s), hx("a8c8ff"))
        im.dot(int(px_ + 3 * s), int(py_ + 3 * s), hx("a8c8ff"))
    # 볼터치와 입
    for bx in (ex - int(6 * s), ex + int(23 * s)):
        for y in range(int(ey + 11 * s), int(ey + 15 * s)):
            for x in range(bx, bx + int(8 * s)):
                if ((x - bx - 4 * s) / (4 * s)) ** 2 + ((y - ey - 13 * s) / (2 * s)) ** 2 <= 1:
                    im.dot(x, y, BLUSH)
    mx, my = ex + int(8 * s), ey + int(15 * s)
    for dx, dy in ((-4, 0), (-3, 1), (-2, 2), (-1, 2), (0, 2), (1, 2), (2, 2), (3, 1), (4, 0)):
        im.dot(mx + int(dx * s), my + int(dy * s), hx("5a2a3a"))


def walker(frame=0):
    im = Img()
    bob = (0, -1, 0, -1)[frame]
    ground = 118
    # 다리: 작고 통통, 번갈아 움직임
    for k, lx in enumerate((34, 48, 62, 76, 90)):
        lift = 4 if (k + frame) % 2 == 0 else 0
        lx2 = lx + (3 if (k + frame) % 2 == 0 else -2)
        im.ellipse(lx2, ground - 7 - lift + bob * 0, 5.2, 7.5, SKIN)
        im.ellipse(lx2 + 2, ground - 2 - lift, 6.5, 3.6, SKIN)
    # 더듬이
    ax, ay = 98, 80 + bob
    im.line(ax, ay, ax + 4, ay - 24, SKIN[1], 2)
    im.line(ax + 12, ay, ax + 22, ay - 22, SKIN[1], 2)
    im.ellipse(ax + 4, ay - 26, 4.2, 4.2, SKIN)
    im.ellipse(ax + 23, ay - 24, 4.2, 4.2, SKIN)
    # 몸: 판 7개, 앞(오른쪽)으로 갈수록 작아지는 등딱지
    plates = [(14, 28), (28, 42), (42, 56), (56, 70), (70, 84), (84, 98)]
    im.dome(66, ground - 14 + bob, 56, 52, SHELL, plates=plates)
    # 꼬리쪽 가장자리의 뾰족한 판 두 개
    im.ellipse(12, ground - 17 + bob, 5, 6, SHELL2)
    im.ellipse(8, ground - 12 + bob, 3.6, 4.2, SHELL)
    # 머리(얼굴)
    im.ellipse(104, ground - 24 + bob, 22, 24, SKIN)
    face(im, 95, ground - 40 + bob, blink=(frame == 2))
    # 등 위 광택(작은 반짝)
    for (x, y) in ((40, 70), (41, 69), (42, 70), (41, 71), (41, 70)):
        im.dot(x, y + bob, hx("ffffff"))
    im.outline()
    return im


def ball():
    """동그랗게 만 모습: 구 하나에 세로 곡선 판 7줄."""
    im = Img()
    cx, cy, r = 64, 74, 46
    for y in range(S):
        for x in range(S):
            dx, dy = (x + .5 - cx) / r, (y + .5 - cy) / r
            if dx * dx + dy * dy > 1:
                continue
            nz = math.sqrt(1 - dx * dx - dy * dy)
            lon = math.atan2(dx, nz)                    # 구 둘레(세로 줄무늬) 각도
            band = int((lon + math.pi / 2) / (math.pi / 7))
            f = ((lon + math.pi / 2) / (math.pi / 7)) % 1
            l = lambert(dx, dy, nz)
            if f > 0.78:
                l *= 0.7
            elif f < 0.08:
                l = min(1.0, l + 0.2)
            rr = SHELL if band % 2 == 0 else SHELL2
            im.px[(x, y)] = rr[tone(l, 5)]
    # 앞쪽에 빼꼼 얼굴: 눈만 반쯤 보이게
    for (ex, ey) in ((78, 66), (98, 68)):
        for y in range(ey - 8, ey + 9):
            for x in range(ex - 8, ex + 9):
                if ((x - ex) / 8) ** 2 + ((y - ey) / 8.5) ** 2 <= 1 and (x - cx) ** 2 + (y - cy) ** 2 <= (r - 2) ** 2:
                    im.dot(x, y, hx("fafcff") if y < ey + 5 else hx("c8d4ee"))
        for y in range(ey - 5, ey + 7):
            for x in range(ex - 4, ex + 6):
                if ((x - ex - 1) / 5) ** 2 + ((y - ey - 1) / 6) ** 2 <= 1 and (x - cx) ** 2 + (y - cy) ** 2 <= (r - 2) ** 2:
                    im.dot(x, y, hx("1a1830"))
        for y in range(ey - 4, ey - 1):
            for x in range(ex - 3, ex):
                im.dot(x, y, hx("ffffff"))
    for bx in (70, 100):
        for y in range(78, 82):
            for x in range(bx, bx + 8):
                if ((x - bx - 4) / 4) ** 2 + ((y - 80) / 2) ** 2 <= 1:
                    im.dot(x, y, BLUSH)
    # 작은 다리 끝이 아래에 살짝
    for lx in (40, 56, 72):
        im.ellipse(lx, 121, 5, 3.4, SKIN)
    # 그림자
    im.outline()
    return im


def sheet(frames):
    return [sum((f[y] for f in frames), []) for y in range(S)]


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    walk = [walker(i).image() for i in range(4)]
    b = ball().image()
    save_png(OUT / "pillbug_walk.png", walk[0])
    save_png(OUT / "pillbug_walk_sheet.png", sheet(walk))
    save_png(OUT / "pillbug_ball.png", b)
    bg = (44, 38, 58, 255)
    prev = [[bg] * (S * 2 + 12) for _ in range(S + 8)]
    for k, img in enumerate((walk[0], b)):
        for y in range(S):
            for x in range(S):
                if img[y][x][3]:
                    prev[4 + y][4 + k * (S + 4) + x] = img[y][x]
    save_png(ROOT / "preview_pillbug.png", prev, 4)
    print("pillbug ok")
