"""코드로 캐릭터를 그리는 작은 도구 모음. 좌표는 0~100 정규화, 4배 슈퍼샘플링 후 축소해서 부드럽게 만든다."""
import math
from PIL import Image, ImageDraw, ImageFilter

SS = 4  # 슈퍼샘플링 배율


def shade(c, f):
    """f<1 어둡게, f>1 밝게"""
    if f <= 1:
        return tuple(int(v * f) for v in c[:3])
    return tuple(int(v + (255 - v) * (f - 1)) for v in c[:3])


class Canvas:
    def __init__(self, size=128):
        self.size = size
        self.px = size * SS
        self.img = Image.new("RGBA", (self.px, self.px), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.img)
        self.k = self.px / 100.0
        self.g = 0.84  # 전체 축소 배율: 소품이 캔버스 밖으로 잘리지 않게 여백을 만든다

    def _t(self, x, y):
        return (50 + (x - 50) * self.g, 62 + (y - 62) * self.g)

    def P(self, x, y):
        tx, ty = self._t(x, y)
        return (tx * self.k, ty * self.k)

    def B(self, x0, y0, x1, y1):
        a = self.P(x0, y0)
        b = self.P(x1, y1)
        return [a[0], a[1], b[0], b[1]]

    def W(self, w):
        return max(1, int(w * self.k * self.g))

    def ellipse(self, cx, cy, rx, ry, fill, outline=None, w=1.6):
        self.d.ellipse(self.B(cx - rx, cy - ry, cx + rx, cy + ry), fill=fill,
                       outline=outline, width=self.W(w) if outline else 0)

    def circle(self, cx, cy, r, fill, outline=None, w=1.6):
        self.ellipse(cx, cy, r, r, fill, outline, w)

    def poly(self, pts, fill, outline=None, w=1.4):
        pp = [self.P(x, y) for x, y in pts]
        self.d.polygon(pp, fill=fill)
        if outline:
            self.d.line(pp + [pp[0]], fill=outline, width=self.W(w), joint="curve")

    def line(self, pts, fill, w=2.0):
        pp = [self.P(x, y) for x, y in pts]
        self.d.line(pp, fill=fill, width=self.W(w), joint="curve")

    def rrect(self, x0, y0, x1, y1, r, fill, outline=None, w=1.4):
        self.d.rounded_rectangle(self.B(x0, y0, x1, y1), radius=r * self.k * self.g, fill=fill,
                                 outline=outline, width=self.W(w) if outline else 0)

    def arc(self, cx, cy, r, a0, a1, fill, w=2.0):
        self.d.arc(self.B(cx - r, cy - r, cx + r, cy + r), a0, a1, fill=fill, width=self.W(w))

    def shadow(self, cx=50, cy=92, rx=26, ry=6):
        sh = Image.new("RGBA", self.img.size, (0, 0, 0, 0))
        sd = ImageDraw.Draw(sh)
        sd.ellipse(self.B(cx - rx, cy - ry, cx + rx, cy + ry), fill=(0, 0, 0, 90))
        sh = sh.filter(ImageFilter.GaussianBlur(self.k * 1.6 * self.g))
        self.img = Image.alpha_composite(sh, self.img)
        self.d = ImageDraw.Draw(self.img)

    def done(self):
        return self.img.resize((self.size, self.size), Image.LANCZOS)


OUT = (30, 24, 38)  # 공통 외곽선 색 (진한 보라빛 검정)


def eyes(c, cx=50, cy=52, gap=11, r=6.2, mood="happy", look=0.0):
    for sx in (-1, 1):
        x = cx + sx * gap
        c.circle(x, cy, r, (255, 255, 255), OUT, 1.2)
        c.circle(x + look * 1.2, cy + 0.8, r * 0.52, OUT)
        c.circle(x + look * 1.2 - 1.2, cy - 0.6, r * 0.2, (255, 255, 255))
    if mood == "angry":
        for sx in (-1, 1):
            x = cx + sx * gap
            c.line([(x - sx * 7, cy - r - 3.5), (x + sx * 5, cy - r + 1.5)], OUT, 2.4)
    elif mood == "happy":
        c.arc(cx, cy + 9, 5, 20, 160, OUT, 1.6)
        for sx in (-1, 1):
            c.circle(cx + sx * (gap + 6), cy + 6, 3.0, (255, 150, 160, 150))


