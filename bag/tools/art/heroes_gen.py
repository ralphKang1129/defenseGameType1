#!/usr/bin/env python3
"""용사 도트 스프라이트. python3 tools/art/heroes_gen.py <assets 폴더> [sheet.png]"""
import sys, os, math
sys.path.insert(0, os.path.dirname(__file__))
from pixel import *
from monsters_gen import sheet, light

SKIN = (246, 211, 176)
STEEL = (170, 180, 200)
GOLD = (240, 200, 70)
BROWN = (120, 80, 46)

def legs(cv, c=(90, 100, 130), boot=(60, 60, 80)):
    cv.rect(12, 24, 14, 29, c); cv.rect(17, 24, 19, 29, c)
    cv.rect(11, 29, 14, 30, boot); cv.rect(17, 29, 20, 30, boot)

def torso(cv, c, trim=None):
    cv.rect(11, 14, 20, 24, c)
    cv.rect(9, 15, 10, 21, c); cv.rect(21, 15, 22, 21, c)
    cv.rect(9, 21, 10, 22, SKIN, True); cv.rect(21, 21, 22, 22, SKIN, True)
    if trim:
        cv.rect(11, 22, 20, 23, trim, True)

def robe(cv, c, trim, wide=True):
    cv.poly([(11, 13), (20, 13), (23 if wide else 21, 30), (8 if wide else 10, 30)], c)
    cv.rect(9, 15, 10, 21, c); cv.rect(21, 15, 22, 21, c)
    cv.rect(9, 21, 10, 22, SKIN, True); cv.rect(21, 21, 22, 22, SKIN, True)
    cv.line(16, 14, 16, 30, trim, True)
    cv.rect(8, 29, 23, 30, trim, True)

def head(cv, skin=SKIN, cy=9, eyec=K):
    cv.ellipse(16, cy, 5, 5, skin)
    cv.set(14, cy, eyec, True); cv.set(18, cy, eyec, True)
    cv.set(14, cy - 1, W, True); cv.set(18, cy - 1, W, True)
    cv.line(15, cy + 3, 17, cy + 3, (160, 80, 80), True)

def eyes_only(cv, cy, c):
    cv.rect(13, cy, 14, cy + 1, c, True); cv.rect(18, cy, 19, cy + 1, c, True)

def sword(cv, x, y, ln, blade=(225, 232, 245), guard=(210, 160, 50)):
    cv.rect(x, y - ln, x + 1, y, blade)
    cv.set(x, y - ln, W, True)
    cv.rect(x - 2, y, x + 3, y + 1, guard, True)
    cv.rect(x, y + 2, x + 1, y + 4, (110, 70, 40), True)

def staff(cv, x, top, orb, length=26, c=(120, 80, 50)):
    cv.line(x, top + 3, x, top + length, c, True)
    cv.ellipse(x + .5, top + 1.5, 2.6, 2.6, orb)
    cv.set(x - 1, top, W, True)

def bow(cv, x, c=(140, 90, 40)):
    for y in range(6, 27):
        t = (y - 16) / 10.0
        cv.set(x + round((1 - t * t) * 3), y, c, True)
    cv.line(x, 6, x, 26, (235, 235, 235), True)

def shield(cv, c, emblem):
    cv.poly([(2, 15), (9, 15), (9, 23), (5.5, 28), (2, 23)], c)
    cv.line(5, 15, 5, 26, emblem, True); cv.line(3, 19, 8, 19, emblem, True)

def pointy_hat(cv, c, trim, tip=0, h=11):
    cv.poly([(9, 8), (23, 8), (17 + tip, 8 - h)], c)
    cv.poly([(15, 8 - h + 2), (17 + tip, 8 - h), (19, 8 - h + 3)], c)
    cv.rect(8, 7, 23, 8, trim, True)

def hair(cv, c, cy=9):
    cv.ellipse(16, cy - 2, 5.6, 3.8, c, clip=lambda x, y: y <= cy - 1)
    cv.rect(11, cy - 2, 12, cy + 2, c); cv.rect(20, cy - 2, 21, cy + 2, c)

