"""도트 에셋 생성기. 실행: python3 make_assets.py  (추가 설치 필요 없음)"""
import math
import random
import struct
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parent
SIZE = 16

PALETTE = {
    "k": (26, 22, 37), "w": (244, 244, 240), "s": (242, 190, 150), "n": (110, 70, 52),
    "N": (160, 108, 68), "r": (208, 62, 74), "R": (142, 38, 62), "o": (236, 134, 48),
    "y": (250, 208, 66), "g": (98, 186, 76), "G": (50, 122, 70), "b": (68, 130, 220),
    "B": (44, 76, 150), "c": (126, 214, 232), "p": (150, 96, 190), "P": (94, 58, 130),
    "a": (168, 176, 190), "A": (100, 108, 128),
}


def rgb(key):
    return PALETTE[key] + (255,)


def blank(w=SIZE, h=SIZE):
    return [[(0, 0, 0, 0)] * w for _ in range(h)]


def sprite(art):
    """문자 그림(최대 14x14)을 가운데 아래에 놓고 외곽선을 두른다."""
    rows = art.split()
    width = max(len(r) for r in rows)
    img = blank()
    ox, oy = (SIZE - width) // 2, SIZE - 1 - len(rows)
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch != ".":
                img[oy + y][ox + x] = rgb(ch)
    return outline(img)


def outline(img):
    out = [row[:] for row in img]
    for y in range(SIZE):
        for x in range(SIZE):
            if img[y][x][3]:
                continue
            near = ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1))
            if any(0 <= a < SIZE and 0 <= b < SIZE and img[b][a][3] for a, b in near):
                out[y][x] = rgb("k")
    return out


def save_png(path, img, scale=1):
    path.parent.mkdir(parents=True, exist_ok=True)
    raw = bytearray()
    for row in img:
        line = b"".join(bytes(px) * scale for px in row)
        raw += (b"\x00" + line) * scale

    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data))

    head = struct.pack(">IIBBBBB", len(img[0]) * scale, len(img) * scale, 8, 6, 0, 0, 0)
    path.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", head)
                     + chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + chunk(b"IEND", b""))


CHARACTERS = {
    "hero": """
        ...nnnnnn...
        ..nnnnnnnn..
        ..nssssssn..
        ..nskssksn..
        ...ssssss...
        ..rrrrrrrr..
        .srbbbbbbrs.
        .s.bbyybb.s.
        ...bbbbbb...
        ...BB..BB...
        ...nn..nn...
    """,
    "mage": """
        .....pp.....
        ....pppp....
        ...pppppp...
        .PPPPPPPPPP.
        ...sksssk...
        ...wwsssw...
        ..pwwwwwwp..
        .sppwwwwpps.
        ..pppwwppp..
        ..pppyyppp..
        .PPPPPPPPPP.
    """,
    "slime": """
        ....gggg....
        ..gggggggg..
        .ggwgggggg..
        .gwgkggkggg.
        ggggkggkgggg
        gggggggggggg
        GGGGGGGGGGGG
    """,
    "bat": """
        P............P
        PP..p....p..PP
        PPP.pppppp.PPP
        PPPPpyppypPPPP
        PPPPpppppppPPP
        P.PP.pwwp.PP.P
        .....pppp.....
    """,
    "skeleton": """
        ...wwwwww...
        ..wwwwwwww..
        ..wkkwwkkw..
        ..wwwwwwww..
        ...wkwkww...
        .....ww.....
        ..wwwwwwww..
        .w..awwa..w.
        .w..wwww..w.
        ....w..w....
        ...ww..ww...
    """,
    "ghost": """
        ....wwww....
        ..wwwwwwww..
        .wwwwwwwwww.
        .wwkkwwkkww.
        .wwkkwwkkww.
        .wwwwwwwwww.
        .awwwkkwwwa.
        .awwwwwwwwa.
        .aw.aww.awa.
    """,
}

