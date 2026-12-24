"""용사 개별 디자인 (정면 보기, 셀 셰이딩). make_heroes.py 가 사용한다."""
import math
from make_monsters import Canvas, N
from monster_hand import (hx, rp, E, R, P, U, part, fill, ln, px, mir, WHITE, DARK)

HP = {"step": 0, "swing": 0, "blink": False, "bow": 0}
SKIN = rp("f2c8a0")
IDLE_ANG = 14


def thick(cv, x0, y0, x1, y1, c, w=2):
    ln(cv, x0, y0, x1, y1, c)
    if w >= 2:
        dx, dy = x1 - x0, y1 - y0
        if abs(dx) >= abs(dy):
            ln(cv, x0, y0 + 1, x1, y1 + 1, c)
        else:
            ln(cv, x0 + 1, y0, x1 + 1, y1, c)


def weapon(cv, kind, hx_, hy_, ang, length, col, col2=None):
    a = math.radians(ang)
    dx, dy = math.sin(a), -math.cos(a)
    ex, ey = hx_ + dx * length, hy_ + dy * length
    wood = hx("8a5636")
    if kind in ("sword", "dagger", "greatsword"):
        thick(cv, hx_, hy_, hx_ - dx * 3, hy_ - dy * 3, hx("62392a"), 1)
        gx, gy = hx_ + dx * 1, hy_ + dy * 1
        px(cv, [(round(gx - dy * 2), round(gy + dx * 2)), (round(gx), round(gy)), (round(gx + dy * 2), round(gy - dx * 2))], col2 or hx("f7c23c"))
        thick(cv, hx_ + dx * 2, hy_ + dy * 2, ex, ey, col, 2 if kind != "dagger" else 1)
        px(cv, [(round(ex), round(ey))], WHITE)
    elif kind == "staff":
        thick(cv, hx_ - dx * length * .3, hy_ - dy * length * .3, ex, ey, wood, 1)
        fill(cv, E(ex + .5, ey + .5, 2.4, 2.4), col)
        px(cv, [(round(ex - 1), round(ey - 1))], WHITE)
    elif kind == "mace":
        thick(cv, hx_, hy_, ex, ey, wood, 1)
        fill(cv, E(ex + .5, ey + .5, 2.6, 2.6), col)
        px(cv, [(round(ex - 1), round(ey - 1))], WHITE)
    elif kind == "axe":
        thick(cv, hx_ - dx * 3, hy_ - dy * 3, ex, ey, wood, 1)
        px_ = -dy
        py_ = dx
        fill(cv, P([(ex - px_ * 1, ey - py_ * 1), (ex + px_ * 5 + dx * 2, ey + py_ * 5 + dy * 2), (ex + px_ * 5 - dx * 4, ey + py_ * 5 - dy * 4), (ex - dx * 3, ey - dy * 3)]), col)
        px(cv, [(round(ex + px_ * 4), round(ey + py_ * 4))], WHITE)
    elif kind == "bow":
        b = HP["bow"]
        for t in range(-9, 10):
            xx = hx_ + 2 + round((1 - (t / 9.0) ** 2) * 3)
            cv.set(xx, hy_ + t, wood, True)
        ln(cv, hx_ + 2, hy_ - 9, hx_ + 2 - b, hy_, hx("f0f0f0"))
        ln(cv, hx_ + 2 - b, hy_, hx_ + 2, hy_ + 9, hx("f0f0f0"))


def shield(cv, kind, c, trim):
    if kind == "round":
        part(cv, E(6.5, 21, 4.6, 4.6), c, rim=0)
        fill(cv, E(6.5, 21, 1.5, 1.5), trim[3])
    elif kind == "kite":
        part(cv, P([(2, 16), (11, 16), (11, 23), (6.5, 29), (2, 23)]), c, rim=0)
        ln(cv, 6, 17, 6, 26, trim[2])
        ln(cv, 3, 20, 9, 20, trim[2])
    elif kind == "cross":
        part(cv, P([(2, 16), (11, 16), (11, 23), (6.5, 28), (2, 23)]), c, rim=0)
        fill(cv, R(6, 17, 7, 25), hx("f7c23c"))
        fill(cv, R(3, 20, 10, 21), hx("f7c23c"))


