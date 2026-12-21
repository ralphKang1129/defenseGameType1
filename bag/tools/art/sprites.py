#!/usr/bin/env python3
"""시안 스프라이트. python3 tools/art/sprites.py <출력 루트(assets)>"""
import sys, os
sys.path.insert(0, os.path.dirname(__file__))
from pixel import *

def slime():
    cv = Canvas()
    g = (96, 205, 112)
    cv.ellipse(16, 19.5, 12.5, 11, g, clip=lambda x, y: y <= 27)
    cv.rect(5, 25, 26, 27, g)            # 납작한 바닥
    cv.set(4, 26, g); cv.set(27, 26, g)
    # 광택
    for p in [(9, 12), (10, 11), (11, 10), (12, 10), (9, 13)]:
        cv.set(*p, (210, 255, 215), True)
    # 눈
    for ex in (10, 18):
        cv.rect(ex, 16, ex + 3, 21, W, True)
        cv.rect(ex + 1, 18, ex + 2, 21, K, True)
        cv.set(ex + 1, 18, W, True)
    cv.line(14, 24, 17, 24, (40, 90, 50), True)   # 입
    cv.set(13, 23, (40, 90, 50), True); cv.set(18, 23, (40, 90, 50), True)
    cv.set(7, 22, (255, 140, 150), True); cv.set(8, 22, (255, 140, 150), True)
    cv.set(23, 22, (255, 140, 150), True); cv.set(24, 22, (255, 140, 150), True)
    return cv

def bat():
    cv = Canvas()
    p = (130, 90, 190)
    wing = (96, 62, 150)
    # 날개
    cv.poly([(14, 12), (2, 6), (3, 14), (6, 13), (8, 19), (11, 16), (14, 21)], wing)
    cv.poly([(18, 12), (30, 6), (29, 14), (26, 13), (24, 19), (21, 16), (18, 21)], wing)
    for (x0, y0, x1, y1) in [(14, 13, 4, 8), (14, 15, 7, 15), (18, 13, 28, 8), (18, 15, 25, 15)]:
        cv.line(x0, y0, x1, y1, (70, 40, 120), True)
    # 몸/머리
    cv.ellipse(16, 17, 5.5, 6.5, p)
    cv.poly([(11, 11), (10, 4), (14, 9)], p)    # 귀
    cv.poly([(21, 11), (22, 4), (18, 9)], p)
    cv.poly([(11, 10), (11, 6), (13, 9)], (255, 150, 190), True)
    cv.poly([(21, 10), (21, 6), (19, 9)], (255, 150, 190), True)
    # 눈
    for ex in (12, 18):
        cv.rect(ex, 14, ex + 1, 16, (255, 70, 80), True)
        cv.set(ex, 14, (255, 220, 220), True)
    # 송곳니
    cv.set(14, 20, W, True); cv.set(18, 20, W, True)
    cv.line(14, 19, 18, 19, (60, 30, 70), True)
    cv.set(14, 20, W, True); cv.set(18, 20, W, True)
    # 배
    cv.ellipse(16, 21, 3, 2.5, (170, 130, 220))
    return cv

def knight():
    cv = Canvas()
    steel = (170, 180, 200)
    # 다리
    cv.rect(12, 24, 14, 29, (90, 100, 130)); cv.rect(17, 24, 19, 29, (90, 100, 130))
    cv.rect(11, 29, 14, 30, (60, 60, 80)); cv.rect(17, 29, 20, 30, (60, 60, 80))
    # 몸통
    cv.rect(11, 14, 20, 24, steel)
    cv.rect(13, 16, 18, 22, (200, 210, 230))
    cv.line(15, 16, 15, 23, (110, 120, 150), True); cv.line(16, 16, 16, 23, (110, 120, 150), True)
    cv.rect(11, 22, 20, 23, (140, 90, 50), True)             # 허리띠
    cv.rect(15, 22, 16, 23, (240, 200, 70), True)
    # 팔
    cv.rect(9, 15, 10, 21, steel); cv.rect(21, 15, 22, 20, steel)
    # 투구
    cv.rect(11, 5, 20, 13, steel)
    cv.rect(12, 4, 19, 5, steel)
    cv.rect(12, 8, 19, 10, K, True)                          # 얼굴 틈
    cv.set(13, 9, (120, 220, 255), True); cv.set(18, 9, (120, 220, 255), True)
    cv.line(15, 6, 16, 13, (130, 140, 165), True)
    # 깃털
    cv.poly([(15, 4), (17, 0), (20, 2), (18, 5)], (230, 60, 70), True)
    # 방패
    cv.poly([(2, 15), (9, 15), (9, 23), (5.5, 28), (2, 23)], (70, 110, 190))
    cv.line(5, 15, 5, 26, (240, 200, 70), True)
    cv.line(3, 19, 8, 19, (240, 200, 70), True)
    # 검
    cv.rect(25, 5, 26, 19, (225, 232, 245))
    cv.set(25, 5, W, True); cv.set(26, 4, W, True)
    cv.rect(23, 19, 28, 20, (210, 160, 50), True)
    cv.rect(25, 21, 26, 23, (110, 70, 40), True)
    cv.set(25, 24, (240, 200, 70), True)
    return cv

if __name__ == "__main__":
    root = sys.argv[1]
    for kind, name, fn in [("monsters", "mon_slime", slime), ("monsters", "mon_bat", bat), ("heroes", "hero_knight", knight)]:
        save_png(finish(fn()), os.path.join(root, kind, name + ".png"))
        print("saved", kind, name)
