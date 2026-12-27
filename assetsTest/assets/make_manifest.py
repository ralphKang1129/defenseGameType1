"""뷰어(../viewer)가 읽는 에셋 목록을 만든다. 실행: python3 make_manifest.py"""
import json
import struct

from make_assets import ROOT

LABEL = dict(
    sword="검", pickaxe="곡괭이", axe="도끼", hoe="괭이", bow="활", arrow="화살", fishing="낚시", fishing_rod="낚싯대",
    watering="물 주기", watering_can="물뿌리개", gather="채집", shield="방패",
    wood="나무", stone="돌", iron="철", gold="금", crystal="수정",
    coal="석탄", iron_ore="철광석", gold_ore="금광석", crystal_ore="수정 광석", iron_ingot="철 주괴", gold_ingot="금 주괴",
    log="통나무", berry="열매", herb="약초", flower="꽃", leather="가죽", feather="깃털", raw_meat="생고기", bone="뼈",
    seeds="씨앗", wheat="밀", apple="사과", bread="빵", meat="고기", cheese="치즈", mushroom="버섯", fish="생선",
    carrot="당근", cake="케이크", coin="동전", gem="보석", key="열쇠", heart="하트", potion="물약", torch="횃불",
    chest="상자", house="집", tree="나무(식물)", stump="그루터기", grass="풀", grass_side="풀 옆면", dirt="흙",
    water="물", sand="모래", stone_floor="돌바닥", brick_wall="벽돌",
)
SWING = [120, 90, 160, 40, 40, 40, 90, 200]
CHOP = [120, 90, 180, 40, 40, 90, 90, 160]
ACTION = [90, 80, 170, 40, 40, 110, 90, 120]
CAST = [150, 90, 200, 50, 50, 90, 300, 300]
TOOL_MOTIONS = {
    "hoe": [120, 90, 180, 40, 40, 100, 90, 160], "watering": [120, 90, 90, 90, 90, 90, 90, 160],
    "bow": [160, 80, 80, 100, 220, 40, 50, 200], "fishing": CAST, "gather": [200, 70, 70, 70, 60, 70, 120, 300],
}