def body(c, color, cx=50, cy=58, rx=30, ry=29, feet=True, arms=True, arm_col=None):
    c.shadow(cx, cy + ry + 4, rx * 0.9, 6)
    if feet:
        for sx in (-1, 1):
            c.ellipse(cx + sx * 13, cy + ry + 1, 9, 5.5, shade(color, 0.75), OUT, 1.4)
    if arms:
        ac = arm_col or shade(color, 0.9)
        for sx in (-1, 1):
            c.circle(cx + sx * (rx + 1), cy + 3, 7, ac, OUT, 1.4)
    c.ellipse(cx, cy, rx, ry, color, OUT, 1.8)
    # 배 하이라이트
    c.ellipse(cx, cy + 9, rx * 0.62, ry * 0.5, shade(color, 1.28))
    c.ellipse(cx - 11, cy - 14, 9, 5, shade(color, 1.45))
    c.ellipse(cx, cy, rx, ry, None, OUT, 1.8)


# ───────── 머리 장식 ─────────
def helmet(c, col=(170, 175, 190), plume=(230, 60, 50), cy=36):
    c.d.pieslice(c.B(21, cy - 14, 79, cy + 28), 180, 360, fill=col, outline=OUT, width=c.W(1.6))
    c.rrect(44, cy - 15, 56, cy + 3, 3, shade(col, 0.8), OUT, 1.2)
    c.poly([(50, cy - 14), (62, cy - 30), (70, cy - 12)], plume, OUT, 1.2)


def wizard_hat(c, col=(200, 50, 40), star=(255, 220, 90), cy=33):
    c.ellipse(50, cy + 4, 31, 7, shade(col, 0.85), OUT, 1.5)
    c.poly([(26, cy + 3), (74, cy + 3), (54, cy - 34)], col, OUT, 1.6)
    c.circle(50, cy - 6, 3.2, star, OUT, 1.0)
    c.line([(34, cy), (66, cy)], shade(col, 1.3), 2.0)


def hood(c, col=(90, 120, 200), cy=44):
    c.d.pieslice(c.B(17, cy - 30, 83, cy + 36), 180, 360, fill=col, outline=OUT, width=c.W(1.8))
    c.poly([(17, cy + 3), (24, cy + 22), (31, cy + 3)], col, OUT, 1.4)
    c.poly([(83, cy + 3), (76, cy + 22), (69, cy + 3)], col, OUT, 1.4)


def headband(c, col=(255, 230, 120), cy=44):
    c.rrect(21, cy - 4, 79, cy + 4, 3, col, OUT, 1.3)
    c.poly([(78, cy), (92, cy - 8), (88, cy + 2)], col, OUT, 1.2)
    c.poly([(78, cy + 1), (92, cy + 9), (87, cy + 3)], shade(col, 0.85), OUT, 1.2)


def goggles(c, col=(250, 200, 70), cy=46):
    c.rrect(20, cy - 3, 80, cy + 3, 2, (60, 50, 70), OUT, 1.0)
    for sx in (-1, 1):
        c.circle(50 + sx * 14, cy, 9, col, OUT, 1.6)
        c.circle(50 + sx * 14, cy, 5.5, (150, 220, 250), OUT, 1.0)


def crown(c, col=(250, 210, 80), cy=32):
    c.poly([(30, cy + 6), (30, cy - 10), (40, cy - 1), (50, cy - 14), (60, cy - 1), (70, cy - 10), (70, cy + 6)], col, OUT, 1.5)
    for x in (30, 50, 70):
        c.circle(x, cy - 11 if x != 50 else cy - 15, 2.6, (255, 120, 120), OUT, 0.9)


def ice_crown(c, cy=33):
    for dx, h in ((-18, 17), (-9, 25), (0, 32), (9, 25), (18, 17)):
        c.poly([(50 + dx - 5, cy + 4), (50 + dx, cy + 4 - h), (50 + dx + 5, cy + 4)], (170, 225, 250), OUT, 1.2)


def leaf_hat(c, col=(80, 170, 70), cy=36):
    c.poly([(22, cy + 6), (50, cy - 20), (78, cy + 6), (50, cy + 12)], col, OUT, 1.6)
    c.line([(50, cy - 18), (50, cy + 10)], shade(col, 0.7), 1.4)
    c.poly([(46, cy - 14), (36, cy - 30), (56, cy - 20)], shade(col, 1.2), OUT, 1.2)


