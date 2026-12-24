import sys, os
sys.path.insert(0, os.path.dirname(__file__))
from art_lib import *

OUTDIR = sys.argv[1] if len(sys.argv) > 1 else "assets/units"
os.makedirs(OUTDIR, exist_ok=True)

SPECS = {
    "fire_knight":   dict(col=(214, 72, 64), head=lambda c: helmet(c), prop=lambda c: sword(c)),
    "fire_mage":     dict(col=(232, 110, 60), head=lambda c: wizard_hat(c, (200, 50, 40)), prop=lambda c: staff(c, (255, 150, 60))),
    "water_archer":  dict(col=(70, 160, 230), head=lambda c: (headband(c, (255, 255, 255)), feather(c)), prop=lambda c: bow(c)),
    "water_priest":  dict(col=(90, 170, 235), head=lambda c: hood(c, (200, 225, 250)), prop=lambda c: staff(c, (120, 220, 255))),
    "forest_ranger": dict(col=(70, 170, 90), head=lambda c: leaf_hat(c), prop=lambda c: bow(c, col=(110, 80, 50), size=36)),
    "forest_sage":   dict(col=(100, 190, 110), head=lambda c: leaf_hat(c, (60, 150, 80)), prop=lambda c: leaf_staff(c), after=lambda c: beard(c)),
    "ember_scout":   dict(col=(245, 150, 60), head=lambda c: headband(c, (255, 90, 60)), prop=lambda c: daggers(c), scale=0.9),
    "fire_bomber":   dict(col=(180, 70, 50), head=lambda c: goggles(c), prop=lambda c: bomb(c)),
    "ice_mage":      dict(col=(150, 215, 245), head=lambda c: ice_crown(c), prop=lambda c: crystal_staff(c)),
    "tide_guard":    dict(col=(50, 120, 200), head=lambda c: helmet(c, (90, 150, 220), (120, 230, 255)), prop=lambda c: shield(c)),
    "thorn_trapper": dict(col=(60, 140, 80), pre=lambda c: spikes_back(c), head=lambda c: horns(c, (180, 220, 120)), prop=lambda c: vines(c)),
    "wind_archer":   dict(col=(130, 210, 130), head=lambda c: (headband(c, (230, 255, 220)), feather(c, (255, 255, 200))), prop=lambda c: bow(c, col=(120, 170, 80))),
    "steam_cannon":  dict(col=(110, 150, 200), head=lambda c: goggles(c, (210, 180, 90)), prop=lambda c: cannon(c)),
    "moon_priest":   dict(col=(120, 130, 230), head=lambda c: moon_hood(c), prop=lambda c: crescent_staff(c)),
    "flame_sniper":  dict(col=(200, 60, 40), head=lambda c: hood(c, (110, 30, 30)), prop=lambda c: rifle(c)),
    "inferno_trap":  dict(col=(150, 40, 60), head=lambda c: horns(c, (255, 190, 90)), prop=lambda c: trap(c)),
    "blizzard":      dict(col=(190, 230, 250), head=lambda c: ice_crown(c), prop=lambda c: snowflake(c, 86, 40, 17)),
    "storm_banner":  dict(col=(60, 110, 180), head=lambda c: headband(c, (255, 220, 90)), prop=lambda c: flag(c)),
}

for uid, sp in SPECS.items():
    c = rig(128)
    if "pre" in sp:
        sp["pre"](c)
    body(c, sp["col"])
    eyes(c, 50, 54)
    if "after" in sp:
        sp["after"](c)
    sp["head"](c)
    sp["prop"](c)
    img = c.done()
    s = sp.get("scale", 1.0)
    if s != 1.0:
        n = int(128 * s)
        small = img.resize((n, n), Image.LANCZOS)
        canvas = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
        canvas.paste(small, ((128 - n) // 2, 128 - n), small)
        img = canvas
    img.save(os.path.join(OUTDIR, uid + ".png"))
print("units:", len(SPECS))