def entry(label, path, frame=None, delays=None, row=0, order=None, fh=None, **extra):
    """frame 이 없으면 한 장짜리 그림, 있으면 가로로 이어진 정사각형 프레임."""
    file = ROOT / path
    width, height = struct.unpack(">II", file.read_bytes()[16:24])
    size = frame or width
    frames = order if order else range(width // size if frame else 1)
    return dict(label=label, src=path, w=size, h=fh or frame or height,
                frames=[[i * size, row * (fh or size)] for i in frames],
                delays=delays or [100] * len(list(frames)), **extra)


def icons(folder):
    return [entry(LABEL.get(p.stem, p.stem), f"{folder}/{p.name}") for p in sorted((ROOT / folder).glob("*.png"))]


def build():
    walk = "characters/villager_sheet.png"
    characters = [entry(f"서기 · {ko}", walk, 32, row=r, order=[0], delays=[500], fh=32) for r, ko in enumerate(("앞", "뒤", "옆"))]
    characters += [entry(f"걷기 · {ko}", walk, 32, row=r, order=[1, 0, 2, 0], delays=[130] * 4, fh=32)
                   for r, ko in enumerate(("앞", "뒤", "옆"))]
    actions = [entry(f"{LABEL[n]} 동작", f"animations/villager/{n}_sheet.png", 96, CAST if n == "fishing" else ACTION)
               for n in ("pickaxe", "axe", "sword", "fishing")]
    for a in actions:  # 96x96 프레임에서 캐릭터 주변(80x64)만 보여준다
        a.update(w=80, h=64, frames=[[x + 16, y + 24] for x, y in a["frames"]])

    tiers = ("wood", "stone", "iron", "gold", "crystal")
    tools = [entry(f"{LABEL[t]} {LABEL[n]}", f"items/tools/{n}_{t}.png") for n in ("sword", "pickaxe", "axe") for t in tiers]
    tools += [entry(LABEL[n], p) for n, p in (
        ("hoe", "items/farming/hoe.png"), ("watering_can", "items/farming/watering_can.png"),
        ("bow", "items/hunting/bow.png"), ("fishing_rod", "items/fishing/fishing_rod.png"),
        ("shield", "items/equipment/shield.png"))]

    motions = [entry(f"{LABEL[t]} {LABEL[n]}", f"animations/{folder}/{t}_sheet.png", 64, delays)
               for n, folder, delays in (("sword", "sword_attack", SWING), ("pickaxe", "pickaxe_swing", CHOP),
                                         ("axe", "axe_swing", CHOP)) for t in tiers]
    motions += [entry(LABEL[n], f"animations/{n}/sheet.png", 64, d) for n, d in TOOL_MOTIONS.items()]

    used = {t["src"] for t in tools}
    groups = [("캐릭터", characters), ("캐릭터 행동", actions), ("도구·장비", tools), ("도구 모션", motions)]
    for title, folder in (("채광", "items/mining"), ("채집", "items/gathering"), ("사냥", "items/hunting"),
                          ("농사", "items/farming"), ("음식", "items/food"), ("수집품", "items/collectibles"),
                          ("소모품", "items/consumables")):
        groups.append((title, [e for e in icons(folder) if e["src"] not in used]))
    mons = json.loads((ROOT / "monsters" / "_source.json").read_text(encoding="utf-8"))
    for title, kind, delays in (("몬스터 · 대기", "idle", [180, 150, 180, 150]), ("몬스터 · 공격", "attack", [140, 90, 120, 160]),
                                ("몬스터 · 피격", "hurt", [120, 120]), ("몬스터 · 죽음", "die", [120, 120, 140, 200])):
        groups.append((title, [entry(mo["name"], f"monsters/{mo['id']}_{kind}_sheet.png", 32, delays) for mo in mons]))
    CK = dict(green="초록", red="빨강", blue="파랑", purple="보라", yellow="노랑", orange="주황", gray="회색")
    dinos = json.loads((ROOT / "dinos" / "_source.json").read_text(encoding="utf-8"))
    for title, kind, delays in (("공룡 · 대기", "idle", [180, 150, 180, 150]), ("공룡 · 공격", "attack", [140, 90, 120, 160]),
                                ("공룡 · 피격", "hurt", [120, 120]), ("공룡 · 죽음", "die", [120, 120, 140, 200])):
        groups.append((title, [entry(sp["name"], f"dinos/dino_{sid}_{kind}_sheet.png", 32, delays)
                               for sid, sp in dinos["species"].items()]))
    groups.append(("공룡 · 알 부화", [entry(f"{CK.get(c, c)} 알", f"dinos/egg_{c}_hatch_sheet.png", 32, [200, 120, 120, 200, 160, 400])
                                  for c in dinos["colors"]]))
    groups.append(("공룡 · 랩터 도트(레퍼런스 변환)", [entry("랩터 Tier0 128x128", "dinos/raptor_ref_128.png")]))
    iso = [("ducky", "러버덕키"), ("cappuccino", "카푸치노"), ("cherry", "체리블러썸"), ("panda", "화이트샤크/판다")]
    groups.append(("콩벌레 · 종류", [entry(n, f"isopod/isopod_{k}.png") for k, n in iso]))
    groups.append(("콩벌레 · 동작", [entry(n, f"isopod/isopod_{k}.png") for k, n in (("idle", "대기/걷기"), ("curling", "말리는 중"), ("ball", "동그랗게"), ("rolling", "구르기"))]))
    from make_isopod_species import SPECIES as ISO12, SPECIES2 as ISO12B
    groups.append(("콩벌레 12종 · 걷는 모습", [entry(n, f"isopod/species/{k}_walk.png") for k, n, *_ in ISO12]))
    groups.append(("콩벌레 +12종 · 걷는 모습", [entry(n, f"isopod/species/{k}_walk.png") for k, n, *_ in ISO12B]))
    groups.append(("콩벌레 +12종 · 공", [entry(n, f"isopod/species/{k}_ball.png") for k, n, *_ in ISO12B]))
    groups.append(("콩벌레 12종 · 공", [entry(n, f"isopod/species/{k}_ball.png") for k, n, *_ in ISO12]))
    from make_isopod_anim import ANIMS
    names = dict(walk="걷기", curl="말리기(동그랗게)", ball_idle="공 숨쉬기", roll="구르기", eat="밥 먹기", hurt="피격")
    groups.append(("콩벌레 · 애니메이션", [dict(entry(names[k], f"isopod/anim/{k}_sheet.png", w, d, fh=128), w=w, h=128) for k, (_, w, d) in ANIMS.items()]))
    groups.append(("콩벌레 · 진화 단계", [entry(f"Tier {i}", f"isopod/isopod_tier{i}.png") for i in range(4)]))
    groups.append(("아이템 애니메이션", [entry(LABEL[n], f"animations/{n}_sheet.png", 32, [70] * 16)
                                    for n in ("coin", "gem", "heart", "potion", "torch")]))
    groups.append(("오브젝트", icons("objects")))
    groups.append(("타일", [dict(e, tile=True) for e in icons("tiles")]))
    return [dict(title=t, items=i) for t, i in groups]


if __name__ == "__main__":
    groups = build()
    out = ROOT.parent / "viewer"
    out.mkdir(exist_ok=True)
    (out / "manifest.js").write_text("const GROUPS = " + json.dumps(groups, ensure_ascii=False) + ";\n", encoding="utf-8")
    print({g["title"]: len(g["items"]) for g in groups})
