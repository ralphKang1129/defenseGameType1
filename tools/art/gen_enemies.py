import sys, os, random
sys.path.insert(0, os.path.dirname(__file__))
from art_lib import *

OUTDIR = sys.argv[1] if len(sys.argv) > 1 else "assets/enemies"
os.makedirs(OUTDIR, exist_ok=True)


def evil_eyes(c, cx=50, cy=52, gap=11, r=6.5, col=(255, 255, 255), pupil=OUT):
    for sx in (-1, 1):
        x = cx + sx * gap
        c.circle(x, cy, r, col, OUT, 1.3)
        c.circle(x - sx * 0.5, cy + 1.2, r * 0.5, pupil)
        c.circle(x - sx * 0.5 - 1.2, cy + 0.2, r * 0.18, (255, 255, 255))
        c.line([(x - sx * 8, cy - r - 4), (x + sx * 5, cy - r + 1.5)], OUT, 2.6)


def fangs(c, cx=50, cy=70, w=11):
    c.poly([(cx - w, cy), (cx + w, cy), (cx, cy + 4)], (60, 20, 30), OUT, 1.0)
    for sx in (-1, 1):
        c.poly([(cx + sx * 7, cy), (cx + sx * 3.5, cy), (cx + sx * 5.2, cy + 7)], (255, 255, 245), OUT, 0.9)


def legs(c, col, cy=84, n=3):
    for i in range(n):
        for sx in (-1, 1):
            x = 50 + sx * (12 + i * 8)
            c.line([(x - sx * 6, cy - 5), (x, cy + 4)], shade(col, 0.7), 4.0)


def normal(c):
    col = (225, 80, 85)
    c.shadow(50, 92, 28, 6)
    legs(c, col, 84, 2)
    c.ellipse(50, 60, 33, 28, col, OUT, 1.9)
    c.ellipse(50, 70, 20, 12, shade(col, 1.25))
    c.ellipse(39, 44, 9, 5, shade(col, 1.45))
    for sx in (-1, 1):
        c.poly([(50 + sx * 16, 38), (50 + sx * 26, 18), (50 + sx * 24, 42)], (250, 225, 190), OUT, 1.3)
    evil_eyes(c, 50, 54)
    fangs(c, 50, 70)


def swift(c):
    col = (250, 190, 50)
    c.shadow(50, 90, 22, 5)
    for i, y in enumerate((38, 50, 62)):
        c.line([(14 - i * 2, y), (34, y)], (255, 240, 180, 190), 2.6)
    c.poly([(30, 62), (46, 24), (70, 28), (80, 62), (66, 84), (40, 84)], col, OUT, 1.9)
    c.ellipse(58, 64, 14, 12, shade(col, 1.3))
    for i in range(3):
        c.poly([(44 + i * 9, 28 - i * 1.5), (47 + i * 9, 10 - i * 3), (52 + i * 9, 28 - i * 1.5)], (230, 100, 50), OUT, 1.1)
    evil_eyes(c, 58, 52, 9, 5.8)
    fangs(c, 58, 70, 8)
    legs(c, col, 88, 1)


def swarm(c):
    col = (60, 205, 150)
    c.shadow(50, 90, 20, 5)
    c.ellipse(50, 64, 27, 24, col, OUT, 1.9)
    c.ellipse(50, 72, 15, 9, shade(col, 1.3))
    c.circle(50, 56, 13, (255, 255, 255), OUT, 1.5)
    c.circle(50, 58, 6.5, OUT)
    c.circle(48, 56, 2.0, (255, 255, 255))
    c.line([(36, 42), (62, 46)], OUT, 2.4)
    c.arc(50, 76, 6, 20, 160, OUT, 1.6)
    for sx in (-1, 1):
        c.line([(50 + sx * 12, 42), (50 + sx * 20, 24)], shade(col, 0.7), 2.4)
        c.circle(50 + sx * 20, 23, 3.5, (255, 230, 120), OUT, 1.0)


