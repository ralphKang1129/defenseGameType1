"""몬스터 도트 + 애니메이션 생성기 (bag/data/monsters.json 의 look 규칙을 assetsTest 스타일로 다시 그림).
실행: python3 make_monsters.py   (표준 라이브러리만 사용)
스타일: 32x32, 1px 외곽선 #1e1424, 4단계 명암(왼쪽 위 빛), 어두운 쪽은 보라빛/밝은 쪽은 따뜻한 색으로 색조를 살짝 옮긴다.
시트: <id>_idle(4) / _attack(4) / _hurt(2) / _die(4) 가로 이어붙임, 정적 그림 <id>.png"""
import json, math, sys
from pathlib import Path
from make_assets import ROOT, save_png

N = 32
INK = (30, 20, 36, 255)
W = (250, 250, 250)
K = (24, 20, 36)
PH = {"wing": 0, "flick": 0, "sway": 0, "blink": False}   # 프레임마다 바뀌는 값

class Canvas:
    def __init__(self):
        self.px = [[None] * N for _ in range(N)]   # (r,g,b) 또는 None
        self.fixed = set()                         # 자동 명암을 건너뛰는 픽셀(눈 등)

    def set(self, x, y, c, fixed=False):
        if 0 <= x < N and 0 <= y < N:
            self.px[y][x] = c
            if fixed:
                self.fixed.add((x, y))
            else:
                self.fixed.discard((x, y))

    def rect(self, x0, y0, x1, y1, c, fixed=False):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                self.set(x, y, c, fixed)

    def ellipse(self, cx, cy, rx, ry, c, fixed=False, clip=None):
        for y in range(N):
            for x in range(N):
                if ((x + .5 - cx) / rx) ** 2 + ((y + .5 - cy) / ry) ** 2 <= 1.0:
                    if clip is None or clip(x, y):
                        self.set(x, y, c, fixed)

    def poly(self, pts, c, fixed=False):
        for y in range(N):
            for x in range(N):
                px, py = x + .5, y + .5
                inside = False
                j = len(pts) - 1
                for i in range(len(pts)):
                    xi, yi = pts[i]
                    xj, yj = pts[j]
                    if (yi > py) != (yj > py) and px < (xj - xi) * (py - yi) / (yj - yi) + xi:
                        inside = not inside
                    j = i
                if inside:
                    self.set(x, y, c, fixed)

    def line(self, x0, y0, x1, y1, c, fixed=False):
        steps = int(max(abs(x1 - x0), abs(y1 - y0), 1))
        for i in range(steps + 1):
            self.set(round(x0 + (x1 - x0) * i / steps), round(y0 + (y1 - y0) * i / steps), c, fixed)

def clamp(v):
    return max(0, min(255, int(v)))

def shade(c, f):
    return (clamp(c[0] * f), clamp(c[1] * f), clamp(c[2] * f))

def hexc(h):
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))

def light(c, f):
    return (clamp(c[0] + (255 - c[0]) * f), clamp(c[1] + (255 - c[1]) * f), clamp(c[2] + (255 - c[2]) * f))

# 몸통 템플릿: 얼굴 위치/윗선/폭 (피처 배치에 사용)
BODY = {
    "blob":  dict(cx=16, top=9, hw=12, face=(16, 19), gap=4, mouth=24, mid=20, bot=27),
    "tiny":  dict(cx=16, top=11, hw=6, face=(16, 16), gap=3, mouth=20, mid=17, bot=24),
    "round": dict(cx=16, top=6, hw=11, face=(16, 16), gap=4, mouth=22, mid=17, bot=28),
    "tall":  dict(cx=16, top=3, hw=7, face=(16, 9), gap=3, mouth=13, mid=20, bot=29),
    "box":   dict(cx=16, top=6, hw=10, face=(16, 14), gap=5, mouth=20, mid=17, bot=28),
    "chest": dict(cx=16, top=10, hw=11, face=(16, 21), gap=4, mouth=25, mid=21, bot=28),
    "ghost": dict(cx=16, top=5, hw=10, face=(16, 14), gap=4, mouth=19, mid=16, bot=28),
    "beast": dict(cx=14, top=11, hw=11, face=(24, 14), gap=2, mouth=18, mid=20, bot=28),
    "dragon": dict(cx=14, top=7, hw=9, face=(23, 9), gap=2, mouth=13, mid=19, bot=28),
}

