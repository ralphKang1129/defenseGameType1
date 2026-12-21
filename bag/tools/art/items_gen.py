#!/usr/bin/env python3
"""장비/함정 아이콘 도트. python3 tools/art/items_gen.py <assets 폴더> [sheet.png]"""
import sys, os, math
sys.path.insert(0, os.path.dirname(__file__))
from pixel import *
from monsters_gen import sheet

GOLD = (240, 200, 70)
STEEL = (200, 210, 228)
WOOD = (130, 86, 48)

def tline(cv, x0, y0, x1, y1, c, w=2, fixed=False):
    for dx in range(w):
        for dy in range(w):
            cv.line(x0 + dx, y0 + dy, x1 + dx, y1 + dy, c, fixed)

def sword(cv, blade, guard, grip, big=False, gem=None):
    ln = 22 if big else 18
    tline(cv, 7, 24, 7 + ln, 24 - ln, blade, 3 if big else 2)
    tline(cv, 8, 22, 8 + ln - 2, 22 - ln + 2, light(blade), 1, True)
    cv.poly([(4, 21), (9, 26), (7, 28), (2, 23)], guard, True) if False else None
    tline(cv, 3, 20, 10, 27, guard, 2, True)
    tline(cv, 4, 27, 1, 30, grip, 2, True)
    cv.rect(1, 29, 2, 30, GOLD, True)
    if gem:
        cv.rect(6, 23, 7, 24, gem, True)

def light(c, f=.5):
    return (clamp(c[0] + (255 - c[0]) * f), clamp(c[1] + (255 - c[1]) * f), clamp(c[2] + (255 - c[2]) * f))

def gear_sword():
    cv = Canvas(); sword(cv, STEEL, (200, 160, 60), (110, 70, 40)); return cv

def gear_kingblade():
    cv = Canvas(); sword(cv, (255, 232, 130), GOLD, (150, 60, 60), True, (230, 60, 80))
    cv.set(22, 6, W, True); cv.set(27, 3, W, True); return cv

def gear_dragonslayer():
    cv = Canvas(); sword(cv, (120, 190, 250), (90, 100, 130), (70, 50, 40), True, (255, 80, 60))
    cv.set(24, 5, W, True); cv.set(18, 11, (230, 245, 255), True); return cv

def gear_shield():
    cv = Canvas()
    cv.poly([(5, 4), (27, 4), (27, 17), (16, 29), (5, 17)], (70, 110, 190))
    cv.poly([(8, 7), (24, 7), (24, 16), (16, 25), (8, 16)], (95, 140, 220))
    cv.rect(15, 7, 17, 24, GOLD, True); cv.rect(8, 13, 24, 15, GOLD, True)
    return cv

def gear_helm():
    cv = Canvas()
    cv.ellipse(16, 15, 11, 11, (160, 170, 190), clip=lambda x, y: y <= 18)
    cv.rect(5, 15, 26, 26, (160, 170, 190))
    cv.rect(9, 17, 22, 20, K, True); cv.rect(15, 17, 16, 26, (120, 130, 150), True)
    cv.poly([(13, 5), (16, -1), (19, 5)], (220, 60, 70), True)
    cv.rect(5, 24, 26, 26, (120, 130, 150), True)
    return cv

def gear_boots():
    cv = Canvas(); c = (150, 100, 56)
    for ox in (0, 12):
        cv.rect(4 + ox, 6, 10 + ox, 21, c); cv.rect(4 + ox, 21, 14 + ox, 26, c)
        cv.rect(3 + ox, 26, 15 + ox, 28, (70, 50, 30), True)
        cv.rect(4 + ox, 6, 10 + ox, 8, (230, 220, 190), True)
        cv.rect(5 + ox, 14, 9 + ox, 14, (240, 200, 70), True)
    return cv

def gear_book():
    cv = Canvas()
    cv.rect(6, 4, 25, 28, (110, 60, 170)); cv.rect(8, 6, 24, 26, (235, 225, 200), True)
    cv.rect(6, 4, 9, 28, (80, 40, 130), True)
    cv.poly([(16, 10), (17.5, 14), (22, 14.5), (18.5, 17.5), (19.5, 22), (16, 19.5), (12.5, 22), (13.5, 17.5), (10, 14.5), (14.5, 14)], (150, 90, 220), True)
    cv.rect(24, 12, 25, 18, GOLD, True)
    return cv