def brute(c):
    col = (150, 105, 70)
    c.shadow(50, 94, 34, 6)
    for sx in (-1, 1):
        c.rrect(50 + sx * 30 - 11, 78, 50 + sx * 30 + 11, 94, 5, shade(col, 0.8), OUT, 1.5)
    c.rrect(14, 24, 86, 86, 24, col, OUT, 2.0)
    c.rrect(26, 56, 74, 84, 14, shade(col, 1.25))
    for x, y, r in ((24, 30, 8), (78, 34, 7), (68, 24, 5)):
        c.circle(x, y, r, shade(col, 0.72), OUT, 1.2)
    for sx in (-1, 1):
        c.circle(50 + sx * 38, 62, 11, shade(col, 0.9), OUT, 1.5)
    evil_eyes(c, 50, 48, 12, 6.0)
    for sx in (-1, 1):
        c.poly([(50 + sx * 14, 66), (50 + sx * 20, 66), (50 + sx * 19, 52)], (250, 245, 225), OUT, 1.3)
    c.line([(38, 68), (62, 68)], OUT, 2.4)


# ───── 보스 (더 크고 디테일하게) ─────
def gatekeeper(c):
    col = (70, 130, 215)
    c.shadow(50, 94, 36, 7)
    for sx in (-1, 1):
        c.ellipse(50 + sx * 18, 88, 11, 6, shade(col, 0.7), OUT, 1.4)
    c.ellipse(50, 58, 34, 33, col, OUT, 2.0)
    c.ellipse(50, 68, 22, 15, shade(col, 1.3))
    c.d.pieslice(c.B(15, 16, 85, 76), 180, 360, fill=(165, 175, 195), outline=OUT, width=c.W(1.9))
    c.rrect(40, 14, 60, 48, 4, shade((165, 175, 195), 0.85), OUT, 1.3)
    c.poly([(44, 16), (50, 2), (56, 16)], (235, 70, 60), OUT, 1.3)
    evil_eyes(c, 50, 54, 11, 5.5, (255, 255, 200))
    c.poly([(10, 50), (34, 50), (34, 76), (22, 92), (10, 76)], (90, 150, 230), OUT, 1.8)
    c.poly([(14, 54), (30, 54), (30, 73), (22, 85), (14, 73)], (200, 225, 250))
    c.line([(80, 90), (88, 16)], (130, 90, 60), 3.4)
    c.poly([(84, 20), (92, 20), (88, 2)], (225, 230, 240), OUT, 1.2)


def summoner(c):
    col = (130, 70, 190)
    c.shadow(50, 94, 32, 6)
    c.poly([(22, 90), (30, 38), (70, 38), (78, 90)], col, OUT, 1.9)
    c.poly([(36, 90), (40, 56), (60, 56), (64, 90)], shade(col, 1.25))
    c.d.pieslice(c.B(20, 6, 80, 66), 180, 360, fill=shade(col, 0.8), outline=OUT, width=c.W(1.9))
    c.ellipse(50, 42, 17, 13, (40, 25, 55), OUT, 1.4)
    for sx in (-1, 1):
        c.circle(50 + sx * 7, 42, 3.8, (255, 230, 90), OUT, 0.9)
    for (x, y, r, k) in ((14, 38, 6.5, 0), (86, 30, 5.5, 1), (80, 70, 5, 0), (18, 70, 4.5, 1)):
        c.circle(x, y, r, (190, 130, 250) if k else (110, 220, 255), OUT, 1.1)
        c.circle(x - 1.5, y - 1.5, r * 0.3, (255, 255, 255, 200))
    for sx in (-1, 1):
        c.circle(50 + sx * 26, 62, 6, shade(col, 1.1), OUT, 1.3)


