"""랩터 정밀 도트 (64x64 원본 + 32x32 축소본). 실행: python3 make_raptor.py
부위별 마스크 -> 입체(거리장) 명암 -> 팔레트 단계로 칠하는 방식. 오른쪽을 본다, 발 바닥 y=59.
눈·이빨·발톱·깃털 같은 잔디테일은 점 단위로 직접 찍는다."""
import math
from make_assets import ROOT, save_png

S = 64
INK = (30, 20, 36, 255)
OUT = ROOT / "dinos"


def hx(c):
    return tuple(int(c[i:i + 2], 16) for i in (0, 2, 4))


def ramp(codes):
    return [hx(c) for c in codes.split()]


FUR = ramp("3e2226 7a3a26 b8582c e08a40 f6bb68")
FURD = ramp("1e1218 2e1a1c 4a2a22 6a3a28 8a4c30")     # 줄무늬(어두운 털)
BELLY = ramp("7a5e56 b89a82 dcc4a0 f2e4c4 fff6e0")
TEAL = ramp("12354e 1c6a80 38a8a8 82dcc2 d2fff0")
BONE = ramp("5a5248 9a927e d4ccb4 f2ecd8 ffffff")
MOUTH = ramp("2a0e18 4a1a28 7a2a3a 9a3a4a 9a3a4a")


# ---------- 도형 ----------
def spline(pts, n=40):
    """Catmull-Rom. pts = [(x,y,width)]"""
    P = [pts[0]] + pts + [pts[-1]]
    out = []
    for i in range(1, len(P) - 2):
        p0, p1, p2, p3 = P[i - 1], P[i], P[i + 1], P[i + 2]
        for k in range(n):
            t = k / n
            t2, t3 = t * t, t * t * t
            out.append(tuple(0.5 * ((2 * p1[j]) + (-p0[j] + p2[j]) * t + (2 * p0[j] - 5 * p1[j] + 4 * p2[j] - p3[j]) * t2
                                    + (-p0[j] + 3 * p1[j] - 3 * p2[j] + p3[j]) * t3) for j in range(3)))
    out.append(pts[-1])
    return out


def tapered(pts, n=30):
    line = spline(pts, n)

    def inside(x, y):
        for px, py, w in line:
            if (x - px) ** 2 + (y - py) ** 2 <= w * w:
                return True
        return False
    inside.box = (min(p[0] - p[2] for p in line), min(p[1] - p[2] for p in line),
                  max(p[0] + p[2] for p in line), max(p[1] + p[2] for p in line))
    return inside


def poly(pts):
    def inside(x, y):
        odd = False
        j = len(pts) - 1
        for i in range(len(pts)):
            xi, yi = pts[i]
            xj, yj = pts[j]
            if (yi > y) != (yj > y) and x < (xj - xi) * (y - yi) / (yj - yi) + xi:
                odd = not odd
            j = i
        return odd
    inside.box = (min(p[0] for p in pts), min(p[1] for p in pts), max(p[0] for p in pts), max(p[1] for p in pts))
    return inside


def ellipse(cx, cy, rx, ry, deg=0):
    a = math.radians(deg)
    ca, sa = math.cos(a), math.sin(a)

    def inside(x, y):
        dx, dy = x - cx, y - cy
        u, v = dx * ca + dy * sa, -dx * sa + dy * ca
        return (u / rx) ** 2 + (v / ry) ** 2 <= 1
    r = max(rx, ry)
    inside.box = (cx - r, cy - r, cx + r, cy + r)
    return inside


def union(*ms):
    def inside(x, y):
        return any(m(x, y) for m in ms)
    inside.box = (min(m.box[0] for m in ms), min(m.box[1] for m in ms), max(m.box[2] for m in ms), max(m.box[3] for m in ms))
    return inside


def rasterize(shape, ss=3):
    """픽셀 중심 ss x ss 표본 중 절반 이상이 안쪽이면 켠다."""
    x0, y0, x1, y1 = shape.box
    m = set()
    for y in range(max(0, int(y0) - 1), min(S, int(y1) + 2)):
        for x in range(max(0, int(x0) - 1), min(S, int(x1) + 2)):
            c = 0
            for sy in range(ss):
                for sx in range(ss):
                    if shape(x + (sx + .5) / ss, y + (sy + .5) / ss):
                        c += 1
            if c * 2 >= ss * ss:
                m.add((x, y))
    return m


