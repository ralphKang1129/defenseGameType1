import sys, os, random, math
sys.path.insert(0, os.path.dirname(__file__))
from art_lib import *
from PIL import Image, ImageDraw, ImageFilter

ROOT = sys.argv[1] if len(sys.argv) > 1 else "assets"
os.makedirs(ROOT + "/items", exist_ok=True)
os.makedirs(ROOT + "/env", exist_ok=True)
random.seed(7)

# ───────── 아이템 아이콘 ─────────
GOLD = (236, 190, 80)
BLUE = (96, 150, 230)


def badge(c, slot):
    if slot:  # 자리 아이템: 육각 룬석
        pts = [(50 + 40 * math.cos(math.radians(a)), 50 + 40 * math.sin(math.radians(a))) for a in range(30, 390, 60)]
        c.poly(pts, (90, 70, 50), OUT, 2.0)
        pts2 = [(50 + 33 * math.cos(math.radians(a)), 50 + 33 * math.sin(math.radians(a))) for a in range(30, 390, 60)]
        c.poly(pts2, (140, 110, 70))
    else:  # 유닛 장비: 둥근 메달
        c.circle(50, 50, 40, (50, 70, 120), OUT, 2.0)
        c.circle(50, 50, 33, (80, 115, 185))
        c.arc(50, 50, 33, 200, 320, (160, 195, 245), 3)


def sym_bolt(c):
    c.poly([(56, 18), (34, 54), (48, 54), (42, 82), (68, 44), (53, 44)], (255, 225, 90), OUT, 1.6)


def sym_target(c):
    for r, col in ((24, (240, 240, 240)), (16, (220, 80, 80)), (8, (240, 240, 240)), (3.5, (220, 80, 80))):
        c.circle(50, 50, r, col, OUT, 1.2)


def sym_power(c):
    c.poly([(50, 16), (66, 40), (57, 40), (57, 78), (43, 78), (43, 40), (34, 40)], (255, 140, 80), OUT, 1.6)


def sym_resonance(c):
    c.circle(40, 50, 17, (130, 220, 255, 200), OUT, 1.4)
    c.circle(60, 50, 17, (255, 160, 220, 200), OUT, 1.4)
    c.arc(50, 50, 29, 220, 320, (255, 255, 255), 2.4)


def sym_jar(c):
    c.ellipse(50, 60, 21, 20, (200, 130, 70), OUT, 1.6)
    c.rrect(38, 34, 62, 44, 3, (170, 100, 55), OUT, 1.4)
    c.circle(50, 60, 9, (255, 215, 80), OUT, 1.2)
    c.line([(50, 55), (50, 65)], (190, 140, 30), 2.0)


def sym_triple(c):
    for x, y in ((50, 30), (33, 62), (67, 62)):
        c.circle(x, y, 10, (255, 230, 120), OUT, 1.4)
    c.line([(50, 30), (33, 62), (67, 62), (50, 30)], (255, 255, 255, 160), 1.4)


def sym_blade(c):
    c.poly([(66, 14), (74, 22), (40, 62), (32, 60)], (230, 236, 245), OUT, 1.5)
    c.rrect(26, 56, 46, 66, 2, GOLD, OUT, 1.3)
    c.line([(32, 66), (22, 80)], (120, 80, 55), 5.0)


def sym_boots(c):
    c.poly([(34, 24), (54, 24), (54, 52), (72, 62), (72, 76), (30, 76), (30, 60), (34, 60)], (180, 120, 70), OUT, 1.6)
    c.poly([(54, 36), (74, 22), (66, 42)], (255, 255, 255), OUT, 1.2)


def sym_eye(c):
    c.poly([(16, 50), (34, 34), (66, 34), (84, 50), (66, 66), (34, 66)], (250, 250, 250), OUT, 1.6)
    c.circle(50, 50, 13, (70, 160, 100), OUT, 1.4)
    c.circle(50, 50, 6, OUT)
    c.circle(46, 46, 2.5, (255, 255, 255))


