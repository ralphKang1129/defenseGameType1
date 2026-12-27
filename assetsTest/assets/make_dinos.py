"""공룡 도트 생성기 (교배 방치형 mutant 용). 실행: python3 make_dinos.py
유전자(genes)로 부품을 조합해 그린다: body / head / back / tail / color / pattern / eye.
같은 부품 조합이면 항상 같은 그림이다. 종(species)은 유전자 프리셋이고, 교배로 섞인 돌연변이는 유전자 조합일 뿐이다.
스타일은 make_monsters.py 와 같다 (32x32, 1px 외곽선, 4단계 명암). 오른쪽을 본다."""
import json
import math
import random
from make_assets import ROOT, save_png
from make_gear import sheet_of
import make_monsters as mm
from make_monsters import Canvas, PH, N, finish, transform, flash, fade, tones

OUT = ROOT / "dinos"

COLORS = {   # 몸, 배, 포인트(무늬·가시)
    "green": ("5fb85a", "d2eb9c", "2f7a4a"),
    "red": ("cf5640", "f5cf9a", "7e2c2c"),
    "blue": ("4f86cc", "c4e2f2", "2c4c8e"),
    "purple": ("9060cc", "e6cff4", "4e2c80"),
    "yellow": ("dcb83e", "fff2b4", "8c6c1c"),
    "orange": ("e48a3a", "fbe0a8", "94481e"),
    "gray": ("7c8296", "c4cad8", "3a3e52"),
}
EYES = {"normal": (250, 250, 250), "red": (255, 90, 80), "gold": (255, 214, 70)}
BODIES = ("biped", "quad", "long")
HEADS = ("rex", "raptor", "horned", "round")
BACKS = ("none", "spikes", "plates", "sail")
TAILS = ("long", "club", "short")
PATTERNS = ("none", "stripes", "spots")

SPECIES = {   # 조합표 방식에서 쓰는 기본 종 = 유전자 프리셋
    "rex": dict(name="티라노", body="biped", head="rex", back="none", tail="long", color="green", pattern="none", eye="normal"),
    "raptor": dict(name="랩터", body="biped", head="raptor", back="none", tail="long", color="orange", pattern="stripes", eye="gold"),
    "trike": dict(name="트리케라", body="quad", head="horned", back="none", tail="short", color="blue", pattern="none", eye="normal"),
    "stego": dict(name="스테고", body="quad", head="round", back="plates", tail="club", color="purple", pattern="none", eye="normal"),
    "brachio": dict(name="브라키오", body="long", head="round", back="none", tail="long", color="yellow", pattern="spots", eye="normal"),
    "ankylo": dict(name="안킬로", body="quad", head="round", back="spikes", tail="club", color="gray", pattern="none", eye="red"),
}