def feather(c, col=(255, 255, 255), cy=36):
    c.poly([(58, cy + 6), (84, cy - 22), (70, cy + 10)], col, OUT, 1.3)
    c.line([(60, cy + 6), (82, cy - 18)], shade(col, 0.7), 1.0)


def horns(c, col=(240, 220, 190), cy=36):
    for sx in (-1, 1):
        c.poly([(50 + sx * 14, cy + 5), (50 + sx * 30, cy - 18), (50 + sx * 24, cy + 8)], col, OUT, 1.4)


def moon_hood(c, col=(120, 130, 230)):
    hood(c, col)
    c.arc(50, 22, 7, 40, 320, (255, 240, 160), 3.0)


def snowflake(c, cx, cy, r, col=(235, 250, 255)):
    for a in range(0, 180, 60):
        dx, dy = math.cos(math.radians(a)) * r, math.sin(math.radians(a)) * r
        c.line([(cx - dx, cy - dy), (cx + dx, cy + dy)], col, 1.8)
        for s in (-1, 1):
            ex, ey = cx + s * dx * 0.6, cy + s * dy * 0.6
            pa = math.radians(a + 90)
            c.line([(ex - math.cos(pa) * r * 0.25, ey - math.sin(pa) * r * 0.25),
                    (ex + math.cos(pa) * r * 0.25, ey + math.sin(pa) * r * 0.25)], col, 1.4)


def beard(c, col=(245, 245, 240)):
    c.poly([(30, 58), (70, 58), (62, 86), (50, 94), (38, 86)], col, OUT, 1.5)


def spikes_back(c, col=(50, 120, 60)):
    for a in range(200, 345, 28):
        x, y = 50 + math.cos(math.radians(a)) * 30, 58 + math.sin(math.radians(a)) * 29
        x2, y2 = 50 + math.cos(math.radians(a)) * 44, 58 + math.sin(math.radians(a)) * 43
        c.poly([(x - 3, y + 2), (x2, y2), (x + 3, y - 2)], col, OUT, 1.2)


# ───────── 소품 (오른손 85,62 / 왼손 15,62) ─────────
def sword(c, x=86, y=62):
    c.poly([(x - 2.4, y - 4), (x + 2.4, y - 4), (x + 2.4, y - 46), (x, y - 54), (x - 2.4, y - 46)], (225, 230, 240), OUT, 1.3)
    c.rrect(x - 8, y - 5, x + 8, y - 1, 1.5, (210, 170, 70), OUT, 1.2)
    c.rrect(x - 2, y - 2, x + 2, y + 9, 1.2, (110, 70, 50), OUT, 1.0)


def staff(c, orb=(255, 150, 60), x=86, y=64, h=62):
    c.line([(x, y + 10), (x, y - h + 6)], (130, 90, 60), 3.2)
    c.line([(x, y + 10), (x, y - h + 6)], OUT, 0.8)
    c.circle(x, y - h, 8.5, orb, OUT, 1.6)
    c.circle(x - 2.4, y - h - 2.4, 2.6, (255, 255, 255, 200))


def bow(c, x=86, y=60, col=(150, 100, 60), size=30):
    c.arc(x - size * 0.45, y, size, -62, 62, OUT, 4.2)
    c.arc(x - size * 0.45, y, size, -62, 62, col, 2.6)
    ax = x - size * 0.45 + math.cos(math.radians(62)) * size
    ay = y + math.sin(math.radians(62)) * size
    c.line([(ax, ay), (ax, 2 * y - ay)], (240, 240, 230), 0.9)
    c.poly([(x - 22, y - 2.2), (x + 6, y - 2.2), (x + 11, y), (x + 6, y + 2.2), (x - 22, y + 2.2)], (235, 235, 240), OUT, 0.9)


def bomb(c, x=86, y=64):
    c.circle(x, y, 11, (50, 50, 60), OUT, 1.5)
    c.circle(x - 4, y - 4, 3, (130, 130, 150))
    c.line([(x + 2, y - 10), (x + 8, y - 18)], (200, 170, 100), 2.0)
    c.circle(x + 9, y - 20, 3.4, (255, 190, 60), (255, 90, 30), 1.0)