def sym_clover(c):
    for dx, dy in ((-9, -9), (9, -9), (-9, 9), (9, 9)):
        c.circle(50 + dx, 50 + dy, 11, (110, 210, 120), OUT, 1.3)
    c.circle(50, 50, 6, (255, 240, 150), OUT, 1.0)


def sym_orb(c):
    c.circle(50, 52, 22, (255, 130, 60), OUT, 1.6)
    c.circle(50, 52, 13, (255, 200, 90))
    c.circle(43, 44, 4.5, (255, 255, 255, 200))
    c.poly([(50, 14), (60, 32), (40, 32)], (255, 100, 50), OUT, 1.2)


def sym_snow(c):
    snowflake(c, 50, 50, 28, (240, 252, 255))


ITEMS = {
    "seal_haste": (True, sym_bolt), "stone_range": (True, sym_target), "altar_power": (True, sym_power),
    "resonance": (True, sym_resonance), "gold_jar": (True, sym_jar), "triple_seal": (True, sym_triple),
    "sharp_blade": (False, sym_blade), "swift_boots": (False, sym_boots), "eagle_eye": (False, sym_eye),
    "balance_charm": (False, sym_clover), "blast_orb": (False, sym_orb), "frost_charm": (False, sym_snow),
}
for iid, (slot, fn) in ITEMS.items():
    c = Canvas(96)
    c.g = 1.0
    badge(c, slot)
    fn(c)
    c.done().save(f"{ROOT}/items/{iid}.png")

# ───────── 배경 ─────────
W, H = 720, 1280
bg = Image.new("RGB", (W, H))
bd = ImageDraw.Draw(bg)
for y in range(H):
    t = y / H
    bd.line([(0, y), (W, y)], fill=(int(20 + 6 * t), int(44 - 6 * t), int(40 - 4 * t)))
for _ in range(5200):
    x, y = random.randrange(W), random.randrange(H)
    g = random.randint(-14, 16)
    h = random.randint(5, 12)
    bd.line([(x, y), (x + random.randint(-3, 3), y - h)], fill=(30 + g, 74 + g * 2, 56 + g), width=2)
for _ in range(90):
    x, y = random.randrange(W), random.randrange(H)
    col = random.choice([(240, 220, 130), (230, 140, 160), (160, 190, 245)])
    bd.ellipse([x - 3, y - 3, x + 3, y + 3], fill=col)
    bd.ellipse([x - 1, y - 1, x + 1, y + 1], fill=(255, 245, 200))
for _ in range(28):
    x, y = random.randrange(W), random.randrange(H)
    r = random.randint(8, 18)
    bd.ellipse([x - r, y - r * 0.6, x + r, y + r * 0.6], fill=(70, 84, 86))
    bd.ellipse([x - r + 3, y - r * 0.6 + 2, x + r - 5, y + r * 0.6 - 4], fill=(96, 110, 112))
bg = bg.filter(ImageFilter.GaussianBlur(0.6))
vig = Image.new("L", (W, H), 0)
vd = ImageDraw.Draw(vig)
vd.ellipse([-W * 0.35, -H * 0.2, W * 1.35, H * 1.2], fill=255)
vig = vig.filter(ImageFilter.GaussianBlur(140))
dark = Image.new("RGB", (W, H), (6, 14, 18))
bg = Image.composite(bg, dark, vig)
bg.save(f"{ROOT}/env/bg.png")

# ───────── 지면(링 길) ─────────
G = 640
SSg = 2
gr = Image.new("RGBA", (G * SSg, G * SSg), (0, 0, 0, 0))
gd = ImageDraw.Draw(gr)
cx = cy = G * SSg // 2
def disc(r, fill):
    gd.ellipse([cx - r * SSg, cy - r * SSg, cx + r * SSg, cy + r * SSg], fill=fill)