# ---------- 입체 명암 ----------
LIGHT = (-0.55, -0.65, 0.52)


def heights(mask, R):
    """가장자리 거리 -> 둥근 단면 높이"""
    INF = 99
    d = {p: INF for p in mask}
    for p in sorted(mask, key=lambda q: (q[1], q[0])):
        x, y = p
        v = 1 if any((x + dx, y + dy) not in mask for dx, dy in ((-1, 0), (0, -1), (-1, -1), (1, -1))) else INF
        for dx, dy, c in ((-1, 0, 1), (0, -1, 1), (-1, -1, 1.4), (1, -1, 1.4)):
            if (x + dx, y + dy) in d:
                v = min(v, d[(x + dx, y + dy)] + c)
        d[p] = min(d[p], v)
    for p in sorted(mask, key=lambda q: (-q[1], -q[0])):
        x, y = p
        v = d[p]
        if any((x + dx, y + dy) not in mask for dx, dy in ((1, 0), (0, 1), (1, 1), (-1, 1))):
            v = min(v, 1)
        for dx, dy, c in ((1, 0, 1), (0, 1, 1), (1, 1, 1.4), (-1, 1, 1.4)):
            if (x + dx, y + dy) in d:
                v = min(v, d[(x + dx, y + dy)] + c)
        d[p] = v
    return {p: R * math.sqrt(max(0.0, 1 - (1 - min(d[p], R) / R) ** 2)) for p in mask}


def tones(mask, R=3.0, bias=0.0, steps=5):
    h = heights(mask, R)
    ll = math.sqrt(sum(v * v for v in LIGHT))
    out = {}
    for (x, y) in mask:
        hx_ = (h.get((x + 1, y), 0) - h.get((x - 1, y), 0)) / 2
        hy_ = (h.get((x, y + 1), 0) - h.get((x, y - 1), 0)) / 2
        nl = math.sqrt(hx_ * hx_ + hy_ * hy_ + 1)
        lam = (-hx_ * LIGHT[0] + -hy_ * LIGHT[1] + 1 * LIGHT[2]) / (nl * ll)
        t = (lam - 0.15) / 0.85 + bias
        out[(x, y)] = max(0, min(steps - 1, int(t * steps)))
    return out