def gear_holy():
    cv = Canvas()
    cv.rect(15, 14, 17, 30, WOOD, True)
    cv.ellipse(16, 9, 6, 6, GOLD); cv.ellipse(16, 9, 3, 3, (60, 40, 20), True)
    cv.rect(15, 14, 17, 17, GOLD, True)
    cv.rect(10, 17, 22, 18, GOLD, True)
    for p in [(5, 5), (27, 5), (4, 12), (28, 11)]:
        cv.set(*p, (255, 245, 180), True)
    return cv

def gear_halo():
    cv = Canvas()
    for a in range(0, 360, 6):
        for r in (10.5, 9.5, 8.5):
            cv.set(round(16 + math.cos(math.radians(a)) * r), round(15 + math.sin(math.radians(a)) * r * 0.45), GOLD if r != 9.5 else (255, 240, 150))
    cv.poly([(1, 22), (7, 18), (9, 25), (4, 28)], (255, 255, 255)); cv.poly([(31, 22), (25, 18), (23, 25), (28, 28)], (255, 255, 255))
    cv.set(16, 6, W, True); cv.set(6, 14, W, True); cv.set(26, 14, W, True)
    return cv

def gear_ring():
    cv = Canvas()
    cv.ellipse(16, 19, 9, 9, GOLD); cv.ellipse(16, 19, 5.5, 5.5, (0, 0, 0)); 
    for y in range(32):
        for x in range(32):
            if ((x + .5 - 16) / 5.5) ** 2 + ((y + .5 - 19) / 5.5) ** 2 <= 1.0:
                cv.px[y][x] = None
    cv.poly([(12, 9), (20, 9), (22, 5), (16, 2), (10, 5)], (230, 60, 80), True)
    cv.set(14, 5, W, True); cv.set(15, 4, W, True)
    return cv

def gear_fang():
    cv = Canvas()
    cv.poly([(9, 3), (23, 3), (20, 14), (16, 29), (12, 14)], (245, 240, 225))
    cv.poly([(12, 6), (20, 6), (17, 15), (16, 22)], (255, 255, 255), True)
    cv.rect(8, 3, 24, 5, (130, 90, 50), True)
    cv.set(9, 7, (130, 90, 50), True); cv.set(23, 7, (130, 90, 50), True)
    return cv

def gear_cloak():
    cv = Canvas()
    cv.poly([(8, 4), (24, 4), (28, 29), (4, 29)], (80, 60, 120))
    cv.poly([(12, 6), (20, 6), (22, 29), (10, 29)], (60, 44, 96), True)
    cv.rect(7, 3, 25, 6, (110, 84, 160), True)
    cv.rect(15, 6, 17, 8, GOLD, True)
    for x in range(5, 28, 4):
        cv.set(x, 30, (60, 44, 96), True)
    return cv

def gear_charm():
    cv = Canvas()
    for a in range(200, 341, 10):
        cv.set(round(16 + math.cos(math.radians(a)) * 11), round(14 + math.sin(math.radians(a)) * 12), (200, 190, 160), True)
    cv.poly([(16, 14), (23, 19), (23, 26), (16, 31), (9, 26), (9, 19)], (70, 190, 150))
    cv.poly([(16, 17), (20, 20), (20, 25), (16, 28), (12, 25), (12, 20)], (130, 240, 200), True)
    cv.set(14, 20, W, True); cv.set(15, 19, W, True)
    cv.rect(14, 10, 17, 14, GOLD, True)
    return cv

def gear_staff():
    cv = Canvas()
    tline(cv, 7, 28, 22, 10, WOOD, 2, True)
    cv.ellipse(24, 7, 5.5, 5.5, (90, 190, 250)); cv.ellipse(24, 7, 3, 3, (180, 230, 255), True)
    cv.set(22, 5, W, True)
    cv.rect(20, 11, 23, 12, GOLD, True)
    for p in [(29, 2), (28, 12), (19, 2)]:
        cv.set(*p, (200, 235, 255), True)
    return cv

