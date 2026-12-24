"""용사 16종 도트 + 애니메이션 (hero_hand.py 의 개별 디자인). 실행: python3 make_heroes.py
시트: <id>_idle(4) / _walk(4) / _attack(4) / _hurt(2) / _die(4), 정적 그림 <id>.png"""
import json
from make_assets import ROOT, save_png
from make_monsters import transform, finish, flash, fade, N
from hero_hand import HP, HEROES, hero

FRAMES = {"idle": 4, "walk": 4, "attack": 4, "hurt": 2, "die": 4}


def frame(hid, kind, i):
    HP.update(step=0, swing=0, blink=False, bow=0)
    sx = sy = 1.0
    dx = dy = 0
    fl = 0.0
    al = 1.0
    if kind == "idle":
        sy = (1.0, 1.04, 1.0, 0.97)[i]
        HP.update(blink=(i == 2), swing=(0, 3, 0, -3)[i], step=(0, 1, 0, -1)[i] * 0)
    elif kind == "walk":
        HP["step"] = (1, 0, -1, 0)[i]
        dy = (0, -1, 0, -1)[i]
        HP["swing"] = (4, 0, -4, 0)[i]
    elif kind == "attack":
        HP["swing"] = (40, 95, 135, 30)[i]
        HP["bow"] = (0, 4, 6, 1)[i]
        dy = (-1, 2, 3, 0)[i]
        sx, sy = ((0.95, 1.06), (1.06, 0.95), (1.08, 0.95), (1.0, 1.0))[i]
    elif kind == "hurt":
        dx = (2, -1)[i]
        sx, sy = ((0.94, 1.04), (1.0, 1.0))[i]
        fl = (0.7, 0.0)[i]
        HP["blink"] = i == 0
    elif kind == "die":
        sx, sy = ((1.04, 0.92), (1.2, 0.7), (1.4, 0.45), (1.5, 0.25))[i]
        al = (1.0, 0.85, 0.55, 0.25)[i]
        fl = (0.5, 0.3, 0.1, 0.0)[i]
        HP["blink"] = True
    cv = transform(hero(HEROES[hid]), sx, sy, dx, dy)
    img = finish(cv)
    if fl:
        img = flash(img, fl)
    return fade(img, al) if al < 1 else img


def sheet(frames):
    return [sum((f[y] for f in frames), []) for y in range(N)]


if __name__ == "__main__":
    out = ROOT / "heroes"
    src = json.loads((out / "_source.json").read_text(encoding="utf-8"))
    for h in src:
        hid = h["id"]
        save_png(out / f"{hid}.png", frame(hid, "idle", 0))
        for kind, n in FRAMES.items():
            save_png(out / f"{hid}_{kind}_sheet.png", sheet([frame(hid, kind, i) for i in range(n)]))
    from make_gear import sheet_of
    rows = [[frame(h["id"], "idle", 0) for h in src[i:i + 8]] for i in range(0, len(src), 8)]
    save_png(ROOT / "preview_heroes.png", sheet_of(rows), 3)
    atk = [[frame(h["id"], "attack", k) for k in range(4)] + [frame(h["id"], "walk", k) for k in (0, 2)] for h in src[:8]]
    save_png(ROOT / "preview_hero_frames.png", sheet_of(atk), 3)
    print(len(src), "heroes")