def beard(cv, c, cy=9):
    cv.poly([(11, cy + 1), (21, cy + 1), (19, cy + 9), (16, cy + 12), (13, cy + 9)], c)

def warrior():
    cv = Canvas(); legs(cv, (110, 80, 60)); torso(cv, (130, 135, 150), (90, 60, 40))
    cv.rect(11, 14, 20, 16, (160, 165, 180))
    head(cv); hair(cv, (150, 90, 50)); cv.rect(11, 6, 21, 7, (210, 60, 60), True)
    sword(cv, 25, 18, 13); shield(cv, (150, 110, 70), GOLD)
    return cv

def mage():
    cv = Canvas(); robe(cv, (70, 100, 210), GOLD)
    head(cv); beard(cv, (235, 235, 240)); pointy_hat(cv, (70, 100, 210), GOLD, tip=-1)
    cv.set(15, 4, GOLD, True)
    staff(cv, 26, 3, (110, 220, 255)); return cv

def rogue():
    cv = Canvas(); legs(cv, (50, 90, 70), (40, 40, 40)); torso(cv, (60, 120, 85), (40, 40, 40))
    cv.ellipse(16, 9, 6, 6, (50, 100, 70)); cv.ellipse(16, 10, 4, 3.5, (30, 30, 30), True)
    eyes_only(cv, 9, (255, 255, 255))
    for x in (6, 24):
        cv.poly([(x - 1, 20), (x + 1, 20), (x, 12)], (225, 232, 245)); cv.rect(x - 1, 20, x + 1, 21, GOLD, True); cv.rect(x, 22, x, 23, BROWN, True)
    return cv

def cleric():
    cv = Canvas(); robe(cv, (245, 245, 250), GOLD, wide=False)
    head(cv); hair(cv, (210, 170, 90))
    for a in range(0, 360, 20):
        cv.set(round(16 + math.cos(math.radians(a)) * 6), round(3 + math.sin(math.radians(a)) * 1.6), (255, 235, 140), True)
    cv.line(26, 8, 26, 27, (130, 90, 50), True); cv.rect(23, 6, 29, 7, GOLD, True); cv.rect(25, 3, 26, 11, GOLD, True)
    return cv

def archer():
    cv = Canvas(); legs(cv, (110, 80, 50), (70, 50, 30)); torso(cv, (90, 150, 80), (110, 70, 40))
    head(cv); hair(cv, (180, 120, 60))
    cv.poly([(10, 7), (22, 7), (19, 2), (13, 3)], (70, 130, 60)); cv.rect(9, 6, 22, 7, (50, 100, 45), True)
    cv.line(20, 3, 26, 0, (230, 70, 70), True); cv.line(21, 3, 26, 1, (230, 70, 70), True)
    bow(cv, 3)
    cv.rect(21, 12, 23, 22, (100, 65, 40)); cv.set(22, 11, (230, 230, 230), True)
    return cv

def king():
    cv = Canvas(); cv.poly([(8, 14), (23, 14), (26, 30), (5, 30)], (190, 40, 60))
    legs(cv, (60, 40, 90), (40, 30, 30)); torso(cv, (110, 70, 170), GOLD)
    cv.rect(11, 14, 20, 15, GOLD, True)
    head(cv); beard(cv, (210, 210, 220), 9)
    cv.poly([(10, 6), (10, 0), (13, 3), (16, -1), (19, 3), (22, 0), (22, 6)], GOLD, True)
    cv.set(16, 2, (230, 70, 80), True)
    sword(cv, 26, 20, 17, (255, 232, 130), GOLD)
    return cv

def saint():
    cv = Canvas()
    cv.poly([(1, 10), (11, 14), (11, 22), (3, 20)], (255, 255, 255)); cv.poly([(31, 10), (21, 14), (21, 22), (29, 20)], (255, 255, 255))
    robe(cv, (250, 250, 255), GOLD, wide=True)
    head(cv); hair(cv, (240, 220, 140))
    for a in range(0, 360, 15):
        cv.set(round(16 + math.cos(math.radians(a)) * 7), round(3 + math.sin(math.radians(a)) * 2), (255, 235, 120), True)
    staff(cv, 27, 3, (255, 235, 140), 26, GOLD); return cv