disc(318, (30, 56, 48, 255))
disc(312, (52, 92, 66, 255))
disc(300, (60, 104, 72, 255))
# 길(링): 외곽 r≈250
disc(290, (110, 100, 80, 255))
disc(212, (60, 104, 72, 255))
for _ in range(260):
    a = random.uniform(0, math.tau)
    r = random.uniform(222, 280)
    x, y = cx + math.cos(a) * r * SSg, cy + math.sin(a) * r * SSg
    s = random.uniform(8, 15) * SSg
    col = random.choice([(150, 140, 120), (128, 118, 98), (168, 158, 136)])
    gd.ellipse([x - s, y - s * 0.7, x + s, y + s * 0.7], fill=col, outline=(80, 72, 60), width=SSg)
# 안쪽 광장
disc(150, (70, 120, 82, 255))
disc(142, (84, 134, 92, 255))
gr = gr.resize((G, G), Image.LANCZOS)
gr.save(f"{ROOT}/env/ground.png")

# ───────── 마을 ─────────
v = Canvas(256)
v.g = 0.86
v.shadow(50, 84, 40, 8)
def house(x, y, w, roof):
    v.rrect(x - w, y - 4, x + w, y + 20, 3, (236, 220, 180), OUT, 1.6)
    v.poly([(x - w - 4, y - 2), (x, y - 20), (x + w + 4, y - 2)], roof, OUT, 1.8)
    v.rrect(x - 3.5, y + 6, x + 3.5, y + 20, 1.5, (120, 80, 55), OUT, 1.1)
    v.rrect(x - w + 3, y + 2, x - w + 9, y + 8, 1, (140, 200, 240), OUT, 0.9)
house(26, 56, 13, (200, 80, 60))
house(74, 56, 13, (70, 130, 190))
# 중앙 탑
v.rrect(38, 22, 62, 74, 3, (214, 200, 170), OUT, 1.8)
v.poly([(34, 24), (50, 0), (66, 24)], (215, 70, 60), OUT, 1.8)
v.line([(50, 0), (50, -8)], (110, 80, 60), 2)
v.poly([(50, -8), (62, -3), (50, 2)], (255, 215, 70), OUT, 1.0)
v.rrect(45, 50, 55, 74, 4, (110, 75, 50), OUT, 1.3)
v.rrect(46, 30, 54, 40, 3, (140, 200, 240), OUT, 1.0)
v.circle(50, 14, 0.1, (0, 0, 0, 0))
v.done().save(f"{ROOT}/env/village.png")

# ───────── 칸 타일 ─────────
t = Canvas(96)
t.g = 1.0
t.circle(50, 52, 44, (36, 44, 48), OUT, 1.6)
t.circle(50, 50, 42, (104, 114, 118), OUT, 1.6)
t.circle(50, 50, 34, (78, 90, 96))
t.arc(50, 50, 38, 200, 320, (150, 162, 166), 3)
t.done().save(f"{ROOT}/env/slot.png")

# ───────── 앱 아이콘 ─────────
ic = Image.new("RGBA", (256, 256), (22, 34, 40, 255))
gimg = Image.open(f"{ROOT}/env/ground.png").resize((236, 236), Image.LANCZOS)
ic.alpha_composite(gimg, (10, 10))
vimg = Image.open(f"{ROOT}/env/village.png").resize((150, 150), Image.LANCZOS)
ic.alpha_composite(vimg, (53, 62))
for i, nm in enumerate(["fire_knight", "water_archer", "forest_ranger", "fire_mage"]):
    u = Image.open(f"{ROOT}/units/{nm}.png").resize((64, 64), Image.LANCZOS)
    pos = [(96, 10), (176, 96), (96, 180), (16, 96)][i]
    ic.alpha_composite(u, pos)
mask = Image.new("L", (256, 256), 0)
ImageDraw.Draw(mask).rounded_rectangle([0, 0, 255, 255], radius=48, fill=255)
out = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
out.paste(ic, (0, 0), mask)
out.save(f"{ROOT}/icon.png")
print("misc ok")