def draw_body(cv, kind, col, acc):
    b = BODY[kind]
    if kind == "blob":
        cv.ellipse(16, 19.5, 12.5, 11, col, clip=lambda x, y: y <= 27)
        cv.rect(5, 25, 26, 27, col)
    elif kind == "tiny":
        cv.ellipse(16, 17, 6.5, 7.5, col)
    elif kind == "round":
        cv.ellipse(16, 17, 11.5, 11.5, col)
    elif kind == "tall":
        cv.rect(12, 28, 14, 30, shade(col, .7)); cv.rect(18, 28, 20, 30, shade(col, .7))
        cv.ellipse(16, 21, 7, 8.5, col)
        cv.ellipse(16, 9.5, 6.5, 6.5, col)
    elif kind == "box":
        cv.rect(7, 7, 24, 27, col)
        for p in [(7, 7), (24, 7), (7, 27), (24, 27)]:
            cv.px[p[1]][p[0]] = None
        cv.rect(10, 28, 14, 29, shade(col, .7)); cv.rect(17, 28, 21, 29, shade(col, .7))
    elif kind == "chest":
        cv.rect(5, 17, 26, 28, col)
        cv.ellipse(15.5, 17.5, 10.5, 8, shade(col, 1.12), clip=lambda x, y: y <= 17)
        cv.rect(5, 17, 26, 18, shade(col, .6), True)
        cv.rect(14, 17, 17, 22, acc if acc != col else (240, 200, 70), True)   # 자물쇠 띠
    elif kind == "ghost":
        cv.ellipse(16, 14, 10, 9.5, col, clip=lambda x, y: y <= 15)
        cv.rect(6, 14, 25, 26, col)
        for x in range(6, 26):
            wave = 27 + (1 if (x // 3) % 2 == 0 else 0)
            cv.rect(x, 26, x, wave, col)
    elif kind == "beast":
        cv.rect(9, 25, 11, 29, shade(col, .75)); cv.rect(17, 25, 19, 29, shade(col, .75))
        cv.rect(14, 25, 16, 29, shade(col, .85)); cv.rect(5, 25, 7, 29, shade(col, .85))
        cv.ellipse(13, 20, 10, 7, col)
        cv.ellipse(23, 15, 6, 5.5, col)
        cv.rect(25, 15, 29, 18, col)          # 주둥이
    elif kind == "dragon":
        cv.rect(9, 25, 12, 29, shade(col, .75)); cv.rect(15, 25, 18, 29, shade(col, .75))
        cv.ellipse(13, 20, 9, 7.5, col)
        cv.poly([(18, 18), (22, 8), (26, 9), (22, 20)], col)         # 목
        cv.ellipse(24, 9.5, 5.5, 4.5, col)
        cv.rect(26, 9, 30, 12, col)           # 주둥이

def feat_back(cv, f, kind, col, acc, b):
    cx, top, hw, mid = b["cx"], b["top"], b["hw"], b["mid"]
    if f in ("wings_bat", "wings_dragon", "wings_fire"):
        wc = {"wings_bat": shade(col, .72), "wings_dragon": shade(col, .62), "wings_fire": acc}[f]
        ln = {"wings_bat": shade(col, .45), "wings_dragon": shade(acc, .9), "wings_fire": (255, 240, 170)}[f]
        big = f != "wings_bat"
        y0 = mid - 7
        fl = PH["wing"] * 3
        if kind in ("beast", "dragon"):
            pts = [(11, 17), (3, 2 + fl), (8, 7 + fl), (10, 0 + fl), (15, 7), (19, 15)]
            cv.poly(pts, wc)
            cv.line(11, 16, 4, 3, ln, True); cv.line(12, 16, 10, 2, ln, True); cv.line(14, 16, 15, 8, ln, True)
        else:
            s = 1.0 if big else 0.85
            for sd in (-1, 1):
                x0 = cx + sd * (hw - 1)
                pts = [(x0, y0 + 4), (x0 + sd * 11 * s, y0 - 8 * s + fl), (x0 + sd * 12 * s, y0 + 1 + fl), (x0 + sd * 9 * s, y0 + 1),
                       (x0 + sd * 9 * s, y0 + 9), (x0 + sd * 5 * s, y0 + 5), (x0 + sd * 2, y0 + 11)]
                cv.poly(pts, wc)
                cv.line(x0, y0 + 4, x0 + sd * 10 * s, y0 - 7 * s + fl, ln, True)
                cv.line(x0, y0 + 5, x0 + sd * 9 * s, y0 + 8, ln, True)
    elif f == "cape":
        cv.poly([(cx - hw - 1, mid - 5), (cx + hw + 1, mid - 5), (cx + hw + 4, 30), (cx - hw - 4, 30)], shade(acc, .8))
    elif f in ("tail", "tail_bushy"):
        if kind in ("beast", "dragon"):
            if f == "tail_bushy":
                cv.ellipse(4, 18, 3.5, 6, shade(col, 1.05))
            else:
                sw = PH["sway"]
                cv.poly([(5, 21), (1 + sw, 17), (2 + sw, 13), (5, 17), (8, 22)], col)
                cv.poly([(2 + sw, 13), (0 + sw, 10), (4 + sw, 12)], acc, True)
        else:
            sw = PH["sway"]
            cv.poly([(cx + hw - 2, 25), (cx + hw + 4, 22), (cx + hw + 6 + sw, 18), (cx + hw + 3, 21), (cx + hw - 1, 22)], col)
    elif f == "scythe":
        cv.line(27, 6, 27, 30, (110, 80, 50), True)
        cv.poly([(27, 5), (21, 4), (17, 8), (21, 7), (26, 8)], (210, 220, 235), True)
    elif f == "hood":
        pass

def feat_front(cv, f, kind, col, acc, b):
    cx, top, hw, mid, bot = b["cx"], b["top"], b["hw"], b["mid"], b["bot"]
    fx, fy = b["face"]
    side = kind in ("beast", "dragon")
    hx = fx - 1 if side else cx           # 머리 중심 x
    ht = top if kind != "beast" else 9    # 머리 윗선
    if kind == "dragon": ht = 5
    if f == "belly":
        cv.ellipse(cx, mid + 3, hw * 0.55, 5, light(col, .45))
    elif f == "arms":
        cv.ellipse(cx - hw - 0.5, mid + 1, 2.2, 4.2, shade(col, 1.05)); cv.ellipse(cx + hw + 0.5, mid + 1, 2.2, 4.2, shade(col, 1.05))
    elif f == "ears_pointed":
        for sd in (-1, 1):
            x = hx + sd * (4 if side else hw * 0.7)
            cv.poly([(x - 2, ht + 3), (x + sd * 1.5, ht - 4), (x + 2.5, ht + 3)], col)
            cv.poly([(x - 0.5, ht + 2), (x + sd * 1, ht - 2), (x + 1.5, ht + 2)], (255, 160, 190), True)
    elif f == "ears_round":
        for sd in (-1, 1):
            cv.ellipse(hx + sd * hw * 0.72, ht + 1, 3, 3, col)
            cv.ellipse(hx + sd * hw * 0.72, ht + 1, 1.5, 1.5, light(col, .5), True)
    elif f == "flame_hair":
        for i, dx in enumerate((-4, 0, 4)):
            h = 7 - abs(dx) // 2 + PH["flick"] * (1 if i % 2 else -1)
            cv.poly([(hx + dx - 3, ht + 2), (hx + dx, ht - h), (hx + dx + 3, ht + 2)], acc)
            cv.poly([(hx + dx - 1.5, ht + 2), (hx + dx, ht - h + 3), (hx + dx + 1.5, ht + 2)], (255, 240, 150), True)
    elif f == "snowcap":
        cv.ellipse(hx, ht + 3, hw * 0.85, 4.2, (245, 250, 255), clip=lambda x, y: y <= ht + 4)
        for x in (hx - 3, hx + 1, hx + 4):
            cv.set(x, ht + 5, (245, 250, 255))
    elif f == "cracks":
        for (x0, y0, x1, y1) in [(cx - 3, mid - 5, cx - 1, mid + 1), (cx - 1, mid + 1, cx - 4, mid + 6), (cx + 3, mid, cx + 5, mid + 5)]:
            cv.line(x0, y0, x1, y1, acc, True)
    elif f in ("horns", "horns_big"):
        big = f == "horns_big"
        for sd in (-1, 1):
            x = hx + sd * (hw * 0.55 if not side else 3)
            cv.poly([(x - 2, ht + 3), (x + sd * (3 if big else 1.5), ht - (8 if big else 5)), (x + 2, ht + 3)], (235, 224, 190), True)
    elif f == "scars":
        cv.line(fx - 5, fy - 4, fx - 3, fy + 1, (60, 30, 40), True)
        cv.line(fx + 3, fy + 3, fx + 5, fy + 6, (60, 30, 40), True)
    elif f == "icicles":
        for x in (hx - 5, hx - 1, hx + 3, hx + 6):
            cv.poly([(x - 1.5, ht + 3), (x, ht - 4 - (x % 3)), (x + 1.5, ht + 3)], light(acc, .2), True)
    elif f == "moss":
        cv.ellipse(hx - 2, ht + 2, 5, 2.6, (90, 170, 70))
        cv.ellipse(hx + 4, ht + 3, 3.5, 2.2, (110, 190, 80))
        for p in [(hx - 4, ht - 1), (hx + 1, ht - 1), (hx + 5, ht)]:
            cv.set(*p, (140, 220, 100), True)
    elif f == "spikes":
        for i in range(4):
            x = hx - 6 + i * 4
            cv.poly([(x - 1.5, ht + 3), (x, ht - 3), (x + 1.5, ht + 3)], acc)
    elif f == "crown":
        y = ht - 1
        cv.poly([(hx - 5, y + 3), (hx - 5, y - 3), (hx - 2.5, y), (hx, y - 4), (hx + 2.5, y), (hx + 5, y - 3), (hx + 5, y + 3)], (250, 205, 70), True)
        cv.set(hx, y - 1, (230, 70, 80), True)
    elif f == "tusks":
        for sd in (-1, 1):
            cv.poly([(fx + sd * 5 - 1, b["mouth"] - 1), (fx + sd * 5 + sd * 1, b["mouth"] - 6), (fx + sd * 5 + 1.5, b["mouth"] - 1)], (250, 245, 225), True)
    elif f == "gems":
        for (x, y, c) in [(cx - 5, mid + 3, (230, 70, 80)), (cx + 4, mid + 1, (80, 170, 255)), (cx, mid + 6, (90, 220, 130))]:
            cv.rect(int(x), int(y), int(x) + 1, int(y) + 1, c, True)
            cv.set(int(x), int(y), W, True)
    elif f == "halo":
        for a in range(0, 360, 20):
            import math
            cv.set(round(hx + math.cos(math.radians(a)) * 6), round(ht - 3 + math.sin(math.radians(a)) * 2), (255, 235, 140), True)
    elif f == "hood":
        # 얼굴 주변을 어둡게 감싼다
        hc = shade(col, .55)
        cv.ellipse(hx, ht + 7, hw * 0.95, 8.5, hc, clip=lambda x, y: y <= fy + 4)
        cv.ellipse(hx, fy + 1, hw * 0.62, 5.5, (22, 16, 34), True)

def draw_eyes(cv, style, b, ecol):
    fx, fy = b["face"]
    gap = b["gap"]
    xs = (fx - gap, fx + gap) if b is not BODY["beast"] and b is not BODY["dragon"] else (fx - 1, fx + 2)
    for i, ex in enumerate(xs):
        if PH["blink"]:
            cv.line(ex - 1, fy, ex + 1, fy, K, True)
        elif style == "cute":
            cv.rect(ex - 1, fy - 2, ex + 1, fy + 2, W, True)
            cv.rect(ex, fy - 1, ex + 1, fy + 2, K, True)
            cv.set(ex, fy - 1, W, True)
        elif style == "angry":
            cv.rect(ex - 1, fy - 1, ex + 1, fy + 1, ecol, True)
            cv.set(ex, fy, K, True)
            sd = -1 if i == 0 else 1
            cv.line(ex - 2, fy - 2 - (1 if sd < 0 else 0), ex + 2, fy - 2 - (0 if sd < 0 else 1), K, True)
        elif style == "glow":
            cv.rect(ex - 1, fy - 1, ex + 1, fy + 1, ecol, True)
            cv.set(ex, fy, W, True)
        elif style == "hollow":
            cv.rect(ex - 1, fy - 2, ex + 1, fy + 2, (14, 10, 22), True)
            cv.set(ex, fy, ecol, True)
        elif style == "slit":
            cv.rect(ex - 1, fy - 1, ex + 1, fy + 1, ecol, True)
            cv.set(ex, fy - 1, K, True); cv.set(ex, fy, K, True); cv.set(ex, fy + 1, K, True)

def draw_mouth(cv, style, b, side):
    fx, fy = b["face"]
    my = b["mouth"]
    mx = fx if not side else fx + 3
    dk = (40, 20, 40)
    if style == "smile":
        cv.line(mx - 2, my - 1, mx - 1, my, dk, True); cv.line(mx - 1, my, mx + 1, my, dk, True); cv.line(mx + 1, my, mx + 2, my - 1, dk, True)
    elif style == "grin":
        cv.line(mx - 3, my - 1, mx + 3, my - 1, dk, True)
        cv.rect(mx - 2, my, mx + 2, my + 1, (250, 245, 235), True)
    elif style == "fangs":
        cv.line(mx - 3, my - 1, mx + 3, my - 1, dk, True)
        cv.set(mx - 2, my, W, True); cv.set(mx - 2, my + 1, W, True); cv.set(mx + 2, my, W, True); cv.set(mx + 2, my + 1, W, True)
    elif style == "tongue":
        cv.line(mx - 2, my - 1, mx + 2, my - 1, dk, True)
        cv.rect(mx, my, mx + 1, my + 2, (240, 110, 130), True)
    elif style == "line":
        cv.line(mx - 2, my, mx + 2, my, dk, True)

def make(m):
    look = m["look"]
    col = hexc(m["color"])
    acc = hexc(look["acc"]) if "acc" in look else shade(col, .8)
    ecol = hexc(look["ecol"]) if "ecol" in look else (255, 255, 255)
    kind = look["body"]
    b = BODY[kind]
    cv = Canvas()
    feats = look.get("feat", [])
    for f in feats:
        feat_back(cv, f, kind, col, acc, b)
    draw_body(cv, kind, col, acc)
    for f in feats:
        feat_front(cv, f, kind, col, acc, b)
    side = kind in ("beast", "dragon")
    draw_eyes(cv, look.get("eyes", "cute"), b, ecol if "ecol" in look else (255, 255, 255))
    draw_mouth(cv, look.get("mouth", "none"), b, side)
    if kind == "blob":
        for p in [(9, 12), (10, 11), (11, 10), (12, 10)]:
            cv.set(*p, light(col, .75), True)
    return cv



# ---------- 명암(4단계, 색조 이동) + 외곽선 ----------
COOL, WARM = (70, 50, 110), (255, 236, 190)


def tones(c):
    mix = lambda a, b, t: tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))
    return [mix(c, COOL, .55), mix(c, COOL, .28), c, mix(c, WARM, .3)]


