#!/usr/bin/env python3
"""마왕 도트 스프라이트. python3 tools/art/overlords_gen.py <assets 폴더> [sheet.png]"""
import sys, os
sys.path.insert(0, os.path.dirname(__file__))
from pixel import *
from monsters_gen import sheet

HORN = (236, 222, 170)

def pip():
    cv = Canvas()
    cape = (150, 80, 190)
    cv.poly([(7, 15), (24, 15), (28, 30), (3, 30)], shade(cape, .8))
    cv.ellipse(16, 24, 6, 5.5, cape)                      # 작은 몸
    cv.rect(12, 28, 14, 30, (50, 40, 70)); cv.rect(18, 28, 20, 30, (50, 40, 70))
    cv.ellipse(16, 15, 7.5, 7, (246, 214, 190))            # 얼굴
    cv.ellipse(16, 10, 10, 8.5, (74, 70, 96), clip=lambda x, y: y <= 15)   # 헐렁한 투구
    cv.rect(6, 10, 9, 16, (74, 70, 96)); cv.rect(23, 10, 26, 16, (74, 70, 96))
    cv.rect(10, 12, 21, 13, (50, 46, 70), True)
    cv.poly([(8, 8), (3, -1), (12, 5)], HORN, True); cv.poly([(24, 8), (29, -1), (20, 5)], HORN, True)
    for ex in (12, 18):
        cv.rect(ex, 14, ex + 2, 17, W, True); cv.rect(ex + 1, 15, ex + 2, 17, K, True)
    cv.set(13, 20, (60, 30, 50), True); cv.set(14, 21, (60, 30, 50), True); cv.set(15, 21, (60, 30, 50), True); cv.set(16, 20, (60, 30, 50), True)
    cv.rect(10, 18, 11, 18, (255, 140, 160), True); cv.rect(21, 18, 22, 18, (255, 140, 160), True)
    return cv

def madam():
    cv = Canvas()
    hair = (216, 90, 140); dress = (36, 26, 50)
    cv.poly([(8, 10), (24, 10), (27, 28), (5, 28)], hair)    # 긴 머리
    cv.poly([(10, 17), (22, 17), (26, 30), (6, 30)], dress)
    cv.rect(11, 17, 20, 18, (208, 74, 122), True)
    cv.rect(15, 18, 16, 24, (208, 74, 122), True)
    cv.ellipse(16, 11, 6.5, 6.5, (250, 224, 208))
    cv.poly([(9, 9), (23, 9), (21, 5), (11, 5)], hair)
    cv.rect(10, 6, 21, 9, hair)
    cv.poly([(10, 6), (7, -1), (13, 4)], (80, 40, 90), True); cv.poly([(21, 6), (24, -1), (18, 4)], (80, 40, 90), True)
    for ex in (13, 18):
        cv.rect(ex, 11, ex + 1, 13, K, True); cv.set(ex, 10, K, True); cv.set(ex - 1, 11, K, True)
    cv.rect(15, 15, 16, 15, (220, 50, 90), True)
    cv.rect(11, 14, 12, 14, (255, 150, 170), True); cv.rect(20, 14, 21, 14, (255, 150, 170), True)
    # 부채
    cv.poly([(24, 20), (30, 16), (31, 22), (26, 26)], (220, 60, 110), True)
    cv.line(24, 20, 27, 28, (110, 60, 50), True)
    return cv

def grum():
    cv = Canvas()
    g = (106, 138, 90)
    cv.rect(11, 27, 14, 30, shade(g, .7)); cv.rect(18, 27, 21, 30, shade(g, .7))
    cv.ellipse(16, 22, 10, 8.5, g)                        # 뚱뚱한 배
    cv.ellipse(16, 24, 6, 5, (160, 190, 140))
    cv.ellipse(5, 20, 3, 4.5, g); cv.ellipse(27, 20, 3, 4.5, g)
    cv.ellipse(16, 12, 8, 7, g)
    cv.rect(8, 7, 23, 9, (92, 84, 70)); cv.rect(10, 5, 21, 7, (92, 84, 70))     # 작은 뿔 투구
    cv.poly([(9, 7), (5, 0), (12, 5)], HORN, True); cv.poly([(22, 7), (26, 0), (19, 5)], HORN, True)
    for ex in (12, 18):
        cv.rect(ex, 11, ex + 2, 13, (255, 220, 90), True); cv.set(ex + 1, 12, K, True)
    cv.line(11, 10, 13, 11, K, True); cv.line(21, 10, 19, 11, K, True)
    cv.rect(11, 15, 21, 16, (50, 30, 30), True)
    cv.rect(12, 16, 13, 17, W, True); cv.rect(19, 16, 20, 17, W, True)
    cv.poly([(10, 16), (8, 11), (12, 15)], (250, 245, 225), True); cv.poly([(22, 16), (24, 11), (20, 15)], (250, 245, 225), True)
    return cv

OVERLORDS = [("overlord_pip", pip), ("overlord_madam", madam), ("overlord_grum", grum)]

if __name__ == "__main__":
    root = sys.argv[1]
    grids = []
    for name, fn in OVERLORDS:
        g = finish(fn())
        grids.append(g)
        save_png(g, os.path.join(root, "overlords", name + ".png"))
    if len(sys.argv) > 2:
        sheet(grids, 3, sys.argv[2])
    print(len(OVERLORDS), "overlords")