class Img:
    def __init__(self):
        self.px = {}      # (x,y) -> (r,g,b)
        self.owner = {}

    def part(self, shape, ramp_, R=3.0, bias=0.0, name="", edge=False, pattern=None, flat=None):
        mask = rasterize(shape)
        tn = tones(mask, R, bias, len(ramp_))
        for p in mask:
            r = ramp_
            i = tn[p]
            if pattern:
                alt = pattern(*p)
                if alt is not None:
                    r = alt
            self.px[p] = r[flat if flat is not None else i]
            self.owner[p] = name
        if edge:
            for (x, y) in mask:
                if any((x + dx, y + dy) not in mask and (x + dx, y + dy) in self.px for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    self.px[(x, y)] = ramp_[0]
        return mask

    def dot(self, x, y, c):
        if 0 <= x < S and 0 <= y < S:
            self.px[(x, y)] = c

    def stroke(self, pts, c, w=0):
        """얇은 선(깃털 등). pts = [(x,y)...] 를 이어 그린다."""
        for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
            n = int(max(abs(x1 - x0), abs(y1 - y0), 1) * 2)
            for i in range(n + 1):
                x, y = x0 + (x1 - x0) * i / n, y0 + (y1 - y0) * i / n
                self.dot(round(x), round(y), c)

    def feather(self, base, tip, curve, ramp_, width=1.3):
        """base -> tip 로 휘는 깃털 한 장. 밝은 쪽 가장자리와 어두운 쪽을 나눠 칠한다."""
        pts = []
        n = 14
        for i in range(n + 1):
            t = i / n
            x = base[0] + (tip[0] - base[0]) * t
            y = base[1] + (tip[1] - base[1]) * t
            # 수직 방향으로 곡선
            dx, dy = tip[0] - base[0], tip[1] - base[1]
            L = math.hypot(dx, dy) or 1
            off = curve * math.sin(t * math.pi) * L
            x += -dy / L * off
            y += dx / L * off
            pts.append((x, y, width * (1 - t * 0.75) + 0.3))
        shape = tapered(pts, 3)
        mask = rasterize(shape, 2)
        for (x, y) in mask:
            self.px[(x, y)] = ramp_[2]
            self.owner[(x, y)] = "feather"
        # 위쪽(빛 쪽) 가장자리 밝게, 아래쪽 어둡게
        for (x, y) in mask:
            if (x, y - 1) not in mask:
                self.px[(x, y)] = ramp_[3]
            elif (x, y + 1) not in mask:
                self.px[(x, y)] = ramp_[1]
        if mask:
            far = max(mask, key=lambda p: (p[0] - base[0]) ** 2 + (p[1] - base[1]) ** 2)
            self.px[far] = ramp_[4]

    def outline(self):
        out = {}
        for (x, y) in list(self.px):
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                q = (x + dx, y + dy)
                if q not in self.px and 0 <= q[0] < S and 0 <= q[1] < S:
                    out[q] = INK[:3]
        self.px.update(out)

    def image(self, size=S):
        img = [[(0, 0, 0, 0)] * size for _ in range(size)]
        for (x, y), c in self.px.items():
            if 0 <= x < size and 0 <= y < size:
                img[y][x] = tuple(c) + (255,)
        return img


# ---------- 랩터 ----------
def stripes_for(axis_x0, axis_x1, period=5.0, thick=1.7, slope=0.6):
    """등을 가로지르는 줄무늬: 몸 축을 따라 비스듬히."""
    def pat(x, y):
        v = (x + y * slope) % period
        return FURD if v < thick and axis_x0 <= x <= axis_x1 else None
    return pat


def raptor(pose=0):
    im = Img()
    sw = (0, 1, 0, -1)[pose % 4]       # 꼬리 흔들림
    bob = (0, 1, 0, 0)[pose % 4]

    # ---- 꼬리 (뻣뻣하게 뒤로, 끝에 깃털 부채) ----
    tail = tapered([(24, 33 + bob, 5.2), (16, 35 + bob, 4.0), (9, 36 + sw, 2.8), (3, 35 + sw * 2, 1.7)], 24)
    im.part(tail, FUR, R=2.6, name="tail", pattern=lambda x, y: FURD if x % 6 < 2 and x > 6 else None)
    for (b, t, c) in (((7, 36 + sw), (2, 33 + sw * 2), -0.1), ((7, 36 + sw), (1, 36 + sw * 2), 0.0), ((7, 37 + sw), (2, 40 + sw * 2), 0.1)):
        im.feather(b, t, c, TEAL, 1.1)

    # ---- 먼쪽 다리 (어둡게) ----
    def leg(dx, dy, ramp_, bias, name):
        thigh = tapered([(27 + dx, 34 + dy, 5.4), (30 + dx, 40 + dy, 5.0), (31 + dx, 45 + dy, 3.2)], 20)
        shin = tapered([(31 + dx, 45 + dy, 3.0), (27 + dx, 51 + dy, 2.0), (26 + dx, 56, 1.7)], 20)
        foot = poly([(24 + dx, 58), (27 + dx, 56), (31 + dx, 57), (36 + dx, 58.2), (37 + dx, 59.6), (24 + dx, 59.6)])
        im.part(union(thigh), ramp_, R=3.4, bias=bias, name=name, edge=True,
                pattern=lambda x, y: FURD if (x + y) % 6 < 1 and y < 44 else None)
        im.part(shin, ramp_, R=2.0, bias=bias - .05, name=name, edge=True)
        im.part(foot, ramp_, R=1.6, bias=bias - .1, name=name, edge=True)
        # 발가락 구분선과 발톱
        gy = 59
        for tx in (30 + dx, 33 + dx):
            im.dot(tx, gy - 1, ramp_[0])
        for tx in (35 + dx, 38 + dx):
            im.dot(tx, 59, BONE[3])
        im.dot(34 + dx, 59, BONE[2])
        # 뒷발톱(낫 발톱): 들려 있는 큰 발톱
        claw = tapered([(32 + dx, 57, 1.0), (35 + dx, 55, 0.9), (37 + dx, 52, 0.6), (36.5 + dx, 50.5, 0.35)], 12)
        for p in rasterize(claw, 2):
            im.px[p] = BONE[3]
        im.dot(37 + dx, 51, BONE[4])
        # 깃털 바지(허벅지 뒤쪽)
        for (b, t) in (((26 + dx, 36), (21 + dx, 44)), ((27 + dx, 38), (22 + dx, 47)), ((28 + dx, 41), (24 + dx, 50))):
            pass
    leg(-8, -1 + 0, FUR, -0.35, "farleg")

    # ---- 몸통, 목 ----
    torso = ellipse(31, 32 + bob, 12.5, 7.0, -9)
    belly_mask = rasterize(ellipse(32, 37 + bob, 12, 4.6, -8))
    im.part(torso, FUR, R=5.0, name="torso", pattern=lambda x, y: FURD if (x + y) % 7 < 2 and y < 33 + bob and 17 <= x <= 40 else None)
    # 배(밝은 색): 몸통 안쪽 아래
    tm = rasterize(torso)
    bl = {p for p in belly_mask if p in tm and p[1] >= 34 + bob}
    if bl:
        bt = tones(bl, 2.4, 0.05, len(BELLY))
        for p in bl:
            im.px[p] = BELLY[bt[p]]
    neck = tapered([(37, 30 + bob, 5.6), (41, 25 + bob, 4.6), (45, 21, 4.0), (48, 19, 3.6)], 24)
    im.part(neck, FUR, R=3.2, name="neck", pattern=lambda x, y: FURD if (x + y) % 8 < 2 and x < 44 else None)
    # 목 아래(턱 밑) 밝게
    nm = rasterize(neck)
    for (x, y) in nm:
        if (x, y + 1) not in nm and y > 20:
            im.px[(x, y)] = BELLY[2]

    # ---- 가까운 다리 ----
    leg(0, 0, FUR, 0.0, "nearleg")
    # 허벅지 깃털 바지 (청록)
    for (b, t, c) in (((26, 37), (21, 44), 0.18), ((27, 39), (23, 47), 0.18)):
        im.feather(b, t, c, TEAL, 1.3)

    # ---- 머리 ----
    skull = poly([(46, 15.5), (51, 13.2), (56, 14.8), (60.5, 18.6), (62, 21.6), (61, 23.4), (57, 23.6), (52, 23.6), (47.5, 22), (45.5, 18.5)])
    jaw = poly([(50, 23.4), (57, 23.8), (61, 23.6), (60, 26.0), (55, 27.0), (50.5, 26.0), (48.5, 24.5)])
    mouth_gap = poly([(52, 23.2), (60, 23.2), (60.5, 24.2), (53, 24.6)])
    im.part(jaw, FUR, R=1.6, bias=-0.15, name="jaw", edge=True, pattern=lambda x, y: BELLY if y >= 25 else None)
    im.part(skull, FUR, R=3.0, name="head", edge=True)
    # 입 안쪽(벌어진 틈)과 이빨
    for (x, y) in rasterize(mouth_gap, 2):
        im.px[(x, y)] = MOUTH[1]
    for x in (54, 56, 58, 60):
        im.dot(x, 24, BONE[4])
    for x in (55, 58):
        im.dot(x, 24, BONE[3])
        im.dot(x, 25, BONE[3])
    for x in (53, 55, 57, 59):
        im.dot(x, 23, BONE[4]) if False else None
    # 눈: 금색 홍채 + 세로 눈동자 + 하이라이트
    ex, ey = 52, 17
    for p in ((ex - 1, ey), (ex, ey), (ex + 1, ey), (ex - 1, ey + 1), (ex, ey + 1), (ex + 1, ey + 1)):
        im.dot(p[0], p[1], hx("f0c038"))
    im.dot(ex, ey, hx("1e1424"))
    im.dot(ex, ey + 1, hx("1e1424"))
    im.dot(ex + 1, ey, hx("fff2a0"))
    for p in ((ex - 2, ey - 1), (ex - 1, ey - 1), (ex, ey - 1), (ex + 1, ey - 1), (ex + 2, ey - 1)):  # 눈썹뼈(화난 눈매)
        im.dot(p[0], p[1], FUR[0] if p[0] < ex + 2 else FUR[1])
    im.dot(ex + 2, ey - 2, FUR[1])
    # 콧구멍, 주둥이 하이라이트
    im.dot(60, 19, FUR[0])
    im.dot(59, 19, FUR[1])
    for x in range(54, 60):
        im.dot(x, 16 + (x - 54) // 2, FUR[4])
    # 머리 깃(관): 뒤쪽 위로 청록 깃털
    for (b, t, c) in (((47, 16), (41, 8), 0.2), ((46, 17), (38, 12), 0.15), ((46, 18.5), (38, 16), 0.1)):
        im.feather(b, t, c, TEAL, 1.2)
    for (b, t, c) in (((46, 16), (42, 11), 0.15),):
        im.feather(b, t, c, FUR, 0.9)

    # ---- 팔과 날개 ----
    arm = tapered([(38, 33 + bob, 2.6), (42, 37, 1.9), (46, 36.5, 1.5)], 14)
    im.part(arm, FUR, R=1.8, name="arm", edge=True)
    for (b, t, c) in (((41, 35), (30, 31), -0.08), ((41, 36), (30, 34), -0.06), ((41, 37), (31, 37), -0.04), ((41, 38), (33, 40), 0.0)):
        im.feather(b, t, c, TEAL, 1.4)
    # 손과 발톱 3개
    im.dot(47, 36, FUR[2])
    for (x, y) in ((48, 36), (48, 38), (47, 39)):
        im.dot(x, y, BONE[3])
    im.dot(48, 35, BONE[2])

    im.outline()
    return im


def downscale(img64):
    """64 -> 32: 2x2 블록의 가장 많은 색(불투명 우선)으로 줄이고 외곽선을 다시 두른다."""
    N = 32
    out = {}
    for y in range(N):
        for x in range(N):
            cols = [img64[2 * y + j][2 * x + i] for j in (0, 1) for i in (0, 1) if img64[2 * y + j][2 * x + i][3]]
            if len(cols) >= 2:
                best = max(set(cols), key=lambda c: (cols.count(c), -sum(c[:3]) if c[:3] != INK[:3] else -999))
                non_ink = [c for c in cols if c[:3] != INK[:3]]
                out[(x, y)] = (non_ink or cols)[0][:3] if len(non_ink) >= 2 else best[:3]
    res = [[(0, 0, 0, 0)] * N for _ in range(N)]
    for (x, y), c in out.items():
        res[y][x] = tuple(c) + (255,)
    for (x, y) in list(out):
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            q = (x + dx, y + dy)
            if q not in out and 0 <= q[0] < N and 0 <= q[1] < N:
                res[q[1]][q[0]] = INK
    return res


def sheet_of(frames, gap=2, bg=(44, 38, 58, 255)):
    h = len(frames[0])
    w = len(frames[0][0])
    out = [[bg] * (len(frames) * (w + gap) + gap) for _ in range(h + 2 * gap)]
    for k, f in enumerate(frames):
        for y in range(h):
            for x in range(w):
                if f[y][x][3]:
                    out[gap + y][gap + k * (w + gap) + x] = f[y][x]
    return out


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    frames64 = [raptor(i).image() for i in range(4)]
    save_png(OUT / "raptor_detail.png", frames64[0])
    save_png(OUT / "raptor_detail_sheet.png", [sum((f[y] for f in frames64), []) for y in range(S)])
    small = [downscale(f) for f in frames64]
    save_png(OUT / "raptor_detail_32.png", small[0])
    save_png(ROOT / "preview_raptor.png", sheet_of(frames64[:1]), 10)
    save_png(ROOT / "preview_raptor_small.png", sheet_of(small[:1]), 10)
    save_png(ROOT / "preview_raptor_anim.png", sheet_of(frames64), 4)
    print("raptor ok")
