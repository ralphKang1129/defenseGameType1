"""마왕 3종(대기/시전 시트)과 함정 3종 정적 그림 생성. 실행: python3 make_lords.py"""
from make_assets import ROOT, save_png
from make_monsters import transform, finish, flash, N
from monster_hand import PH
from overlord_hand import OP, OVERLORDS, TRAPS


def frame(oid, kind, i):
    OP.update(sway=0, raise_=0, blink=False)
    OP["raise"] = 0
    sx = sy = 1.0
    dy = 0
    if kind == "idle":
        sy = (1.0, 1.04, 1.0, 0.97)[i]
        OP.update(sway=(0, 1, 0, -1)[i], blink=(i == 2))
    else:  # cast
        OP["raise"] = (0, 1, 1, 0)[i]
        sx, sy = ((0.96, 1.05), (1.04, 1.04), (1.06, 1.02), (1.0, 1.0))[i]
        dy = (0, -1, -1, 0)[i]
    img = finish(transform(OVERLORDS[oid](), sx, sy, 0, dy))
    if kind == "cast" and i in (1, 2):
        img = flash(img, 0.25)
    return img


def sheet(frames):
    return [sum((f[y] for f in frames), []) for y in range(N)]


if __name__ == "__main__":
    out = ROOT / "lords"
    for oid in OVERLORDS:
        save_png(out / f"{oid}.png", frame(oid, "idle", 0))
        for kind in ("idle", "cast"):
            save_png(out / f"{oid}_{kind}_sheet.png", sheet([frame(oid, kind, i) for i in range(4)]))
    PH.update(blink=False)
    for tid, fn in TRAPS.items():
        save_png(out / f"{tid}.png", finish(fn()))
    from make_gear import sheet_of
    save_png(ROOT / "preview_lords.png", sheet_of([[frame(o, "idle", 0) for o in OVERLORDS] + [finish(f()) for f in TRAPS.values()]]), 5)
    print(len(OVERLORDS), "overlords,", len(TRAPS), "traps")
