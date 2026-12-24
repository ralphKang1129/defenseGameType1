"""마왕 3종 + 함정 3종 개별 디자인 (정면, 셀 셰이딩)."""
import math
from make_monsters import Canvas, N
from monster_hand import hx, rp, E, R, P, U, part, fill, ln, px, mir, WHITE, DARK, eye
from monster_hand import PH

OP = {"sway": 0, "raise": 0, "blink": False}


def _blink():
    PH["blink"] = OP["blink"]


def pip():
    cv = Canvas()
    _blink()
    cape, robe, skin, steel, horn = rp("8a4ac8"), rp("6a3aa8"), rp("f2c8a0"), rp("8a92a8"), rp("f4ecd0")
    sw = OP["sway"]
    # 망토
    part(cv, P([(9, 14), (23, 14), (27 + sw, 29), (5 - sw, 29)]), cape)
    # 다리
    part(cv, R(12, 25, 14, 29), rp("3a2a4a"), rim=0)
    part(cv, R(18, 25, 20, 29), rp("3a2a4a"), rim=0)
    # 몸
    part(cv, R(11, 15, 21, 25), robe)
    part(cv, R(11, 22, 21, 23), rp("f7c23c"), rim=0)
    px(cv, [(15, 22), (16, 22)], hx("e5484d"))
    # 팔 + 홀 (지팡이)
    part(cv, R(8, 16, 10, 22), robe, rim=0)
    part(cv, R(22, 16, 24, 22 - OP["raise"] * 3), robe, rim=0)
    fill(cv, R(8, 22, 10, 23), skin[2])
    sy = 20 - OP["raise"] * 6
    ln(cv, 25, sy, 25, sy + 10, hx("5a3a2a"))
    ln(cv, 26, sy, 26, sy + 10, hx("3a2418"))
    fill(cv, E(25.5, sy - 1, 2.6, 2.6), hx("e08aff") if OP["raise"] else hx("b06ae0"))
    px(cv, [(24, sy - 2)], WHITE)
    # 큰 투구 + 뿔
    part(cv, P([(8, 8), (4, 0), (10, 2), (12, 7)]), horn, rim=0)
    part(cv, P([(24, 8), (28, 0), (22, 2), (20, 7)]), horn, rim=0)
    part(cv, E(16, 9, 8, 7), steel)
    part(cv, R(8, 9, 24, 10), rp("5a6278"), rim=0)
    # 얼굴
    fill(cv, E(16, 12, 5.2, 4.2), skin[2])
    px(cv, [(11, 12), (21, 12)], skin[1])
    if OP["blink"]:
        ln(cv, 12, 12, 14, 12, DARK)
        ln(cv, 18, 12, 20, 12, DARK)
    else:
        fill(cv, R(12, 11, 13, 13), DARK)
        fill(cv, R(19, 11, 20, 13), DARK)
        px(cv, [(12, 11), (19, 11)], WHITE)
    px(cv, [(10, 14), (11, 14), (21, 14), (22, 14)], hx("ffb0b8"))
    px(cv, [(15, 15), (16, 15)], hx("a85a5a"))
    px(cv, [(16, 3), (16, 4)], hx("e5484d"))
    return cv