def berserker():
    cv = Canvas(); legs(cv, (110, 70, 50), (60, 40, 30)); torso(cv, (214, 150, 100))
    cv.rect(9, 15, 10, 22, (214, 150, 100)); cv.rect(21, 15, 22, 22, (214, 150, 100))
    cv.rect(11, 22, 20, 24, (120, 70, 40), True)
    cv.line(12, 17, 15, 19, (180, 40, 40), True); cv.line(19, 17, 16, 19, (180, 40, 40), True)
    head(cv, (226, 170, 120)); cv.line(13, 7, 15, 8, (180, 40, 40), True); cv.line(19, 7, 17, 8, (180, 40, 40), True)
    cv.rect(11, 5, 21, 6, (130, 80, 50), True)
    cv.poly([(11, 6), (7, 0), (13, 4)], (240, 228, 190), True); cv.poly([(21, 6), (25, 0), (19, 4)], (240, 228, 190), True)
    cv.line(26, 6, 26, 28, BROWN, True)
    cv.poly([(26, 5), (31, 7), (31, 14), (26, 16)], (200, 210, 225)); cv.poly([(26, 5), (22, 7), (22, 14), (26, 16)], (200, 210, 225))
    return cv

def paladin():
    cv = Canvas(); legs(cv, (200, 205, 220), (150, 150, 170)); torso(cv, (235, 240, 250), GOLD)
    cv.rect(11, 14, 20, 15, GOLD, True); cv.rect(15, 16, 16, 21, GOLD, True); cv.rect(13, 18, 18, 19, GOLD, True)
    cv.rect(11, 4, 20, 13, (235, 240, 250)); cv.rect(12, 8, 19, 9, K, True)
    cv.set(13, 9, (120, 220, 255), True); cv.set(18, 9, (120, 220, 255), True)
    cv.poly([(11, 6), (6, 2), (8, 8)], GOLD, True); cv.poly([(20, 6), (25, 2), (23, 8)], GOLD, True)
    cv.rect(15, 4, 16, 7, GOLD, True)
    shield(cv, (240, 245, 255), GOLD)
    cv.rect(26, 7, 27, 20, BROWN, True); cv.rect(23, 4, 30, 9, (210, 215, 230)); cv.rect(23, 4, 30, 5, GOLD, True)
    return cv

def assassin():
    cv = Canvas(); cv.poly([(9, 14), (22, 14), (26, 30), (6, 30)], (60, 40, 90))
    legs(cv, (40, 30, 60), (25, 20, 35)); torso(cv, (52, 40, 78), (120, 40, 70))
    cv.ellipse(16, 9, 6.2, 6.2, (48, 36, 72)); cv.ellipse(16, 10, 4.2, 3.2, (14, 10, 20), True)
    eyes_only(cv, 9, (255, 80, 110))
    cv.poly([(10, 14), (14, 17), (11, 22)], (120, 40, 70), True)
    for x in (5, 26):
        cv.poly([(x - 1, 22), (x + 1, 22), (x, 12)], (200, 215, 235)); cv.rect(x - 1, 22, x + 1, 23, (120, 40, 70), True)
    return cv

def archmage():
    cv = Canvas(); robe(cv, (200, 60, 50), GOLD)
    head(cv); beard(cv, (230, 230, 235)); pointy_hat(cv, (200, 60, 50), GOLD, tip=1, h=14)
    cv.set(16, 4, GOLD, True)
    staff(cv, 26, 2, (255, 190, 70))
    cv.ellipse(5, 8, 2.6, 2.6, (255, 120, 60), True); cv.set(4, 7, W, True)
    cv.line(2, 13, 8, 13, (255, 190, 70), True)
    return cv

