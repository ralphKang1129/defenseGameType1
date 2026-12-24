"""32x32, 16프레임 애니메이션 에셋 생성기. 실행: python3 make_animations.py"""
import math
import struct
import zlib

from make_assets import ROOT, save_png

S, FRAMES, DELAY_MS = 32, 16, 70
OUT = ROOT / "animations"
INK = (30, 20, 36, 255)


def hexa(code):
    return tuple(int(code[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


def ramp(codes):
    return [hexa(c) for c in codes.split()]


GOLD = ramp("7a3b1e b0621f dc9426 f7c23c ffe478 fffbd0")
CYAN = ramp("173a66 1f5f99 2a8fc4 4cc4dc 96ebe6 eafffb")
RED = ramp("4e1030 85193c bd2b47 e54b55 ff8a7a ffe0d0")
GREEN = ramp("0f3b35 17664a 2a9a55 5ccc5e a8ee7c eeffd0")


def pick(colors, value):
    return colors[max(0, min(len(colors) - 1, int(value * len(colors))))]


def canvas():
    return [[(0, 0, 0, 0)] * S for _ in range(S)]


def outline(img):
    out = [row[:] for row in img]
    for y in range(S):
        for x in range(S):
            if not img[y][x][3] and any(
                    0 <= a < S and 0 <= b < S and img[b][a][3]
                    for a, b in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1))):
                out[y][x] = INK
    return out


def sparkle(img, x, y, size):
    white = (255, 255, 255, 255)
    for d in range(-size, size + 1):
        for px, py in ((x + d, y), (x, y + d)):
            if 0 <= px < S and 0 <= py < S:
                img[py][px] = white


def coin(t):
    """반 바퀴가 한 주기. 앞뒤 면이 같아서 자연스럽게 이어진다."""
    img = canvas()
    angle = math.pi * t
    squash = max(abs(math.cos(angle)), 0.08)
    thick = 3.5 * math.sin(angle) * (1 if math.cos(angle) >= 0 else -1)
    cx, cy, r = 15.5, 15.5, 12.5
    front, back = cx + thick / 2, cx - thick / 2

    def radius_at(x, y, center):
        return math.hypot((x - center) / squash, y - cy)

    for y in range(S):
        for x in range(S):
            if any(radius_at(x, y, back + (front - back) * i / 8) <= r for i in range(9)):
                img[y][x] = GOLD[1 if y % 3 == 0 else 2]
            d = radius_at(x, y, front)
            if d > r:
                continue
            u, v = (x - front) / squash, y - cy
            light = 0.62 - (u + v) / (r * 4)
            if d > r - 2:
                light += 0.2 if u + v < 0 else -0.22
            star = abs(u) ** 0.7 + abs(v) ** 0.7
            if star < 6.6 ** 0.7:
                light = 0.85 if u < 0 else 0.4
            if abs(u + v - (t * 56 - 28)) < 2.5:
                light += 0.3
            img[y][x] = pick(GOLD, light)
    return outline(img)


def gem(t):
    """6각 쌍뿔을 실제로 돌려서 그린다. 60도가 한 주기."""
    img = canvas()
    spin = t * math.pi / 3
    ring = [(11 * math.cos(spin + i * math.pi / 3), -3, 11 * math.sin(spin + i * math.pi / 3))
            for i in range(6)]
    top, bottom = (0, -13, 0), (0, 14, 0)
    bob = math.sin(t * math.tau)
    light = (-0.55, -0.6, 0.58)
    for i in range(6):
        for tip in (top, bottom):
            a, b = ring[i], ring[(i + 1) % 6]
            if tip is bottom:
                a, b = b, a
            e1 = [a[k] - tip[k] for k in range(3)]
            e2 = [b[k] - tip[k] for k in range(3)]
            n = [e1[1] * e2[2] - e1[2] * e2[1], e1[2] * e2[0] - e1[0] * e2[2],
                 e1[0] * e2[1] - e1[1] * e2[0]]
            mid = [(tip[k] + a[k] + b[k]) / 3 for k in range(3)]
            if sum(n[k] * mid[k] for k in range(3)) < 0:
                n = [-v for v in n]
            if n[2] <= 0:
                continue
            length = math.sqrt(sum(v * v for v in n))
            shade = 0.18 + 0.8 * max(0, sum(n[k] * light[k] for k in range(3)) / length)
            pts = [(15.5 + p[0], 15.5 + p[1] + bob) for p in (tip, a, b)]
            for y in range(S):
                for x in range(S):
                    signs = [(q[0] - p[0]) * (y - p[1]) - (q[1] - p[1]) * (x - p[0])
                             for p, q in zip(pts, pts[1:] + pts[:1])]
                    if all(s >= -0.01 for s in signs) or all(s <= 0.01 for s in signs):
                        img[y][x] = pick(CYAN, shade)
    img = outline(img)
    frame = round(t * FRAMES)
    if frame in (2, 3, 4):
        sparkle(img, 10, 9, 2 if frame == 3 else 1)
    return img


def heart(t):
    """두근두근 두 번 뛴다."""
    img = canvas()
    beat = max(math.exp(-((t - 0.15) * 12) ** 2), 0.7 * math.exp(-((t - 0.4) * 12) ** 2))
    scale = 11 + 1.8 * beat
    for y in range(S):
        for x in range(S):
            u, v = (x - 15.5) / scale, -(y - 14.5) / scale
            if (u * u + v * v - 1) ** 3 - u * u * v ** 3 <= 0:
                value = 0.52 - u * 0.2 + v * 0.22
                if (u + 0.5) ** 2 + (v - 0.5) ** 2 < 0.04:
                    value = 0.99
                img[y][x] = pick(RED, value)
    return outline(img)


def potion(t):
    img = canvas()
    cx, cy, r = 15.5, 20, 10
    for y in range(S):
        for x in range(S):
            d = math.hypot(x - cx, y - cy)
            neck = abs(x - cx) < 4 and 6 <= y <= 12
            if d <= r or neck:
                surface = 17 + 1.3 * math.sin(x * 0.55 + t * math.tau)
                if y > surface and d <= r - 1:
                    value = 0.62 - (x - cx) / 30 - (y - cy) / 30
                    img[y][x] = pick(GREEN, 0.85 if y - surface < 1.2 else value)
                else:
                    img[y][x] = hexa("b9d4e8" if d > r - 1.5 or neck else "5d6f92")
            if abs(x - cx) < 5 and 3 <= y <= 6:
                img[y][x] = hexa("b98252" if x < cx else "85553a")
    for bx, phase in ((12, 0.0), (18, 0.45), (15, 0.75)):
        rise = (t + phase) % 1
        img[int(27 - rise * 9)][bx] = GREEN[4]
    for x, y in ((9, 16), (8, 17), (8, 18), (8, 19), (9, 22)):
        img[y][x] = (255, 255, 255, 255)
    return outline(img)


def torch(t):
    img = canvas()
    wave = t * math.tau
    for y in range(19, 31):
        for x in range(14, 18):
            img[y][x] = hexa("9a6440" if x < 16 else "6b4030")
    for y in range(18, 21):
        for x in range(12, 20):
            img[y][x] = hexa("8d93a8" if x < 16 else "5a5f78")
    flame = ramp("bd2b47 ec6a2c f7a52e ffd84a fff6b8")
    for y in range(2, 18):
        h = (17 - y) / 15
        sway = 2.2 * h * math.sin(wave + h * 5)
        width = 6.2 * math.sin(math.pi * min(1, 0.22 + h * 0.8)) + 0.7 * math.sin(2 * wave + y)
        for x in range(S):
            d = abs(x - 15.5 - sway) / max(width, 0.1)
            if d <= 1:
                img[y][x] = pick(flame, (1 - d) * 0.8 + (1 - h) * 0.45)
    img = outline(img)
    spark = (t * 2) % 1
    img[int(8 - spark * 7)][int(20 + 2 * math.sin(spark * 6))] = flame[3]
    return img


def save_apng(path, frames, scale=1, delays=None):
    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data))

    w, h = len(frames[0][0]) * scale, len(frames[0]) * scale
    out = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0))
    out += chunk(b"acTL", struct.pack(">II", len(frames), 0))
    seq = 0
    for i, frame in enumerate(frames):
        raw = b"".join((b"\x00" + b"".join(bytes(p) * scale for p in row)) * scale for row in frame)
        data = zlib.compress(raw, 9)
        out += chunk(b"fcTL", struct.pack(">IIIIIHHBB", seq, w, h, 0, 0, delays[i] if delays else DELAY_MS, 1000, 0, 0))
        seq += 1
        if i == 0:
            out += chunk(b"IDAT", data)
        else:
            out += chunk(b"fdAT", struct.pack(">I", seq) + data)
            seq += 1
    path.write_bytes(out + chunk(b"IEND", b""))