def gear_crown():
    cv = Canvas()
    cv.poly([(4, 24), (4, 9), (10, 16), (16, 6), (22, 16), (28, 9), (28, 24)], GOLD)
    cv.rect(4, 22, 27, 26, (210, 160, 50), True)
    for (x, c) in [(9, (230, 60, 80)), (16, (80, 170, 255)), (23, (90, 220, 130))]:
        cv.rect(x, 22, x + 1, 24, c, True)
    cv.set(16, 5, W, True); cv.set(4, 8, W, True); cv.set(28, 8, W, True)
    return cv

def gear_sagerobe():
    cv = Canvas()
    cv.poly([(10, 3), (22, 3), (28, 29), (4, 29)], (110, 70, 180))
    cv.rect(4, 3, 9, 14, (110, 70, 180)); cv.rect(23, 3, 28, 14, (110, 70, 180))
    cv.poly([(12, 3), (20, 3), (16, 9)], (50, 30, 90), True)
    cv.line(16, 9, 16, 29, (200, 170, 255), True); cv.rect(5, 27, 27, 28, (200, 170, 255), True)
    for p in [(11, 16), (21, 18), (12, 23), (20, 24)]:
        cv.rect(p[0], p[1], p[0] + 1, p[1] + 1, (230, 210, 255), True)
    return cv

def trap_spike():
    cv = Canvas()
    cv.rect(3, 23, 28, 28, (110, 100, 120))
    cv.rect(3, 23, 28, 24, (150, 140, 160), True)
    for i in range(5):
        x = 5 + i * 5
        cv.poly([(x - 2, 23), (x, 6 + (i % 2) * 3), (x + 2, 23)], (225, 232, 245))
        cv.line(x, 9 + (i % 2) * 3, x, 22, (255, 255, 255), True)
    return cv

def trap_poison():
    cv = Canvas()
    cv.ellipse(16, 24, 13, 5, (110, 200, 90)); cv.ellipse(16, 24, 9, 3, (150, 230, 120), True)
    cv.ellipse(10, 15, 3, 3, (130, 220, 110)); cv.ellipse(18, 10, 4, 4, (130, 220, 110)); cv.ellipse(23, 17, 2.5, 2.5, (130, 220, 110))
    cv.set(9, 14, W, True); cv.set(17, 9, W, True)
    cv.rect(14, 3, 15, 5, (150, 90, 200), True); cv.set(13, 4, (150, 90, 200), True)
    return cv

def trap_snare():
    cv = Canvas()
    cv.ellipse(16, 22, 12, 5.5, (150, 110, 60))
    for y in range(32):
        for x in range(32):
            if ((x + .5 - 16) / 8.5) ** 2 + ((y + .5 - 22) / 3.3) ** 2 <= 1.0:
                cv.px[y][x] = None
    cv.line(16, 17, 16, 6, (150, 110, 60), True); cv.line(17, 17, 17, 6, (150, 110, 60), True)
    cv.rect(5, 4, 8, 6, (110, 80, 50), True); cv.rect(23, 4, 26, 6, (110, 80, 50), True)
    cv.line(8, 5, 16, 6, (200, 160, 100), True); cv.line(17, 6, 24, 5, (200, 160, 100), True)
    cv.rect(10, 27, 11, 30, (100, 70, 40), True); cv.rect(21, 27, 22, 30, (100, 70, 40), True)
    return cv

ITEMS = [("gear_sword", gear_sword), ("gear_shield", gear_shield), ("gear_boots", gear_boots), ("gear_book", gear_book),
         ("gear_holy", gear_holy), ("gear_kingblade", gear_kingblade), ("gear_halo", gear_halo), ("gear_helm", gear_helm),
         ("gear_ring", gear_ring), ("gear_fang", gear_fang), ("gear_cloak", gear_cloak), ("gear_charm", gear_charm),
         ("gear_staff", gear_staff), ("gear_crown", gear_crown), ("gear_dragonslayer", gear_dragonslayer), ("gear_sagerobe", gear_sagerobe),
         ("trap_spike", trap_spike), ("trap_poison", trap_poison), ("trap_snare", trap_snare)]

if __name__ == "__main__":
    root = sys.argv[1]
    grids = []
    for name, fn in ITEMS:
        g = finish(fn())
        grids.append(g)
        save_png(g, os.path.join(root, "items", name + ".png"))
    if len(sys.argv) > 2:
        sheet(grids, 8, sys.argv[2])
    print(len(ITEMS), "items")