def finish(cv):
    src = cv.px
    out = [[(0, 0, 0, 0)] * N for _ in range(N)]

    def solid(x, y):
        return 0 <= x < N and 0 <= y < N and src[y][x] is not None

    for y in range(N):
        for x in range(N):
            c = src[y][x]
            if c is None:
                continue
            if (x, y) in cv.fixed:
                out[y][x] = c + (255,)
                continue
            i = 2
            if not solid(x - 1, y - 1) or (not solid(x, y - 1) and not solid(x - 1, y)):
                i = 3
            if not solid(x + 1, y + 1) or not solid(x, y + 1):
                i = 1
            if not solid(x, y + 1) and not solid(x, y + 2):
                i = 0
            out[y][x] = tones(c)[i] + (255,)
    for y in range(N):
        for x in range(N):
            if src[y][x] is None and any(solid(x + dx, y + dy) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                out[y][x] = INK
    return out


def transform(cv, sx=1.0, sy=1.0, dx=0, dy=0):
    """바닥 가운데 기준 늘리기/눌리기 + 이동 (최근접)."""
    xs = [x for y in range(N) for x in range(N) if cv.px[y][x] is not None]
    if xs:  # 화면 밖으로 잘리지 않게 이동량 제한 (외곽선 1픽셀 여유)
        half = (max(xs) - min(xs) + 1) * sx / 2
        mid = (max(xs) + min(xs)) / 2 - 16
        dx = max(-(16 - half - 1) - mid * sx, min(16 - half - 1 - mid * sx, dx))
        dx = int(round(dx))
    new = Canvas()
    for y in range(N):
        for x in range(N):
            ox = int(round((x - dx - 16) / sx + 16))
            oy = int(round((y - dy - 30) / sy + 30))
            if 0 <= ox < N and 0 <= oy < N and cv.px[oy][ox] is not None:
                new.px[y][x] = cv.px[oy][ox]
                if (ox, oy) in cv.fixed:
                    new.fixed.add((x, y))
    return new


def flash(img, amount):
    return [[(tuple(int(p[i] + (255 - p[i]) * amount) for i in range(3)) + (255,)) if p[3] and p != INK else p for p in row] for row in img]


def fade(img, a):
    return [[p[:3] + (int(p[3] * a),) for p in row] for row in img]


def frame(m, kind, i):
    PH.update(wing=0, flick=0, sway=0, blink=False)
    sx = sy = 1.0
    dx = dy = 0
    fl = 0.0
    al = 1.0
    if kind == "idle":
        sy = (1.0, 1.06, 1.0, 0.95)[i]
        sx = (1.0, 0.97, 1.0, 1.04)[i]
        PH.update(wing=(0, 1, 0, -1)[i], flick=(0, 1, 0, -1)[i], sway=(0, 1, 0, -1)[i], blink=(i == 2))
    elif kind == "attack":
        sx, sy = ((0.92, 1.1), (1.12, 0.92), (1.15, 0.95), (1.0, 1.0))[i]
        dx = (-2, 4, 6, 1)[i]
        dy = (0, 0, 0, 0)[i]
        PH.update(wing=(1, -1, -1, 0)[i], flick=(1, -1, 1, 0)[i], sway=(1, -1, -1, 0)[i])
        fl = (0, 0, 0.5, 0)[i]
    elif kind == "hurt":
        dx = (-2, 1)[i]
        sx, sy = ((0.92, 1.05), (1.0, 1.0))[i]
        fl = (0.7, 0.0)[i]
        PH["blink"] = i == 0
    elif kind == "die":
        sx, sy = ((1.05, 0.9), (1.2, 0.65), (1.4, 0.4), (1.5, 0.2))[i]
        al = (1.0, 0.85, 0.55, 0.25)[i]
        fl = (0.5, 0.3, 0.1, 0.0)[i]
        PH["blink"] = True
    try:
        from monster_hand import HAND
    except ImportError:
        HAND = {}
    cv = transform(HAND[m["id"]](m) if m["id"] in HAND else make(m), sx, sy, dx, dy)
    img = finish(cv)
    if fl:
        img = flash(img, fl)
    return fade(img, al) if al < 1 else img


FRAMES = {"idle": 4, "attack": 4, "hurt": 2, "die": 4}


def sheet(frames):
    return [sum((f[y] for f in frames), []) for y in range(N)]


if __name__ == "__main__":
    data = json.load(open(ROOT / "monsters" / "_source.json"))
    out = ROOT / "monsters"
    ids = []
    for m in data:
        mid = m["id"]
        ids.append(mid)
        save_png(out / f"{mid}.png", frame(m, "idle", 0))
        for kind, n in FRAMES.items():
            save_png(out / f"{mid}_{kind}_sheet.png", sheet([frame(m, kind, i) for i in range(n)]))
        from make_gear import sheet_of
    rows = [[frame(m, "idle", 0) for m in data[i:i + 8]] for i in range(0, len(data), 8)]
    save_png(ROOT / "preview_monsters.png", sheet_of(rows), 3)
    anim = [[frame(m, "attack", k) for k in range(4)] + [frame(m, "idle", k) for k in range(4)] for m in data[:8]]
    save_png(ROOT / "preview_monster_frames.png", sheet_of(anim), 3)
    print(len(ids), "monsters")