def hero(h):
    """h: dict(skin, hair, hair_style, outfit, c1, c2, c3, helm, helm_c, weapon, wcol, shield, extra)"""
    cv = Canvas()
    sk = rp(h.get("skin", "f2c8a0"))
    c1, c2, c3 = rp(h["c1"]), rp(h.get("c2", h["c1"])), rp(h.get("c3", "5a4030"))
    step = HP["step"]
    sw = HP["swing"]
    outfit = h["outfit"]
    boots = rp(h.get("boots", "4a3428"))
    extra_back = h.get("back")
    if extra_back:
        extra_back(cv)
    # 다리
    if outfit != "robe":
        for x0, lift in ((12, max(0, step) * 2), (17, max(0, -step) * 2)):
            part(cv, R(x0, 24, x0 + 2, 28 - lift), c3, rim=0)
            part(cv, R(x0 - 1, 28 - lift, x0 + 3, 29 - lift), boots, rim=0)
    # 몸통
    if outfit == "robe":
        hem = step
        part(cv, P([(11, 14), (21, 14), (24, 29), (8, 29)]), c1)
        part(cv, P([(14, 14), (18, 14), (19, 29), (13, 29)]), c2, rim=0)
        ln(cv, 9, 28, 23, 28, c2[1])
        px(cv, [(11 + hem, 29), (20 - hem, 29)], boots[1])
    elif outfit == "armor":
        part(cv, R(10, 14, 21, 24), c1)
        part(cv, R(13, 15, 18, 22), c2, rim=0)
        part(cv, R(10, 22, 21, 24), c3, rim=0)
        px(cv, [(15, 23), (16, 23)], hx("f7c23c"))
        part(cv, E(9, 15, 3.4, 3), c1, rim=0)
        part(cv, E(22, 15, 3.4, 3), c1, rim=0)
    else:  # tunic / cloak
        part(cv, R(10, 14, 21, 23), c1)
        part(cv, R(10, 21, 21, 22), c3, rim=0)
        px(cv, [(15, 21), (16, 21)], hx("f7c23c"))
        part(cv, P([(10, 22), (21, 22), (22, 26), (9, 26)]), c1, rim=0)
    # 팔
    part(cv, R(7, 15, 9, 21), c1 if outfit != "armor" else c1, rim=0)
    part(cv, R(22, 15, 24, 21), c1, rim=0)
    fill(cv, R(7, 21, 9, 22), sk[2])
    # 방패
    if h.get("shield"):
        shield(cv, h["shield"], c2 if h["shield"] != "cross" else c1, c2)
    fill(cv, R(22, 21, 24, 22), sk[2])
    # 머리
    part(cv, E(16, 9, 5.8, 5.4), sk)
    helm = h.get("helm", "bare")
    hc = rp(h.get("helm_c", h["c1"]))
    hair = rp(h.get("hair", "6a4a2a"))
    if helm in ("bare", "cap", "hood", "headband", "crown", "horns", "halo", "mask"):
        part(cv, U(E(16, 5.5, 6.2, 3.6), R(10, 5, 11, 10), R(21, 5, 22, 10)), hair if helm not in ("hood",) else hc, rim=0)
    # 눈
    if HP["blink"]:
        ln(cv, 13, 10, 14, 10, DARK)
        ln(cv, 18, 10, 19, 10, DARK)
    else:
        fill(cv, R(13, 9, 14, 11), DARK)
        fill(cv, R(18, 9, 19, 11), DARK)
        px(cv, [(13, 9), (18, 9)], WHITE)
    px(cv, [(16, 12), (15, 12)], sk[0])
    if helm == "helm":
        part(cv, U(E(16, 8, 6.4, 6.2), R(10, 8, 21, 10)), hc)
        fill(cv, R(11, 9, 20, 11), hx("1a1428"))
        px(cv, [(13, 10), (14, 10), (18, 10), (19, 10)], hx(h.get("visor", "8fd8ff")))
        part(cv, E(16, 3, 1.5, 3.5), rp(h.get("plume", "d03a3a")), rim=0) if h.get("plume") else None
    elif helm == "hat":
        part(cv, E(16, 6, 9.5, 1.8), hc, rim=0)
        part(cv, P([(11, 6), (15, -2 if False else 0), (18, 0), (21, 6)]), hc)
        fill(cv, R(11, 5, 21, 5), rp(h.get("band", "f7c23c"))[2])
    elif helm == "hood":
        part(cv, U(E(16, 8, 7, 6.8), R(9, 8, 22, 14)), hc)
        fill(cv, E(16, 10, 4.8, 4), sk[2])
        fill(cv, R(13, 9, 14, 11), DARK) if not HP["blink"] else None
        fill(cv, R(18, 9, 19, 11), DARK) if not HP["blink"] else None
    elif helm == "cap":
        part(cv, E(16, 5, 6.4, 3), hc, rim=0)
        part(cv, P([(21, 6), (27, 2), (22, 4)]), rp(h.get("plume", "e84a4a")), rim=0)
    elif helm == "crown":
        part(cv, P([(11, 6), (11, 1), (13.5, 3.5), (16, 0), (18.5, 3.5), (21, 1), (21, 6)]), rp("f7c23c"), rim=0)
        px(cv, [(16, 2)], hx("e5484d"))
    elif helm == "horns":
        part(cv, P([(10, 5), (6, -1 if False else 0), (12, 3)]), rp("e8e0be"), rim=0)
        part(cv, P([(22, 5), (26, 0), (20, 3)]), rp("e8e0be"), rim=0)
        part(cv, E(16, 5, 6.2, 2.6), hc, rim=0)
    elif helm == "mitre":
        part(cv, P([(11, 6), (13, 0), (16, -1 if False else 1), (19, 0), (21, 6)]), hc)
        ln(cv, 16, 1, 16, 5, hx("f7c23c"))
        ln(cv, 14, 3, 18, 3, hx("f7c23c"))
    elif helm == "mask":
        part(cv, R(11, 11, 21, 14), hc, rim=0)
        fill(cv, R(13, 9, 14, 10), DARK)
    if helm == "halo":
        for a in range(0, 360, 18):
            cv.set(round(16 + math.cos(math.radians(a)) * 7), round(1 + math.sin(math.radians(a)) * 1.6), hx("fff3a0"), True)
    if h.get("beard"):
        part(cv, P([(11, 11), (21, 11), (19, 19), (16, 21), (13, 19)]), rp(h["beard"]), rim=0)
        fill(cv, R(13, 10, 14, 11), DARK) if False else None
    # 무기 (오른손)
    wk = h.get("weapon")
    if wk:
        ang = IDLE_ANG + sw
        weapon(cv, wk, 23, 21, ang, h.get("wlen", 14), hx(h.get("wcol", "d8e0f0")) if wk in ("sword", "dagger", "greatsword", "axe") else hx(h.get("wcol", "6ad0ff")), None)
    if h.get("weapon2"):
        weapon(cv, h["weapon2"], 8, 21, -IDLE_ANG - sw * .8, h.get("wlen", 14) - 3, hx(h.get("wcol", "d8e0f0")))
    ex = h.get("extra")
    if ex:
        ex(cv)
    return cv