ITEMS = {
    "heart": """
        .rr...rr.
        rwrr.rrrr
        rwrrrrrrr
        rrrrrrrrR
        .rrrrrrR.
        ..rrrrR..
        ...rrR...
        ....R....
    """,
    "gem": """
        ..cccccc..
        .cwwccccb.
        cwccccccbb
        bccccccbbB
        .bccccbbB.
        ..bccbbB..
        ...bbbB...
        ....BB....
    """,
    "potion": """
        ...nn...
        ...aa...
        ...aa...
        ..awaa..
        .awrrra.
        arwrrrra
        arrrrrRa
        arrrrRRa
        .aRRRRa.
    """,
    "key": """
        .yyy.......
        y...y......
        y...yyyyyyy
        y...y...y.y
        .yyy....y.y
    """,
    "sword": """
        .........ww
        ........waw
        .......waw.
        ......waw..
        .y...waw...
        .yy.waw....
        ..yyaw.....
        ...yy......
        ..nyyy.....
        .nn..yy....
        nn.........
    """,
    "shield": """
        aaaaaaaaaa
        abbbyybbBa
        abbbyybbBa
        ayyyyyyyya
        abbbyybbBa
        abbbyybBBa
        .abbyyBBa.
        ..abyyBa..
        ....aa....
    """,
    "chest": """
        .NNNNNNNNNN.
        NNNNNNNNNNNN
        NnnnnnnnnnnN
        yyyyyyyyyyyy
        NNNNyyyyNNNN
        NNNNykkyNNNN
        NNNNNyyNNNNN
        nnnnnnnnnnnn
    """,
}


def shift_down(img):
    """숨쉬기 동작: 아래 3줄(발)은 두고 윗몸만 1픽셀 내린다."""
    cut = SIZE - 4
    return [blank()[0]] + img[:cut - 1] + img[cut:]


def coin(half_width):
    img = blank()
    for y in range(SIZE):
        for x in range(SIZE):
            dx, dy = (x - 7.5) / half_width, (y - 7.5) / 5.5
            d = dx * dx + dy * dy
            if d <= 1:
                img[y][x] = rgb("o" if d > 0.55 else "y")
    for y in range(5, 11):
        img[y][7] = rgb("w" if half_width > 2 else "o")
    return outline(img)


def noise_tile(base, specks, seed, count=34):
    rnd = random.Random(seed)
    img = [[rgb(base)] * SIZE for _ in range(SIZE)]
    for _ in range(count):
        img[rnd.randrange(SIZE)][rnd.randrange(SIZE)] = rgb(rnd.choice(specks))
    return img