def witch(c):
    col = (240, 110, 175)
    c.shadow(50, 94, 30, 6)
    c.ellipse(50, 66, 28, 24, col, OUT, 1.9)
    c.ellipse(50, 74, 17, 10, shade(col, 1.25))
    c.line([(8, 88), (92, 70)], (140, 95, 60), 3.6)
    for i in range(6):
        c.line([(84, 71 + i * 0.4), (98, 62 + i * 3)], (230, 190, 90), 2.0)
    evil_eyes(c, 50, 60, 10, 5.5, (255, 255, 255), (170, 30, 120))
    c.arc(50, 74, 6, 15, 165, OUT, 1.8)
    c.ellipse(50, 42, 36, 7, (60, 35, 90), OUT, 1.6)
    c.poly([(26, 41), (74, 41), (58, -2), (50, 6)], (75, 45, 110), OUT, 1.7)
    c.rrect(31, 33, 69, 41, 2, (240, 190, 60), OUT, 1.1)
    c.rrect(46, 31, 54, 43, 1.5, (250, 225, 120), OUT, 0.9)


def splitter(c):
    col = (155, 225, 60)
    c.shadow(50, 94, 34, 6)
    c.ellipse(50, 60, 38, 33, col + (235,), OUT, 2.0)
    c.ellipse(50, 74, 26, 14, shade(col, 1.25) + (220,))
    for (x, y, r) in ((28, 70, 7), (70, 72, 6), (60, 84, 4), (36, 48, 4.5)):
        c.circle(x, y, r, (230, 255, 160, 200), (110, 170, 40), 1.0)
    for (x, y, r) in ((50, 42, 8), (30, 56, 5.5), (70, 54, 6.5)):
        c.circle(x, y, r, (255, 255, 255), OUT, 1.3)
        c.circle(x, y + 1, r * 0.5, (170, 30, 60))
        c.circle(x - 1.2, y - 0.4, r * 0.18, (255, 255, 255))
    c.arc(50, 70, 11, 20, 160, OUT, 2.2)
    for sx in (-1, 1):
        c.poly([(50 + sx * 10, 70), (50 + sx * 7, 70), (50 + sx * 8.5, 76)], (255, 255, 245), OUT, 0.8)


def healer_king(c):
    col = (250, 215, 100)
    c.shadow(50, 94, 32, 6)
    c.poly([(20, 90), (30, 42), (70, 42), (80, 90)], (255, 245, 220), OUT, 1.9)
    c.poly([(40, 90), (43, 62), (57, 62), (60, 90)], (230, 200, 120))
    c.ellipse(50, 44, 24, 21, col, OUT, 1.9)
    c.ellipse(50, 52, 14, 8, shade(col, 1.25))
    evil_eyes(c, 50, 44, 9, 5.0, (255, 255, 255), (150, 40, 40))
    c.arc(50, 56, 5, 20, 160, OUT, 1.7)
    c.poly([(30, 26), (30, 10), (40, 20), (50, 4), (60, 20), (70, 10), (70, 26)], (255, 215, 70), OUT, 1.5)
    for x in (30, 50, 70):
        c.circle(x, 9 if x != 50 else 3, 2.6, (120, 220, 255), OUT, 0.9)
    c.arc(50, 12, 24, 200, 340, (255, 245, 170, 230), 2.4)
    c.line([(86, 92), (86, 28)], (170, 130, 60), 3.4)
    c.rrect(80, 36, 92, 41, 1.5, (255, 100, 100), OUT, 0.9)
    c.rrect(84, 31, 89, 49, 1.5, (255, 100, 100), OUT, 0.9)
    for sx in (-1, 1):
        c.circle(50 + sx * 27, 66, 6.5, col, OUT, 1.3)


NORMALS = {"normal": normal, "swift": swift, "swarm": swarm, "brute": brute}
BOSSES = {"gatekeeper": gatekeeper, "summoner": summoner, "witch": witch, "splitter": splitter, "healer_king": healer_king}

for k, fn in NORMALS.items():
    c = rig(128)
    fn(c)
    c.done().save(os.path.join(OUTDIR, k + ".png"))
for k, fn in BOSSES.items():
    c = rig(192)
    c.g = 0.9
    fn(c)
    c.done().save(os.path.join(OUTDIR, "boss_" + k + ".png"))
print("enemies:", len(NORMALS) + len(BOSSES))