def cape(c1):
    return lambda cv: part(cv, P([(9, 14), (23, 14), (26, 29), (6, 29)]), rp(c1), rim=0)


HEROES = {
    "hero_warrior": dict(outfit="armor", c1="d8dde8", c2="b0b8c8", c3="7a5a3a", hair="6a3a1a", helm="headband", weapon="sword", wcol="e8f0ff", shield="round", wlen=15,
                         extra=lambda cv: fill(cv, R(10, 5, 22, 6), hx("e5484d"))),
    "hero_mage": dict(outfit="robe", c1="3f78d0", c2="9ec4ff", hair="e8e8f0", helm="hat", helm_c="2b3aa0", weapon="staff", wcol="7ad8ff", wlen=18, c3="2b3aa0"),
    "hero_rogue": dict(outfit="cloak", c1="4a6a5a", c2="3a5248", c3="3a2a24", helm="hood", helm_c="3a5248", weapon="dagger", weapon2="dagger", wcol="d8e8f0", wlen=9, boots="2a2420"),
    "hero_cleric": dict(outfit="robe", c1="f0e8c8", c2="d8c070", hair="b08a4a", helm="bare", weapon="mace", wcol="f7c23c", wlen=14, c3="d8c070",
                        extra=lambda cv: (fill(cv, R(15, 16, 16, 21), hx("f7c23c")), fill(cv, R(13, 18, 18, 19), hx("f7c23c")))),
    "hero_archer": dict(outfit="tunic", c1="5a9a4a", c2="3a6a34", c3="6a4a2a", hair="8a5a2a", helm="cap", helm_c="3a6a34", plume="e84a4a", weapon="bow", wlen=0),
    "hero_knight": dict(outfit="armor", c1="e8e8f0", c2="b8c0d0", c3="8a92a8", helm="helm", helm_c="e8e8f0", plume="d03a3a", weapon="sword", wcol="e8f0ff", shield="kite", wlen=15,
                        back=cape("a8284a")),
    "boss_hero_king": dict(outfit="armor", c1="f7c23c", c2="d8a020", c3="8a5a1a", hair="c8902a", helm="crown", weapon="greatsword", wcol="f4f8ff", wlen=18, back=cape("c02a2a"), shield="round"),
    "boss_hero_saint": dict(outfit="robe", c1="ffffff", c2="ffe8a0", hair="f3e27a", helm="halo", weapon="staff", wcol="ffe07a", wlen=18, c3="ffe8a0",
                            back=lambda cv: (part(cv, P([(14, 16), (3, 6), (4, 14), (2, 20), (11, 21)]), rp("fff8d8"), rim=0), part(cv, P(mir([(14, 16), (3, 6), (4, 14), (2, 20), (11, 21)])), rp("fff8d8"), rim=0))),
    "hero_berserker": dict(outfit="tunic", c1="e8553a", c2="a83020", c3="5a3a2a", skin="e8b088", hair="5a2a1a", helm="horns", helm_c="8a8a98", weapon="axe", wcol="d8e0f0", wlen=15, boots="3a2a1a",
                           extra=lambda cv: (ln(cv, 11, 15, 14, 20, hx("a83020")), ln(cv, 20, 15, 17, 20, hx("a83020")))),
    "hero_paladin": dict(outfit="armor", c1="cfe4ff", c2="f7c23c", c3="8aa0c8", helm="helm", helm_c="cfe4ff", plume="f7c23c", visor="ffe07a", weapon="mace", wcol="ffe07a", shield="cross", wlen=14, back=cape("3a68c8")),
    "hero_assassin": dict(outfit="cloak", c1="5a4a7a", c2="3a2a5a", c3="2a2040", helm="hood", helm_c="3a2a5a", weapon="dagger", weapon2="dagger", wcol="c8b8ff", wlen=10, boots="1a1428",
                          extra=lambda cv: fill(cv, R(12, 11, 20, 13), hx("2a2040"))),
    "hero_archmage": dict(outfit="robe", c1="ff9a4a", c2="ffd86a", hair="e8e0d0", helm="hat", helm_c="d8501a", band="ffe07a", weapon="staff", wcol="ff7a2a", wlen=19, beard="f0e8e0", c3="ffd86a"),
    "hero_priest": dict(outfit="robe", c1="e8ffd0", c2="5cc85a", hair="d8d8d8", helm="mitre", helm_c="e8ffd0", weapon="staff", wcol="ffe07a", wlen=19, c3="5cc85a",
                        extra=lambda cv: (fill(cv, R(15, 16, 16, 22), hx("5cc85a")), fill(cv, R(13, 18, 18, 19), hx("5cc85a")))),
    "hero_ranger": dict(outfit="cloak", c1="7ac08a", c2="4a8a5a", c3="5a4a2a", helm="hood", helm_c="4a8a5a", weapon="bow", wlen=0, back=cape("3a6a44"), boots="3a2a1a"),
    "boss_hero_slayer": dict(outfit="armor", c1="9ad0ff", c2="5a90c8", c3="3a5a88", helm="horns", helm_c="9ad0ff", hair="dff6ff", weapon="greatsword", wcol="dff6ff", wlen=20, shield="kite", back=cape("2a4a88")),
    "boss_hero_sage": dict(outfit="robe", c1="8a5ac8", c2="c8a8ff", hair="f0f0f8", helm="hat", helm_c="5a3a98", band="c8a8ff", weapon="staff", wcol="c8a8ff", wlen=20, beard="f0f0f8", c3="c8a8ff",
                           extra=lambda cv: [fill(cv, E(27, 10 + HP["step"], 2.2, 2.2), hx("c8a8ff")), px(cv, [(26, 9 + HP["step"])], WHITE)]),
}