def shield(c, col=(70, 130, 210), x=14, y=64):
    c.poly([(x - 14, y - 16), (x + 14, y - 16), (x + 14, y + 4), (x, y + 22), (x - 14, y + 4)], col, OUT, 1.6)
    c.poly([(x - 9, y - 11), (x + 9, y - 11), (x + 9, y + 3), (x, y + 16), (x - 9, y + 3)], shade(col, 1.25))
    c.arc(x, y - 1, 5, 200, 340, (255, 255, 255), 2.2)


def cannon(c, x=84, y=64):
    c.rrect(x - 22, y - 9, x + 12, y + 5, 4, (110, 115, 135), OUT, 1.5)
    c.circle(x + 12, y - 2, 7.5, (60, 62, 78), OUT, 1.4)
    c.circle(x - 18, y + 9, 6, (80, 80, 90), OUT, 1.2)
    for i, (dx, dy, r) in enumerate(((20, -12, 6), (28, -20, 5), (18, -26, 4))):
        c.circle(x + dx, y + dy, r, (240, 245, 250, 210))


def flag(c, col=(60, 110, 190), x=86, y=64):
    c.line([(x, y + 12), (x, y - 56)], (130, 90, 60), 3.0)
    c.poly([(x, y - 54), (x + 26, y - 46), (x, y - 30)], col, OUT, 1.4)
    c.circle(x + 8, y - 43, 3.3, (255, 240, 180))


def rifle(c, x=80, y=62):
    c.rrect(x - 34, y - 3.4, x + 18, y + 3.4, 2, (95, 70, 60), OUT, 1.3)
    c.rrect(x + 10, y - 5.5, x + 26, y + 5.5, 2, (60, 60, 70), OUT, 1.2)
    c.circle(x - 34, y, 4.6, (255, 150, 60), (255, 90, 30), 1.0)
    c.rrect(x - 10, y - 8, x + 4, y - 3, 1.5, (60, 60, 70), OUT, 1.0)


def trap(c, x=84, y=66):
    c.circle(x, y, 12, (90, 90, 100), OUT, 1.5)
    for a in range(0, 360, 45):
        ex, ey = x + math.cos(math.radians(a)) * 20, y + math.sin(math.radians(a)) * 20
        c.poly([(x + math.cos(math.radians(a + 90)) * 4, y + math.sin(math.radians(a + 90)) * 4),
                (ex, ey),
                (x + math.cos(math.radians(a - 90)) * 4, y + math.sin(math.radians(a - 90)) * 4)], (200, 205, 215), OUT, 1.0)
    c.circle(x, y, 5, (230, 90, 50), OUT, 1.0)


def daggers(c):
    for x, a in ((86, 25), (14, -25)):
        ex, ey = x + math.sin(math.radians(a)) * 22, 66 - math.cos(math.radians(a)) * 22
        c.line([(x, 66), (ex, ey)], (225, 230, 240), 4.4)
        c.line([(x, 66), (x - math.sin(math.radians(a)) * 6, 66 + math.cos(math.radians(a)) * 6)], (110, 70, 50), 3.4)


def crystal_staff(c, x=86, y=64):
    staff(c, (170, 225, 250), x, y, 56)
    c.poly([(x - 6, y - 56), (x, y - 76), (x + 6, y - 56), (x, y - 46)], (200, 240, 255), OUT, 1.2)


def vines(c, col=(60, 140, 80), x=14, y=66):
    c.line([(x + 4, y - 16), (x - 8, y - 4), (x + 8, y + 4), (x - 6, y + 14)], col, 4.0)
    for yy in (-8, 2, 10):
        c.poly([(x - 8, y + yy), (x - 17, y + yy - 4), (x - 11, y + yy + 4)], shade(col, 1.25), OUT, 0.9)


def crescent_staff(c, x=86, y=64):
    c.line([(x, y + 10), (x, y - 50)], (130, 90, 60), 3.2)
    c.arc(x, y - 56, 11, 30, 330, OUT, 6)
    c.arc(x, y - 56, 11, 30, 330, (255, 240, 160), 4)


def leaf_staff(c, x=86, y=64):
    c.line([(x, y + 10), (x, y - 50)], (120, 90, 55), 3.2)
    c.poly([(x, y - 48), (x - 12, y - 62), (x, y - 76), (x + 12, y - 62)], (90, 190, 90), OUT, 1.4)
    c.line([(x, y - 50), (x, y - 74)], (50, 130, 60), 1.2)


def rig(size=128):
    return Canvas(size)