def madam():
    cv = Canvas()
    _blink()
    hair, dress, skin = rp("ff7aa8"), rp("2a1a38"), rp("f6d8c8")
    sw = OP["sway"]
    # 긴 머리(뒤)
    part(cv, P([(8, 6), (24, 6), (26 + sw, 24), (22, 22), (10, 22), (6 - sw, 24)]), hair)
    # 드레스
    part(cv, P([(11, 15), (21, 15), (25 + sw, 29), (7 - sw, 29)]), dress)
    part(cv, P([(13, 15), (19, 15), (17, 29), (15, 29)]), rp("d04a7a"), rim=0)
    ln(cv, 8, 28, 24, 28, hx("d04a7a"))
    # 코르셋과 목걸이
    part(cv, R(12, 15, 20, 19), rp("d04a7a"), rim=0)
    px(cv, [(15, 15), (16, 15)], hx("ffd36a"))
    # 팔과 부채
    part(cv, R(8, 16, 10, 22), dress, rim=0)
    part(cv, R(22, 16, 24, 21 - OP["raise"] * 3), dress, rim=0)
    fill(cv, R(8, 22, 10, 23), skin[2])
    fy = 20 - OP["raise"] * 5
    part(cv, P([(25, fy), (30, fy - 6), (31, fy - 1), (29, fy + 4), (26, fy + 4)]), rp("d04a7a"), rim=0)
    ln(cv, 26, fy + 3, 30, fy - 4, hx("ffd0e0"))
    ln(cv, 27, fy + 3, 31, fy - 1, hx("ffd0e0"))
    # 머리, 뿔(박쥐 귀)
    part(cv, E(16, 10, 5.6, 5.4), skin)
    part(cv, U(E(16, 6.5, 6.4, 3.4), R(10, 6, 11, 12), R(21, 6, 22, 12)), hair, rim=0)
    part(cv, P([(9, 7), (5, 0), (12, 4)]), rp("3a2058"), rim=0)
    part(cv, P([(23, 7), (27, 0), (20, 4)]), rp("3a2058"), rim=0)
    if OP["blink"]:
        ln(cv, 13, 10, 14, 10, DARK)
        ln(cv, 18, 10, 19, 10, DARK)
    else:
        fill(cv, R(13, 9, 14, 11), DARK)
        fill(cv, R(18, 9, 19, 11), DARK)
        px(cv, [(13, 9), (18, 9)], hx("ff5a9a"))
    px(cv, [(15, 13), (16, 13)], hx("d03a5a"))
    px(cv, [(12, 12), (20, 12)], hx("ffb0b8"))
    return cv


def grum():
    cv = Canvas()
    skin, club = rp("6a8a5a"), rp("8a5636")
    sw = OP["sway"]
    # 다리
    part(cv, R(9, 24, 14, 29), skin, rim=0)
    part(cv, R(18, 24, 23, 29), skin, rim=0)
    part(cv, R(8, 28, 14, 29), rp("3a2a1a"), rim=0)
    part(cv, R(18, 28, 24, 29), rp("3a2a1a"), rim=0)
    # 몸통 (큰 배)
    part(cv, E(16, 20, 10.5, 7.5), skin)
    part(cv, E(16, 22, 6.5, 4.5), rp("88a878"), rim=0)
    part(cv, P([(7, 22), (25, 22), (23, 27), (9, 27)]), rp("5a3a2a"), rim=0)
    ln(cv, 8, 23, 24, 23, hx("c0a060"))
    # 가시 어깨 갑옷
    for cx in (6, 26):
        part(cv, E(cx, 15, 4, 3.4), rp("6a6a7a"), rim=0)
        fill(cv, P([(cx - 1.5, 13), (cx, 9), (cx + 1.5, 13)]), hx("c8c8d8"))
    # 팔
    part(cv, R(3, 16, 7, 23), skin, rim=0)
    part(cv, R(25, 16, 29, 23 - OP["raise"] * 4), skin, rim=0)
    part(cv, E(5, 24, 2.6, 2.4), skin, rim=0)
    # 몽둥이
    cy = 22 - OP["raise"] * 6 + sw * 0
    part(cv, P([(28, cy), (31, cy - 8), (31, cy - 14), (27, cy - 14), (26, cy - 8)]), club, rim=0)
    px(cv, [(28, cy - 11), (29, cy - 9), (28, cy - 6)], hx("c8c8d8"))
    # 머리
    part(cv, E(16, 9, 7, 6), skin)
    part(cv, P([(9, 5), (6, -1 if False else 0), (12, 3)]), rp("e8e0be"), rim=0)
    part(cv, P([(23, 5), (26, 0), (20, 3)]), rp("e8e0be"), rim=0)
    part(cv, R(12, 2, 20, 3), rp("f7c23c"), rim=0)
    if OP["blink"]:
        ln(cv, 11, 8, 14, 8, DARK)
        ln(cv, 18, 8, 21, 8, DARK)
    else:
        fill(cv, R(11, 8, 13, 9), hx("ffe07a"))
        fill(cv, R(19, 8, 21, 9), hx("ffe07a"))
        px(cv, [(12, 8), (20, 8)], DARK)
        ln(cv, 10, 6, 14, 7, DARK)
        ln(cv, 22, 6, 18, 7, DARK)
    fill(cv, R(11, 12, 21, 13), hx("2a1a1a"))
    fill(cv, P([(11, 12), (10, 8), (13, 12)]), hx("f4f0d8"))
    fill(cv, P([(21, 12), (22, 8), (19, 12)]), hx("f4f0d8"))
    return cv