def priest():
    cv = Canvas(); robe(cv, (240, 244, 225), (80, 170, 110), wide=False)
    head(cv); hair(cv, (150, 110, 70))
    cv.poly([(11, 6), (21, 6), (19, -1), (13, -1)], (240, 244, 225)); cv.rect(11, 5, 21, 6, GOLD, True)
    cv.rect(15, 0, 16, 4, GOLD, True); cv.rect(14, 1, 17, 2, GOLD, True)
    cv.rect(4, 17, 9, 24, (150, 60, 60)); cv.rect(4, 17, 5, 24, (110, 40, 40), True); cv.rect(6, 19, 7, 22, GOLD, True)
    staff(cv, 26, 5, (255, 235, 140), 24, GOLD)
    return cv

def ranger():
    cv = Canvas(); cv.poly([(9, 12), (23, 12), (26, 29), (6, 29)], (60, 120, 80))
    legs(cv, (90, 70, 50), (60, 45, 30)); torso(cv, (84, 140, 96), (110, 70, 40))
    head(cv); cv.ellipse(16, 7, 7, 6, (60, 120, 80), clip=lambda x, y: y <= 8)
    cv.rect(10, 7, 12, 11, (60, 120, 80)); cv.rect(20, 7, 22, 11, (60, 120, 80))
    cv.set(14, 9, K, True); cv.set(18, 9, K, True)
    bow(cv, 25); cv.rect(5, 13, 7, 22, (100, 65, 40)); cv.set(6, 12, (230, 230, 230), True)
    return cv

def slayer():
    cv = Canvas(); legs(cv, (70, 80, 100), (40, 44, 56)); torso(cv, (110, 124, 150), (60, 66, 84))
    cv.rect(11, 14, 20, 16, (140, 155, 180)); cv.rect(8, 14, 10, 17, (150, 165, 190)); cv.rect(21, 14, 23, 17, (150, 165, 190))
    cv.rect(11, 4, 20, 13, (120, 134, 160)); cv.rect(12, 8, 19, 10, K, True)
    cv.set(13, 9, (120, 220, 255), True); cv.set(18, 9, (120, 220, 255), True)
    cv.poly([(11, 6), (4, 0), (6, 5), (11, 9)], (232, 232, 240), True); cv.poly([(20, 6), (27, 0), (25, 5), (20, 9)], (232, 232, 240), True)
    cv.rect(25, 0, 27, 20, (130, 200, 255)); cv.set(25, 0, W, True); cv.rect(26, 2, 26, 18, (210, 240, 255), True)
    cv.rect(23, 20, 29, 21, GOLD, True); cv.rect(25, 22, 27, 25, BROWN, True)
    return cv

def sage():
    cv = Canvas(); robe(cv, (100, 60, 170), (200, 170, 255))
    head(cv); beard(cv, (240, 240, 250)); pointy_hat(cv, (100, 60, 170), (200, 170, 255), tip=-2, h=15)
    cv.set(14, 4, (200, 170, 255), True)
    staff(cv, 26, 2, (200, 168, 255))
    for (x, y) in [(3, 6), (5, 12), (2, 17)]:
        cv.rect(x, y, x + 1, y + 1, (200, 168, 255), True)
    return cv

def knight():
    import sprites
    return sprites.knight()

HEROES = [("hero_warrior", warrior), ("hero_mage", mage), ("hero_rogue", rogue), ("hero_cleric", cleric), ("hero_archer", archer),
          ("hero_knight", knight), ("boss_hero_king", king), ("boss_hero_saint", saint), ("hero_berserker", berserker),
          ("hero_paladin", paladin), ("hero_assassin", assassin), ("hero_archmage", archmage), ("hero_priest", priest),
          ("hero_ranger", ranger), ("boss_hero_slayer", slayer), ("boss_hero_sage", sage)]

if __name__ == "__main__":
    root = sys.argv[1]
    grids = []
    for name, fn in HEROES:
        g = finish(fn())
        grids.append(g)
        save_png(g, os.path.join(root, "heroes", name + ".png"))
    if len(sys.argv) > 2:
        sheet(grids, 8, sys.argv[2])
    print(len(HEROES), "heroes")