if __name__ == "__main__":
    OUT.mkdir(exist_ok=True)
    anims = {f.__name__: [f(i / FRAMES) for i in range(FRAMES)]
             for f in (coin, gem, heart, potion, torch)}

    for name, frames in anims.items():
        # 게임용: 16프레임을 가로로 이어 붙인 스프라이트 시트
        save_png(OUT / f"{name}_sheet.png", [sum((f[y] for f in frames), []) for y in range(S)])
        # 눈으로 확인용: 움직이는 PNG
        save_apng(OUT / f"{name}.png", frames, scale=6)

    bg, pad = (44, 38, 58, 255), 6
    showcase, still = [], []
    for i in range(FRAMES):
        sheet = [[bg] * (len(anims) * (S + pad) + pad) for _ in range(S + pad * 2)]
        for n, frames in enumerate(anims.values()):
            for y, row in enumerate(frames[i]):
                for x, color in enumerate(row):
                    if color[3]:
                        sheet[pad + y][pad + n * (S + pad) + x] = color
        showcase.append(sheet)
    save_apng(OUT / "showcase.png", showcase, scale=5)
    for i in (0, 3, 6, 9, 12):
        still += showcase[i]
    save_png(OUT / "frames_check.png", still, 4)
    print("done:", ", ".join(anims))