def brick_tile(face, light, mortar, brick_w, brick_h):
    img = blank()
    for y in range(SIZE):
        offset = (y // brick_h % 2) * (brick_w // 2)
        for x in range(SIZE):
            bx, by = (x + offset) % brick_w, y % brick_h
            key = mortar if bx == 0 or by == 0 else light if by == 1 else face
            img[y][x] = rgb(key)
    return img


def tiles():
    grass_top = noise_tile("N", "nn", 3)
    rnd = random.Random(9)
    for x in range(SIZE):
        depth = 4 + rnd.randrange(3)
        for y in range(depth):
            grass_top[y][x] = rgb("G" if y == depth - 1 else "g")

    water = [[rgb("b")] * SIZE for _ in range(SIZE)]
    for x0, y0 in ((1, 3), (9, 7), (4, 12)):
        for i, dy in enumerate((1, 0, 0, 1)):
            water[y0 + dy][(x0 + i) % SIZE] = rgb("c")

    wood = blank()
    for y in range(SIZE):
        for x in range(SIZE):
            seam = y % 4 == 0 or (x == (y // 4 * 5 + 2) % SIZE)
            wood[y][x] = rgb("n" if seam else "N")

    return {
        "grass": noise_tile("g", "Gy", 1, 26),
        "grass_side": grass_top,
        "dirt": noise_tile("N", "nn", 3),
        "sand": noise_tile("y", "ow", 4, 22),
        "stone_floor": brick_tile("A", "a", "k", 8, 8),
        "brick_wall": brick_tile("R", "r", "k", 8, 4),
        "water": water,
        "wood": wood,
    }


def panel(w, h, face, light, dark):
    img = [[rgb(face)] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            if y == 1 or x == 1:
                img[y][x] = rgb(light)
            if y >= h - 3 or x == w - 2:
                img[y][x] = rgb(dark)
            if x in (0, w - 1) or y in (0, h - 1):
                img[y][x] = rgb("k")
    for y in (0, h - 1):
        for x in (0, w - 1):
            img[y][x] = (0, 0, 0, 0)
    return img


def bar(fill, ratio, w=48, h=8):
    img = [[rgb("k")] * w for _ in range(h)]
    end = 1 + round((w - 2) * ratio)
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            img[y][x] = rgb("A" if x >= end else "w" if y == 1 else fill)
    return img


def explosion(step):
    rnd = random.Random(step)
    img = blank()
    radius = 2 + step * 1.8
    for y in range(SIZE):
        for x in range(SIZE):
            d = math.hypot(x - 7.5, y - 7.5) + rnd.uniform(-1, 1)
            hollow = radius * (step - 1) / 4
            if hollow <= d <= radius:
                key = "w" if d < radius * 0.35 else "y" if d < radius * 0.65 else "o" if step < 3 else "r"
                img[y][x] = rgb(key)
    return img


def build():
    groups = {
        "characters": {}, "items": {}, "tiles": tiles(), "ui": {}, "effects": {},
    }
    for name, art in CHARACTERS.items():
        frame = sprite(art)
        groups["characters"][name + "_0"] = frame
        groups["characters"][name + "_1"] = shift_down(frame)
    for name, art in ITEMS.items():
        groups["items"][name] = sprite(art)
    for i, width in enumerate((5.5, 3.8, 1.6, 3.8)):
        groups["items"][f"coin_{i}"] = coin(width)
    for color, (face, light, dark) in {"blue": "bcB", "red": "roR", "green": "gyG"}.items():
        groups["ui"]["button_" + color] = panel(48, 16, face, light, dark)
    groups["ui"]["panel"] = panel(48, 48, "A", "a", "B")
    for name, color in (("hp", "r"), ("mp", "b"), ("exp", "y")):
        groups["ui"]["bar_" + name] = bar(color, 0.7)
        groups["ui"]["bar_" + name + "_full"] = bar(color, 1.0)
    for step in range(4):
        groups["effects"][f"explosion_{step}"] = explosion(step)
    return groups


def preview(groups, scale=4):
    """모든 에셋을 한 장에 모아 보여주는 이미지."""
    width, pad = 240, 4
    placed, x, y, row_h = [], pad, pad, 0
    for items in groups.values():
        for img in items.values():
            w, h = len(img[0]), len(img)
            if x + w + pad > width:
                x, y, row_h = pad, y + row_h + pad, 0
            placed.append((x, y, img))
            x, row_h = x + w + pad, max(row_h, h)
        x, y, row_h = pad, y + row_h + pad * 2, 0
    sheet = [[(58, 54, 72, 255)] * width for _ in range(y)]
    for px, py, img in placed:
        for j, row in enumerate(img):
            for i, color in enumerate(row):
                if color[3]:
                    sheet[py + j][px + i] = color
    save_png(ROOT / "_old_16px" / "preview.png", sheet, scale)


if __name__ == "__main__":
    groups = build()
    for group, items in groups.items():
        for name, img in items.items():
            save_png(ROOT / "_old_16px" / group / f"{name}.png", img)
    preview(groups)
    print({g: len(i) for g, i in groups.items()})