OVERLORDS = {"overlord_pip": pip, "overlord_madam": madam, "overlord_grum": grum}


# ---------- 함정 ----------
def trap_spike():
    cv = Canvas()
    base, steel = rp("6a6a7a"), rp("d8e0f0")
    part(cv, P([(2, 22), (30, 22), (29, 29), (3, 29)]), base)
    for i, x in enumerate((6, 11, 16, 21, 26)):
        h = 14 if i % 2 == 0 else 11
        part(cv, P([(x - 2.5, 23), (x, 23 - h), (x + 2.5, 23)]), steel, rim=0)
        px(cv, [(x, 22 - h + 3)], WHITE)
    px(cv, [(5, 26), (12, 27), (20, 26), (26, 27)], hx("3a3a48"))
    px(cv, [(9, 25), (23, 25)], hx("a83030"))
    return cv


def trap_poison():
    cv = Canvas()
    liq = rp("6adf6a")
    part(cv, E(16, 26, 12, 3.5), rp("3a5a3a"), rim=0)
    part(cv, E(16, 25.5, 10, 2.5), liq, rim=0)
    # 병
    part(cv, E(16, 17, 6.5, 7), rp("c8e8d8"))
    part(cv, R(14, 7, 17, 11), rp("c8e8d8"), rim=0)
    part(cv, E(16, 6, 3, 1.5), rp("8a5636"), rim=0)
    part(cv, E(16, 19, 5, 5), liq, rim=0)
    px(cv, [(13, 14), (13, 15)], WHITE)
    px(cv, [(15, 16), (18, 18), (16, 21)], hx("d8ffb0"))
    # 해골 라벨
    fill(cv, E(16, 17, 2, 1.6), hx("f0f0e0"))
    px(cv, [(15, 17), (17, 17)], DARK)
    px(cv, [(11, 22), (21, 21), (7, 24)], hx("a8ff88"))
    return cv


def trap_snare():
    cv = Canvas()
    steel, dk = rp("a8b0c0"), rp("4a4a58")
    part(cv, E(16, 27, 13, 2.5), dk, rim=0)
    part(cv, R(5, 25, 27, 28), dk, rim=0)
    # 위아래 이빨 턱
    for sd in (0, 1):
        y0 = 23 if sd == 0 else 24
        for i in range(7):
            x = 5 + i * 3.8
            if sd == 0:
                fill(cv, P([(x, y0), (x + 1.9, y0 - 10 + (i % 2)), (x + 3.8, y0)]), steel[3] if i % 2 else steel[2])
            else:
                fill(cv, P([(x + 1, y0), (x + 2.9, y0 - 7), (x + 4.8, y0)]), steel[1])
    ln(cv, 4, 24, 28, 24, hx("2a2a38"))
    # 스프링과 사슬
    ln(cv, 28, 25, 31, 18, hx("c8c8d8"))
    fill(cv, E(30.5, 17, 1.5, 1.5), hx("c8c8d8"))
    px(cv, [(7, 15), (14, 14), (21, 14)], WHITE)
    px(cv, [(10, 26), (20, 26)], hx("a83030"))
    return cv


TRAPS = {"trap_spike": trap_spike, "trap_poison": trap_poison, "trap_snare": trap_snare}