def hexc(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def dark(c, f=.6):
    return tuple(int(v * f) for v in c)


def top_y(cx, cy, rx, ry, x):
    t = 1 - ((x - cx) / rx) ** 2
    return cy - ry * math.sqrt(t) if t > 0 else None


def draw(g):
    base, belly, acc = (hexc(h) for h in COLORS[g["color"]])
    sw = PH["sway"]
    cv = Canvas()
    body = g["body"]
    ground = 29

    # ---- 몸통 기하 ----
    if body == "biped":
        T = (14, 17.5, 7.5, 5.0)
        head_at = (21, 11)
    elif body == "quad":
        T = (14, 19.5, 9.0, 5.2)
        head_at = (24, 18)
    else:
        T = (11, 20.5, 7.5, 4.6)
        head_at = (25, 6)
    cx, cy, rx, ry = T

    # ---- 꼬리 ----
    tl = g["tail"]
    if body == "long":
        pts = [(5, 17), (0, 23 + sw), (0, 26 + sw), (6, 24)]
        tip = (1, 25 + sw)
    elif body == "biped":
        pts = [(9, 13), (2, 15 + sw), (0, 19 + sw), (1, 20 + sw), (9, 21)]
        tip = (1.5, 18 + sw)
    else:
        pts = [(7, 16), (1, 19 + sw), (0, 23 + sw), (1, 24 + sw), (7, 23)]
        tip = (1.5, 22 + sw)
    if tl == "short":
        pts = [(max(3, x), y) if x < 3 else (x, y) for x, y in pts]
        pts = [(x + 3 if x < 4 else x, y) for x, y in pts]
    cv.poly(pts, base)
    if tl == "club":
        cv.ellipse(tip[0] + 2.6, tip[1], 3.0, 3.0, base)
        cv.set(int(tip[0] + 1), int(tip[1] - 3), acc, True)
        cv.set(int(tip[0] + 3), int(tip[1] - 3), acc, True)

    # ---- 등 장식 (몸통 뒤) ----
    bk = g["back"]
    if bk == "sail":
        pts = [(int(cx - rx * .7), int(top_y(cx, cy, rx, ry, cx - rx * .7)) + 1)]
        for k, x in enumerate(range(int(cx - 5), int(cx + 6), 2)):
            pts.append((x, int(top_y(cx, cy, rx, ry, x)) - (6 if k % 2 == 0 else 4) + (1 if body == "long" else 0)))
        pts.append((int(cx + rx * .7), int(top_y(cx, cy, rx, ry, cx + rx * .7)) + 1))
        cv.poly(pts, acc, True)
        cv.line(pts[0][0], pts[0][1] + 1, pts[-1][0], pts[-1][1] + 1, dark(acc, .8), True)

    # ---- 먼 쪽 다리 ----
    def legs(xs, far):
        col = dark(base, .78) if far else base
        for x in xs:
            lw = 3 if body != "biped" else 3
            cv.rect(x, int(cy + ry - 2), x + lw - 1, ground - 2, col)
            cv.rect(x, ground - 1, x + lw, ground, col)  # 발
    if body == "biped":
        legs([8], True)
    elif body == "quad":
        legs([8, 19], True)
    else:
        legs([6, 16], True)

    legset = {(x, y) for y in range(N) for x in range(N) if cv.px[y][x] is not None and y > cy + ry - 2}
    # ---- 몸통 ----
    cv.ellipse(cx, cy, rx, ry, base)
    # 배
    for y in range(N):
        for x in range(N):
            if cv.px[y][x] == base and (x, y) not in legset and y >= cy + ry * .35 and ((x + .5 - cx) / rx) ** 2 + ((y + .5 - cy) / ry) ** 2 <= 1:
                cv.px[y][x] = belly

    # ---- 가까운 다리 ----
    if body == "biped":
        legs([12], False)
        thigh = (13, 22)
        cv.ellipse(thigh[0], thigh[1], 3.4, 4.2, base)
        cv.line(19, 18, 21, 21, base)   # 작은 팔
        cv.line(21, 21, 22, 21, acc, True)
    elif body == "quad":
        legs([11, 22], False)
    else:
        legs([9, 19], False)

    # ---- 목 / 머리 ----
    hx, hy = head_at
    if body == "biped":
        cv.poly([(17, 14), (19, 8), (24, 8), (22, 15)], base)
    elif body == "long":
        cv.poly([(15, 20), (17, 14), (22, 6), (26, 5), (25, 8), (22, 14), (19, 19)], base)
    else:
        cv.ellipse(hx - 4, hy - 1, 3.5, 3.5, base)
    hd = g["head"]
    if hd == "rex":
        cv.ellipse(hx, hy, 5.2, 3.6, base)
        cv.rect(hx + 2, hy, hx + 6, hy + 2, base)
        cv.rect(hx + 1, hy + 2, hx + 5, hy + 3, belly)  # 아래턱
        for t in (hx + 2, hx + 4, hx + 6):
            cv.set(t, hy + 3, (250, 250, 250), True)
        eye_at = (hx + 1, hy - 1)
    elif hd == "raptor":
        cv.ellipse(hx, hy, 4.4, 2.8, base)
        cv.rect(hx + 2, hy, hx + 6, hy + 1, base)
        cv.rect(hx + 1, hy + 2, hx + 5, hy + 2, belly)
        cv.set(hx + 5, hy + 2, (250, 250, 250), True)
        cv.set(hx + 3, hy + 2, (250, 250, 250), True)
        cv.poly([(hx - 3, hy - 2), (hx - 6, hy - 4), (hx - 4, hy - 1)], acc, True)  # 깃
        eye_at = (hx + 1, hy - 1)
    elif hd == "horned":
        cv.ellipse(hx - 2, hy - 1, 5.5, 5.0, acc)  # 프릴
        cv.ellipse(hx, hy, 4.2, 3.4, base)
        cv.rect(hx + 2, hy + 1, hx + 4, hy + 2, belly)
        for hxp, hyp, ex, ey in ((hx + 1, hy - 3, hx + 2, hy - 6), (hx + 4, hy, hx + 7, hy - 1)):
            cv.line(hxp, hyp, ex, ey, (240, 232, 205), True)
        eye_at = (hx, hy - 1)
    else:
        cv.ellipse(hx, hy, 4.6, 4.0, base)
        cv.rect(hx + 3, hy + 1, hx + 5, hy + 2, belly)
        eye_at = (hx + 1, hy - 1)
    # 눈
    ex, ey = eye_at
    ec = EYES[g["eye"]]
    if PH["blink"]:
        cv.set(ex, ey, mm.K, True)
        cv.set(ex + 1, ey, mm.K, True)
    else:
        cv.rect(ex, ey - 1, ex + 1, ey + 1, mm.K, True)
        cv.set(ex, ey - 1, ec, True)
        cv.set(ex + 1, ey, ec if g["eye"] != "normal" else mm.K, True)
    cv.set(ex + 1, ey - 1, (250, 250, 250), True)

    # ---- 등 장식 (몸통 위) ----
    if bk == "spikes":
        for x in range(int(cx - rx + 2), int(cx + rx - 1), 3):
            ty = top_y(cx, cy, rx, ry, x + .5)
            if ty is not None:
                t = int(ty)
                cv.poly([(x, t + 2), (x + 1, t - 2), (x + 2, t + 2)], acc, True)
    elif bk == "plates":
        for k, x in enumerate(range(int(cx - rx + 2), int(cx + rx - 1), 3)):
            ty = top_y(cx, cy, rx, ry, x + 1)
            if ty is not None:
                t = int(ty)
                h = 3 + (1 if k in (1, 2) else 0)
                cv.poly([(x, t + 1), (x + 1, t - h), (x + 3, t + 1)], acc, True)
                cv.set(x + 1, t - h + 1, dark(acc, 1.5) if max(acc) < 160 else acc, True)

    # ---- 무늬 ----
    pat = g["pattern"]
    if pat != "none":
        for y in range(N):
            for x in range(N):
                if cv.px[y][x] == base and (x, y) not in cv.fixed:
                    if pat == "stripes" and (x + y // 2) % 4 == 0 and x < hx - 3:
                        cv.px[y][x] = acc
                    elif pat == "spots" and (x * 7 + y * 13) % 11 == 0 and y < cy + ry - 2:
                        cv.px[y][x] = acc
    return cv


# ---------- 알 ----------
def egg(color, crack=0, wobble=0):
    base, belly, acc = (hexc(h) for h in COLORS[color])
    cv = Canvas()
    cx = 16 + wobble
    cv.ellipse(cx, 19.5, 7.2, 9.2, belly)
    cv.ellipse(cx, 17.5, 6.8, 7.0, belly)
    for sx_, sy_, big in ((11, 14, 2), (19, 12, 2), (17, 19, 3), (10, 22, 2), (20, 24, 2), (14, 27, 1)):
        for yy in range(sy_, sy_ + big):
            for xx in range(sx_ + wobble, sx_ + wobble + big + (1 if big == 3 else 0)):
                if cv.px[yy][xx] is not None:
                    cv.px[yy][xx] = base
    for yy in range(18, 19):   # 허리 띠
        for xx in range(N):
            if cv.px[yy][xx] is not None and (xx + yy) % 2 == 0:
                cv.px[yy][xx] = acc
    if crack:
        pts = [(cx, 11), (cx - 1, 13), (cx + 1, 15), (cx - 1, 17), (cx + 1, 19)]
        for a, b in zip(pts, pts[1:]):
            cv.line(a[0], a[1], b[0], b[1], mm.K, True)
        if crack > 1:
            cv.ellipse(cx, 12, 2.6, 2.0, (40, 30, 50), True)
            cv.set(cx - 1, 12, (255, 240, 120), True)
            cv.set(cx + 1, 12, (255, 240, 120), True)
    return cv


# ---------- 프레임 ----------
def frame(g, kind, i):
    PH.update(wing=0, flick=0, sway=0, blink=False)
    sx = sy = 1.0
    dx = dy = 0
    fl = 0.0
    al = 1.0
    if kind == "idle":
        sy = (1.0, 1.05, 1.0, 0.96)[i]
        sx = (1.0, 0.98, 1.0, 1.03)[i]
        PH.update(sway=(0, 1, 0, -1)[i], blink=(i == 2))
    elif kind == "attack":
        sx, sy = ((0.93, 1.08), (1.1, 0.94), (1.15, 0.96), (1.0, 1.0))[i]
        dx = (-2, 4, 6, 1)[i]
        PH.update(sway=(1, -1, -1, 0)[i])
        fl = (0, 0, 0.4, 0)[i]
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
    img = finish(transform(draw(g), sx, sy, dx, dy))
    if fl:
        img = flash(img, fl)
    return fade(img, al) if al < 1 else img


def egg_frame(color, i):
    wob, crack = ((0, 0), (1, 0), (-1, 0), (0, 1), (1, 1), (0, 2))[i]
    return finish(egg(color, crack, wob))


FRAMES = {"idle": 4, "attack": 4, "hurt": 2, "die": 4}


def sheet(frames):
    return [sum((f[y] for f in frames), []) for y in range(N)]


def random_genes(rnd):
    return dict(body=rnd.choice(BODIES), head=rnd.choice(HEADS), back=rnd.choice(BACKS), tail=rnd.choice(TAILS),
                color=rnd.choice(list(COLORS)), pattern=rnd.choice(PATTERNS), eye=rnd.choice(list(EYES)))


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for sid, sp in SPECIES.items():
        save_png(OUT / f"dino_{sid}.png", frame(sp, "idle", 0))
        for kind, n in FRAMES.items():
            save_png(OUT / f"dino_{sid}_{kind}_sheet.png", sheet([frame(sp, kind, i) for i in range(n)]))
    for color in COLORS:
        save_png(OUT / f"egg_{color}.png", egg_frame(color, 0))
        save_png(OUT / f"egg_{color}_hatch_sheet.png", sheet([egg_frame(color, i) for i in range(6)]))
    json.dump(dict(species=SPECIES, colors=COLORS, parts=dict(body=BODIES, head=HEADS, back=BACKS, tail=TAILS,
              pattern=PATTERNS, eye=list(EYES))), open(OUT / "_source.json", "w"), ensure_ascii=False, indent=1)
    # 미리보기: 기본 종, 돌연변이 조합 샘플(교배 결과 느낌), 알
    sp_list = list(SPECIES.values())
    save_png(ROOT / "preview_dinos.png", sheet_of([[frame(s, "idle", 0) for s in sp_list],
                                                    [frame(s, "attack", 2) for s in sp_list]]), 4)
    rnd = random.Random(7)
    muts = [random_genes(rnd) for _ in range(24)]
    save_png(ROOT / "preview_dino_mutants.png", sheet_of([[frame(m, "idle", 0) for m in muts[i:i + 8]] for i in range(0, 24, 8)]), 4)
    save_png(ROOT / "preview_dino_eggs.png", sheet_of([[egg_frame(c, k) for k in range(6)] for c in COLORS]), 3)
    print(len(SPECIES), "species")
