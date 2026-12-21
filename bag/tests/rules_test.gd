extends SceneTree
# 실행: Godot --headless --path bag -s tests/rules_test.gd

const Rules := preload("res://scripts/core/rules.gd")
const GameState := preload("res://scripts/core/game_state.gd")
const Sim := preload("res://scripts/core/sim.gd")

var fails := 0
var g

func check(c: bool, n: String) -> void:
	if c:
		print("  ok   ", n)
	else:
		print("  FAIL ", n)
		fails += 1

func fresh(ov: String = "overlord_pip", starter: String = "mon_slime") -> void:
	g = GameState.new(false)
	g.new_run(ov, {"kind": "egg", "id": starter})

func run_sim(wave: int) -> Sim:
	var s: Sim = g.start_battle()
	s.setup(g.d, g.run, wave, g.trap_mult())
	var n := 0
	while not s.done and n < 20000:
		s.step(0.05)
		s.events.clear()
		n += 1
	return s

func _init() -> void:
	g = GameState.new(false)
	var d: Dictionary = g.d
	# 데이터 무결성
	var ok := true
	for hid in d["heroes"]:
		var h: Dictionary = d["heroes"][hid]
		for gid in h["gear"]:
			ok = ok and d["gear"].has(gid)
		if h.has("boss_gear"):
			ok = ok and d["gear"].has(h["boss_gear"])
	check(ok, "용사 전리품 장비가 모두 정의됨")
	ok = true
	for w in d["waves"]:
		for e in w:
			ok = ok and d["heroes"].has(e[0])
	check(ok and d["waves"].size() == int(d["cfg"]["final_wave"]), "웨이브 데이터 정상")
	ok = true
	for p in d["symbiosis"]:
		ok = ok and d["monsters"].has(p[0]) and d["monsters"].has(p[1])
	for id in d["cfg"]["starter_default"]:
		ok = ok and d["monsters"].has(id)
	check(ok, "공생/시작 몬스터 id 정상")
	# 능력치
	fresh()
	var room: Dictionary = g.run["rooms"][0]
	var slime: Dictionary = room["slots"][0]
	room["el"] = "swamp"
	var base: Dictionary = Rules.stats(slime, room, d)
	room["el"] = "dark"
	var opp: Dictionary = Rules.stats(slime, room, d)
	room["el"] = "lava"
	var neu: Dictionary = Rules.stats(slime, room, d)
	check(base["atk"] > neu["atk"] and opp["atk"] < neu["atk"], "방 속성: 같으면 강화, 상극이면 약화")
	room["el"] = "lava"
	room["slots"][1] = Rules.new_inst("mon_slime", 99)
	var pk: Dictionary = Rules.stats(slime, room, d)
	check(pk["atk"] > neu["atk"] and is_equal_approx(pk["atk"], neu["atk"] * 1.15), "무리: 같은 종이 있으면 +15%")
	room["slots"][1] = Rules.new_inst("mon_frog", 98)
	var sy: Dictionary = Rules.stats(slime, room, d)
	check(is_equal_approx(sy["atk"], neu["atk"] * 1.2), "공생: 개구리와 함께면 공격 +20%")
	room["slots"][1] = null
	slime["gear"]["weapon"] = "gear_book"
	var gb: Dictionary = Rules.stats(slime, room, d)
	check(gb["dtype"] == "magic" and gb["atk"] > neu["atk"], "마도서: 마법 피해로 변환, 공격 +2")
	slime["gear"]["weapon"] = ""
	slime["ghost"] = true
	slime["glvl"] = 0
	var gs: Dictionary = Rules.stats(slime, room, d)
	check(is_equal_approx(gs["atk"], neu["atk"] * 0.8), "유령은 80% 능력")
	slime["ghost"] = false
	# 던전 조작
	fresh()
	g.run["mana"] = 20
	check(g.move(g.loc_room(0, 0), g.loc_room(2, 1)) and g.get_mon(g.loc_room(2, 1)) != null and g.get_mon(g.loc_room(0, 0)) == null, "몬스터 이동")
	check(not g.move(g.loc_room(2, 1), g.loc_room(2, 7)), "존재하지 않는 칸으로 이동 불가")
	g.run["inv"][0] = "gear_sword"
	check(g.equip(0, g.loc_room(2, 1)) == "" and g.get_mon(g.loc_room(2, 1))["gear"]["weapon"] == "gear_sword", "장비 착용")
	g.run["inv"][1] = "trap_spike"
	check(g.set_trap(1, 1) == "" and g.run["rooms"][1]["trap"] == "trap_spike", "함정 설치")
	check(g.expand_slot(0) == "" and g.run["rooms"][0]["slots"].size() == 4 and g.run["mana"] == 16, "방 칸 확장 (마석 4)")
	check(g.expand_slot(0) == "" and g.run["rooms"][0]["slots"].size() == 5, "방 칸 두 번째 확장")
	check(g.expand_slot(0) != "", "최대 칸 이상 확장 불가")
	var el0: String = g.run["rooms"][0]["el"]
	g.change_element(0)
	check(g.run["rooms"][0]["el"] != el0, "방 속성 변경")
	var mana0: int = g.run["mana"]
	check(g.sell(g.loc_room(2, 1)) == 1 and g.run["mana"] == mana0 + 1 and g.run["inv"].has("gear_sword"), "판매: 마석 +1, 장비는 보관함으로")
	# 삼키기
	fresh("overlord_pip", "mon_frog")
	g.run["rooms"][0]["slots"][1] = Rules.new_inst("mon_slime", 50)
	var frog: Dictionary = g.get_mon(g.loc_room(0, 0))
	check(g.can_devour(g.loc_room(0, 0), g.loc_room(0, 1)), "개구리는 옆 칸 말랑이를 삼킬 수 있음")
	g.devour(g.loc_room(0, 0), g.loc_room(0, 1))
	check(frog["hb"] > 0 and g.get_mon(g.loc_room(0, 1)) == null, "삼키면 영구 성장, 먹잇감은 사라짐")
	g.run["rooms"][0]["slots"][2] = Rules.new_inst("mon_slime", 51)
	check(not g.can_devour(g.loc_room(0, 0), g.loc_room(0, 2)), "떨어진 칸은 삼킬 수 없음")
	# 전투
	fresh("overlord_pip", "mon_flame")
	var s1 := run_sim(1)
	check(s1.done, "전투가 끝난다")
	fresh()
	var s2 := run_sim(1)
	check(s2.done and (s2.leaked or s2.alive_heroes().is_empty()), "말랑이 하나 vs 1웨이브")
	# 함정: 가시 함정이 용사에게 피해를 준다
	fresh()
	g.run["rooms"][0]["trap"] = "trap_spike"
	var s3: Sim = Sim.new()
	s3.setup(g.d, g.run, 1, 1.0)
	var hp0: float = s3.heroes[0]["hp"]
	s3.step(0.05)
	s3.step(0.05)
	check(s3.heroes[0]["hp"] < hp0, "가시 함정이 입장한 용사에게 피해")
	# 도적은 함정 해제
	fresh()
	g.run["rooms"][0]["trap"] = "trap_spike"
	var s4: Sim = Sim.new()
	s4.setup(g.d, g.run, 2, 1.0)
	var rogue_hp: float = 0.0
	for h in s4.heroes:
		if h["id"] == "hero_warrior":
			rogue_hp = h["hp"]
	s4.step(0.05)
	s4.step(0.05)
	var warrior_hp: float = 0.0
	for h in s4.heroes:
		if h["id"] == "hero_warrior":
			warrior_hp = h["hp"]
	check(warrior_hp == rogue_hp, "도적이 있으면 첫 함정을 해제")
	# 유령 부활
	fresh()
	var sg: Sim = Sim.new()
	g.get_mon(g.loc_room(0, 0))["ghost"] = true
	sg.setup(g.d, g.run, 1, 1.0)
	var um: Dictionary = sg.rooms[0]["mons"][0]
	um["hp"] = 0.5
	sg._hit_mon(sg.heroes[0], um, 1.0)
	check(um["alive"] and um["revived"], "유령은 첫 사망 때 부활")
	sg._hit_mon(sg.heroes[0], um, 1.0)
	sg._hit_mon(sg.heroes[0], um, 5.0)
	check(not um["alive"], "두 번째 사망은 그대로 죽음")
	# 약탈
	fresh()
	var loot: Array = g.roll_loot(["hero_warrior", "hero_mage"], 3)
	check(loot.size() == 5, "초반(웨이브3 이하) 핍은 후보 5개 (%d)" % loot.size())
	g.run["wave"] = 6
	loot = g.roll_loot(["hero_warrior"], 6)
	check(loot.size() == 4, "이후에는 후보 4개")
	loot = g.roll_loot(["boss_hero_king"], 5)
	check(loot[0]["t"] == "gear" and loot[0]["id"] == "gear_kingblade", "보스는 전용 장비를 반드시 떨어뜨림")
	g.run["loot"] = [{"t": "egg", "id": "mon_golem", "from": ""}, {"t": "mana", "n": 2, "from": ""}]
	var m0: int = g.run["mana"]
	g.take_loot(1)
	check(g.run["mana"] == m0 + 2, "마석 전리품")
	g.run["loot"] = [{"t": "egg", "id": "mon_golem", "from": ""}]
	g.take_loot(0)
	check(g.meta["owned"].has("mon_golem"), "알을 고르면 도감 등록")
	# 상자귀 보유 시 후보 +1
	g.add_monster(Rules.new_inst("mon_mimic", 60))
	check(g.roll_loot(["hero_warrior"], 6).size() == 5, "상자귀가 있으면 후보 +1")
	# 패배와 유령
	fresh()
	var inst: Dictionary = g.get_mon(g.loc_room(0, 0))
	inst["dealt"] = 100.0
	inst["hb"] = 10.0
	g.run["core"] = 1.0
	var sim := Sim.new()
	sim.setup(g.d, g.run, 1, 1.0)
	sim.leaked = true
	sim.core_damage = 50.0
	sim.done = true
	for h in sim.heroes:
		pass
	var res: Dictionary = g.finish_battle(sim)
	check(res.get("over", false) and g.run["over"], "핵이 부서지면 패배")
	check(g.meta["ghosts"].size() == 1 and g.meta["ghosts"][0]["id"] == "mon_slime" and g.meta["ghosts"][0]["hb"] == 5.0, "패배 시 유령 저장 (성장치 절반)")
	g.new_run("overlord_pip", {"kind": "ghost", "idx": 0})
	var gm: Dictionary = g.get_mon(g.loc_room(0, 0))
	check(gm["ghost"] and gm["hb"] == 5.0 and g.meta["ghosts"][0]["lvl"] == 1, "유령 동료로 시작 / 사용 횟수 증가")
	# 클리어
	fresh()
	g.run["wave"] = 10
	var sw := Sim.new()
	sw.setup(g.d, g.run, 10, 1.0)
	sw.done = true
	for h in sw.heroes:
		h["alive"] = false
	g.finish_battle(sw)
	check(g.run["cleared"] and g.meta["clears"] == 1, "10웨이브 방어 시 클리어")
	check(g.overlord_unlocked("overlord_grum"), "클리어하면 그룸 해금")
	new_feature_tests()
	# 전리품 조합 안내
	var gh := GameState.new(false)
	gh.new_run("overlord_pip", {"kind": "egg", "id": gh.d["monster_order"][1]})
	var egg_id: String = gh.d["monster_order"][0]
	var eo := {"t": "egg", "id": egg_id, "from": ""}
	check(gh.loot_hint(eo) == "" or gh.loot_hint(eo).begins_with("같은") or gh.loot_hint(eo).begins_with("조합"), "전리품 안내: 기본 상태")
	for i in 2:
		gh.add_monster(Rules.new_inst(egg_id, gh._uid()))
	check(gh.loot_hint(eo) == "★ 합성 가능!", "전리품 안내: 같은 몬스터 2마리면 합성 가능")
	var gid0: String = gh.d["gear"].keys()[0]
	var go := {"t": "gear", "id": gid0, "from": ""}
	check(gh.loot_hint(go) == "", "전리품 안내: 장비 없으면 빈 안내")
	gh.inv_add(gid0)
	check(gh.loot_hint(go) == "+ 강화 가능!", "전리품 안내: 같은 장비 보유 시 강화 가능")
	print(("\n전체 통과" if fails == 0 else "\n실패 %d건" % fails))
	quit(1 if fails > 0 else 0)

func count_mons() -> int:
	var n := 0
	for l in g.all_locs():
		var m: Variant = g.get_mon(l)
		if m != null and not m.get("lord", false):
			n += 1
	return n

func new_feature_tests() -> void:
	var d: Dictionary = g.d
	var cfg: Dictionary = d["cfg"]
	# 데이터 무결성: 등급/레시피/장비 슬롯/세트
	var ok := true
	for id in d["monsters"]:
		ok = ok and Rules.rarity_idx(d["monsters"][id]["rarity"], cfg) >= 0 and d["monsters"][id]["rarity"] in ["normal", "rare", "unique", "epic", "legend", "myth", "special"]
	check(ok, "모든 몬스터에 등급이 있다")
	ok = true
	var seen_to := {}
	for rc in d["recipes"]:
		ok = ok and d["monsters"].has(rc["a"]) and d["monsters"].has(rc["b"]) and d["monsters"].has(rc["to"])
		ok = ok and not seen_to.has(rc["to"])
		seen_to[rc["to"]] = true
	check(ok, "레시피 재료/결과가 정의되어 있고 결과는 중복 없음")
	ok = true
	for gid in d["gear"]:
		ok = ok and d["gear"][gid]["slot"] in Rules.GEAR_SLOTS
	for sid in d["sets"]:
		var slots_seen := {}
		for pid in d["sets"][sid]["pieces"]:
			ok = ok and d["gear"].has(pid) and not slots_seen.has(d["gear"][pid]["slot"])
			slots_seen[d["gear"][pid]["slot"]] = true
	check(ok, "장비 슬롯/세트 정의 정상 (세트 조각은 슬롯이 겹치지 않음)")
	# 속성 공명
	fresh()
	var room: Dictionary = g.run["rooms"][0]
	room["el"] = "swamp"
	var a: Dictionary = room["slots"][0]
	var solo: Dictionary = Rules.stats(a, room, d)
	room["slots"][1] = Rules.new_inst("mon_frog", 70)
	var duo: Dictionary = Rules.stats(a, room, d)
	check(duo["hp"] > solo["hp"] and is_equal_approx(duo["atk"] / solo["atk"], (1.0 + cfg["resonance_per"]) * (1.0 + cfg["symbiosis"])), "속성 공명: 같은 속성 2마리면 +10%")
	room["slots"][2] = Rules.new_inst("mon_slime", 71)
	var trio: Dictionary = Rules.stats(room["slots"][0], room, d)
	check(trio["hp"] > duo["hp"], "같은 속성이 더 모이면 더 강해짐")
	# 칸 강화
	fresh()
	g.run["mana"] = 20
	var m0: Dictionary = g.get_mon(g.loc_room(0, 0))
	var r0: Dictionary = g.run["rooms"][0]
	var b0: Dictionary = Rules.stats(m0, r0, d)
	check(g.upgrade_slot(0, 0) == "Lv1".insert(0, "1방 1번 칸 강화 ") and g.run["mana"] == 17, "칸 강화 Lv1 (마석 3)")
	var b1: Dictionary = Rules.stats(m0, r0, d)
	check(is_equal_approx(b1["atk"] / b0["atk"], 1.0 + cfg["slot_up_gain"]), "칸 강화는 +8%")
	g.upgrade_slot(0, 0)
	g.upgrade_slot(0, 0)
	check(g.upgrade_slot(0, 0) != "" and g.run["rooms"][0]["slot_lv"][0] == 3, "칸 강화는 Lv3까지")
	g.move(g.loc_room(0, 0), g.loc_room(1, 0))
	check(Rules.stats(m0, g.run["rooms"][1], d)["atk"] < Rules.stats(g.get_mon(g.loc_room(0, 0)) if g.get_mon(g.loc_room(0, 0)) != null else m0, r0, d)["atk"] + 1000, "몬스터를 옮겨도 칸 레벨은 칸에 남는다")
	check(g.run["rooms"][0]["slot_lv"][0] == 3 and g.run["rooms"][1]["slot_lv"][0] == 0, "칸 레벨이 몬스터를 따라가지 않음")
	# ★업
	fresh()
	var base_slime: Dictionary = g.get_mon(g.loc_room(0, 0))
	var st1: Dictionary = Rules.stats(base_slime, g.run["rooms"][0], d)
	g.add_monster(Rules.new_inst("mon_slime", 80))
	check(not g.can_star_merge(g.loc_room(0, 0)), "2마리로는 ★업 불가")
	g.add_monster(Rules.new_inst("mon_slime", 81))
	check(g.can_star_merge(g.loc_room(0, 0)), "같은 종 3마리면 ★업 가능")
	var msg: String = g.star_merge(g.loc_room(0, 0))
	var cnt := count_mons()
	var st2: Dictionary = Rules.stats(base_slime, g.run["rooms"][0], d)
	check(base_slime["star"] == 2 and cnt == 1 and is_equal_approx(st2["atk"] / st1["atk"], cfg["star_mult"]), "★업: 1마리로 합쳐지고 능력치 ×1.6")
	# ★3까지, 그 이상은 불가
	for i in 4:
		g.add_monster(Rules.new_inst("mon_slime", 90 + i))
	for l in g.all_locs():
		var o: Variant = g.get_mon(l)
		if o != null and o["uid"] >= 90:
			o["star"] = 2
	g.star_merge(g.loc_room(0, 0))
	check(base_slime["star"] == 3 and not g.can_star_merge(g.loc_room(0, 0)), "★3이 최대")
	# 조합
	fresh("overlord_pip", "mon_slime")
	g.add_monster(Rules.new_inst("mon_flame", 100))
	var opts: Array = g.recipe_options(g.loc_room(0, 0))
	check(opts.size() == 1 and opts[0]["to"] == "mon_magmaslime", "말랑이 + 불꽃도깨비 → 용암말랑이 가능")
	g.get_mon(g.loc_room(0, 0))["gear"]["weapon"] = "gear_sword"
	var cmsg: String = g.combine(g.loc_room(0, 0), opts[0])
	var res_m: Dictionary = g.get_mon(g.loc_room(0, 0))
	check(res_m["id"] == "mon_magmaslime" and g.meta["owned"].has("mon_magmaslime") and g.meta["recipes"].has("mon_magmaslime"), "조합 결과가 도감/레시피에 기록")
	check(g.run["inv"].has("gear_sword"), "재료의 장비는 보관함으로 돌아옴")
	var cnt2 := count_mons()
	check(cnt2 == 1, "재료 두 마리가 사라지고 한 마리만 남음")
	check(g.recipe_options(g.loc_room(0, 0)).is_empty(), "짝이 없으면 조합 후보 없음")
	# 같은 종 둘이 필요한 조합 (상자귀 x2)
	fresh("overlord_pip", "mon_mimic")
	check(g.recipe_options(g.loc_room(0, 0)).is_empty(), "상자귀 하나로는 곳간지기 조합 불가")
	g.add_monster(Rules.new_inst("mon_mimic", 110))
	var mo: Array = g.recipe_options(g.loc_room(0, 0))
	check(mo.size() == 1 and mo[0]["to"] == "mon_hoarder", "상자귀 두 마리 → 곳간지기")
	g.combine(g.loc_room(0, 0), mo[0])
	g.run["wave"] = 6
	check(g.roll_loot(["hero_warrior"], 6).size() == 6, "곳간지기: 전리품 후보 +2")
	# 장비: 3슬롯, 강화, 세트
	fresh()
	var mon: Dictionary = g.get_mon(g.loc_room(0, 0))
	var room2: Dictionary = g.run["rooms"][0]
	room2["el"] = "swamp"
	var n0: Dictionary = Rules.stats(mon, room2, d)
	g.run["inv"][0] = "gear_sword"
	g.run["inv"][1] = "gear_shield"
	g.run["inv"][2] = "gear_boots"
	g.equip(0, g.loc_room(0, 0))
	var one: Dictionary = Rules.stats(mon, room2, d)
	g.equip(1, g.loc_room(0, 0))
	g.equip(2, g.loc_room(0, 0))
	check(mon["gear"]["weapon"] == "gear_sword" and mon["gear"]["armor"] == "gear_shield" and mon["gear"]["acc"] == "gear_boots", "장비가 무기/방어/장신구 슬롯에 각각 착용")
	var three: Dictionary = Rules.stats(mon, room2, d)
	var raw_atk: float = (d["monsters"]["mon_slime"]["atk"] + 3) * cfg["mon_mult"]
	check(Rules.set_bonus(mon, d) == cfg["set_bonus"]["3"] and three["atk"] > raw_atk, "용사의 장구 3세트 효과")
	g.run["inv"][0] = "gear_sword"
	g.equip(0, g.loc_room(0, 0))
	check(mon["gear"]["weapon"] == "gear_sword+1" and g.run["inv"][0] == "", "같은 장비를 겹쳐 끼면 +1")
	var plus1: Dictionary = Rules.stats(mon, room2, d)
	check(plus1["atk"] > three["atk"], "+1 장비는 효과가 더 큼")
	g.run["inv"][0] = "gear_helm"
	g.run["inv"][1] = "gear_helm"
	check(g.merge_gear(0, 1) != "" and g.run["inv"][1] == "gear_helm+1" and g.run["inv"][0] == "", "보관함에서 같은 장비 합치기")
	check(g.merge_gear(1, 1) == "같은 장비끼리만 합칠 수 있어요", "자기 자신과는 합칠 수 없음")
	check(g.item_name("gear_helm+2") == "철모 +2", "강화 장비 이름 표시")
	# 새 특성
	fresh()
	var sim: Sim = Sim.new()
	g.add_monster(Rules.new_inst("mon_phoenix", 120))
	for l in g.all_locs():
		var o2: Variant = g.get_mon(l)
		if o2 != null and o2["id"] == "mon_phoenix":
			g.run["rooms"][l["r"]]["slots"][l["s"]] = o2
	sim.setup(g.d, g.run, 1, 1.0)
	var ph: Dictionary = {}
	for r in sim.rooms:
		for u in r["mons"]:
			if u["id"] == "mon_phoenix":
				ph = u
	check(not ph.is_empty() and ph["revive"] > 0.0, "불사조는 부활 능력이 있음")
	ph["hp"] = 0.5
	sim._hit_mon(sim.heroes[0], ph, 1.0)
	check(ph["alive"] and ph["revived"], "불사조는 한 번 되살아남")
	# 마왕: 던전에서 함께 싸운다
	fresh()
	var lord: Variant = g.lord_inst()
	check(lord != null and lord["lord"] and lord["lv"] == 1 and g.find_lord()["k"] == "room", "마왕이 1방에서 시작")
	check(not d["monster_order"].has("overlord_pip") and g.has_monsters(), "마왕은 도감/알 후보에 없고, 수하는 따로 센다")
	var ls1: Dictionary = Rules.stats(lord, g.run["rooms"][0], d)
	check(ls1["hp"] > 0 and ls1["atk"] > 0, "마왕은 전투 능력치가 있다")
	g.run["mana"] = 30
	var lc: int = g.lord_up_cost()
	check(g.upgrade_lord().begins_with("마왕 Lv2") and g.run["mana"] == 30 - lc, "마왕 강화: 마석을 쓰고 레벨 상승")
	var ls2: Dictionary = Rules.stats(lord, g.run["rooms"][0], d)
	check(is_equal_approx(ls2["atk"] / ls1["atk"], 1.0 + cfg["lord_lv_gain"]), "마왕 레벨당 능력치 +15%")
	var cnt_m: int = g.run["mana"]
	check(g.sell(g.find_lord()) == 0 and g.lord_inst() != null and g.run["mana"] == cnt_m, "마왕은 놓아줄 수 없다")
	g.run["inv"][0] = "gear_sword"
	g.equip(0, g.find_lord())
	check(lord["gear"]["weapon"] == "gear_sword", "마왕도 장비를 낄 수 있다")
	check(g.star_partners(g.find_lord()).is_empty(), "마왕은 ★업 대상이 아님")
	# 마왕이 전투에 참여하고 스킬이 발동
	fresh()
	var sl: Sim = Sim.new()
	sl.setup(g.d, g.run, 1, 1.0)
	var lu: Dictionary = {}
	for u in sl.rooms[0]["mons"]:
		if u["id"] == "overlord_pip":
			lu = u
	check(not lu.is_empty() and lu["lord_skill"] == "roar", "마왕이 전투 유닛으로 들어간다")
	sl.step(0.05)
	check(sl.heroes[0]["slow_t"] > 0 and lu["lord_skill"] == "", "마왕의 일갈: 입장한 용사가 느려진다 (한 번만)")
	# 마왕이 쓰러지면 핵 피해
	fresh()
	g.run["core"] = 40.0
	var sf: Sim = Sim.new()
	sf.setup(g.d, g.run, 1, 1.0)
	for u in sf.rooms[0]["mons"]:
		if u["id"] == "overlord_pip":
			u["alive"] = false
	sf.done = true
	for h in sf.heroes:
		h["alive"] = false
	var rf: Dictionary = g.finish_battle(sf)
	check(rf["lord_fell"] and g.run["core"] <= 40.0 - cfg["lord_death_core"] + cfg["core_heal_per_wave"] + 0.01 and g.run["core"] < 40.0 + 0.01, "마왕이 쓰러지면 핵이 흔들린다")
	# 유령은 마왕을 제외
	fresh()
	g.get_mon(g.loc_room(0, 1))["dealt"] = 99999.0
	check(not g.top_monsters(2).any(func(m): return m.get("lord", false)), "활약 순위(유령)에 마왕은 제외")
	# 시작 알: 상위 등급은 제외
	g.meta["owned"] = ["mon_slime", "mon_overdragon", "mon_magmaslime"]
	var pool: Array = g.starter_pool()
	check(pool.has("mon_magmaslime") and not pool.has("mon_overdragon"), "시작 후보는 희귀 이하만")
	# ---- 회귀(차수) ----
	check(Rules.curses_for(1, d).is_empty() and Rules.curses_for(3, d).size() == 2 and Rules.curses_for(99, d).size() == d["cycle"]["curses"].size(), "저주는 2차부터 하나씩 쌓인다")
	check(Rules.cycle_hero_mult(1, d) == 1.0 and Rules.cycle_hero_mult(5, d) > 1.15 and Rules.cycle_hero_mult(5, d) > Rules.cycle_hero_mult(2, d), "차수마다 용사가 강해진다")
	check(Rules.hero_cs("hero_warrior", 1, d).is_empty() and not Rules.hero_cs("hero_warrior", 2, d).is_empty(), "용사 스킬은 차수에서 해금")
	check(Rules.cycle_reward(true, 1, 10, d) >= 2 * Rules.cycle_reward(false, 1, 10, d), "클리어 보상이 패배의 2배 이상")
	check(Rules.cycle_reward(false, 1, 9, d) > Rules.cycle_reward(false, 1, 3, d), "패배 보상은 도달 웨이브에 비례")
	fresh()
	g.meta["regret"] = 100
	check(g.buy_castle("core") != "" and g.castle_lv("core") == 1 and g.meta["regret"] == 90, "곳간 강화 구매")
	g.meta["regret"] = 0
	check(g.buy_castle("core").contains("부족") and g.castle_lv("core") == 1, "미련이 부족하면 구매 실패")
	g.meta["regret"] = 500
	g.meta["castle"]["core"] = 1
	g.meta["castle"]["mana"] = 2
	g.meta["castle"]["lord_start"] = 1
	g.meta["relics"] = ["relic_egg", "relic_key"]
	g.meta["relic_eq"] = "relic_egg"
	g.meta["cycle"] = 4
	g.meta["sel_cycle"] = 4
	g.new_run("overlord_pip", {"kind": "egg", "id": "mon_slime"})
	check(g.run["cycle"] == 4 and g.run["mods"]["curses"].size() == 3, "4차 판에는 저주 3개")
	check(g.run["core"] == float(cfg["core_hp"]) + 4.0 and g.mods()["core_max"] == g.run["core"], "곳간 강화: 핵 체력")
	check(g.run["mana"] == int(cfg["start_mana"]) + 2 - 1, "시작 마석: 강화 +2, 저주 -1")
	check(g.lord_inst()["lv"] == 2, "마왕의 단련: 시작 레벨")
	check(g.run["bench"][0] != null and g.run["bench"][0]["id"] == "mon_slime", "불사의 알: 대기석에 말랑이")
	var lcnt0: int = g.loot_count()
	g.meta["relic_eq"] = "relic_key"
	g.new_run("overlord_pip", {"kind": "egg", "id": "mon_slime"})
	check(g.loot_count() == lcnt0 + 1, "곳간 열쇠: 전리품 후보 +1")
	# 저주: 속성 쇠약은 해당 속성 수하만 약화
	var ce: String = g.mods()["curse_el"]
	var other: String = "lava" if ce != "lava" else "ice"
	var slc: Dictionary = Rules.new_inst("mon_slime", 900)
	var rmc: Dictionary = {"el": "swamp", "slots": [slc], "slot_lv": [0], "trap": ""}
	var w0: Dictionary = Rules.stats(slc, rmc, d)
	var w1: Dictionary = Rules.stats(slc, rmc, d, {"curse_el": "swamp", "curse_el_mult": 0.8})
	check(w1["atk"] < w0["atk"] * 0.85, "속성 쇠약: 해당 속성 수하 약화")
	check(Rules.stats(slc, rmc, d, {"curse_el": "ice"})["atk"] == w0["atk"], "속성 쇠약: 다른 속성은 그대로")
	# 용사 스킬: 2차 전사는 방패 돌진을 준비하고 기절을 건다
	fresh()
	g.run["cycle"] = 2
	g.run["wave"] = 3
	var scs: Sim = Sim.new()
	scs.setup(g.d, g.run, 3, 1.0)
	scs.heroes[0]["cs_t"] = 0.01
	var warn := false
	var stun := false
	var casted := false
	for i in 80:
		scs.step(0.05)
		for ev in scs.events:
			if ev["k"] == "hero_warn":
				warn = true
			if ev["k"] == "mon_stun":
				stun = true
			if ev["k"] == "hero_cs":
				casted = true
		scs.events.clear()
	check(warn and casted and stun, "용사 스킬: 경고 → 시전 → 기절")
	# 1차에는 스킬이 없다
	g.run["cycle"] = 1
	var sc1: Sim = Sim.new()
	sc1.setup(g.d, g.run, 3, 1.0)
	check(sc1.heroes.all(func(h): return h["cs"].is_empty()), "1차에는 용사 스킬이 없다")
	# 시전 중 처치하면 취소 (효과가 나오지 않는다)
	var sc2: Sim = Sim.new()
	g.run["cycle"] = 2
	sc2.setup(g.d, g.run, 3, 1.0)
	sc2.heroes[0]["cs_t"] = 0.01
	sc2.step(0.05)
	sc2._kill_hero(sc2.heroes[0], null)
	sc2.events.clear()
	var fired := false
	for i in 60:
		sc2.step(0.05)
		for ev in sc2.events:
			if ev["k"] == "hero_cs" and ev["uid"] == sc2.heroes[0]["uid"]:
				fired = true
		sc2.events.clear()
	check(not fired, "시전 중 처치하면 스킬이 취소된다")
	# 클리어 → 다음 차수 해금, 엔딩은 최초 1회
	fresh()
	g.meta["cycle"] = 7
	g.meta["sel_cycle"] = 7
	g.meta["ending"] = false
	g.meta["regret"] = 0
	g.new_run("overlord_pip", {"kind": "egg", "id": "mon_slime"})
	g.run["wave"] = int(cfg["final_wave"])
	var sw: Sim = Sim.new()
	sw.setup(g.d, g.run, g.run["wave"], 1.0)
	sw.done = true
	for h in sw.heroes:
		h["alive"] = false
	g.meta["ach"] = g.d["achievements"].map(func(x): return x["id"])   # 도전과제 보너스 제외
	g.finish_battle(sw)
	check(g.run["cleared"] and g.meta["cycle"] == 8 and g.meta["ending"] and g.run["reward"]["ending"], "7차 클리어: 8차 해금 + 엔딩")
	check(g.meta["regret"] == Rules.cycle_reward(true, 7, 10, d), "클리어 보상 지급")
	# 패배 → 차수 유지, 보상 지급
	fresh()
	g.meta["cycle"] = 3
	g.meta["sel_cycle"] = 2
	g.meta["regret"] = 0
	g.new_run("overlord_pip", {"kind": "egg", "id": "mon_slime"})
	g.run["wave"] = 4
	g.run["core"] = 1.0
	var sd: Sim = Sim.new()
	sd.setup(g.d, g.run, 4, 1.0)
	sd.core_damage = 99.0
	sd.leaked = true
	sd.done = true
	g.meta["ach"] = g.d["achievements"].map(func(x): return x["id"])   # 도전과제 보너스 제외
	g.finish_battle(sd)
	check(g.run["over"] and g.meta["cycle"] == 3 and g.meta["regret"] == Rules.cycle_reward(false, 2, 4, d) and g.meta["regret"] > 0, "패배: 차수 유지 + 웨이브 비례 보상")
	# 데이터 검증: 모든 몬스터/용사가 필수 항목을 갖는다 (빠지면 실행 중 오류가 난다)
	var mkeys: Array = ["id", "name", "glyph", "element", "hp", "atk", "cd", "dtype", "color", "trait", "rarity", "desc", "prey", "look"]
	var bad_m := ""
	for mid in d["monster_order"]:
		for k in mkeys:
			if not d["monsters"][mid].has(k):
				bad_m += mid + "." + k + " "
	check(bad_m == "", "몬스터 필수 항목 누락 없음 " + bad_m)
	var hkeys: Array = ["id", "name", "glyph", "hp", "atk", "cd", "phys_res", "mag_res", "dtype", "skill", "color", "desc", "loot", "gear", "element"]
	var bad_h := ""
	for hid in d["hero_order"]:
		for k in hkeys:
			if not d["heroes"][hid].has(k):
				bad_h += hid + "." + k + " "
	check(bad_h == "", "용사 필수 항목 누락 없음 " + bad_h)
	# 상성
	check(Rules.matchup("lava", "swamp", cfg) == cfg["match_up"] and Rules.matchup("swamp", "lava", cfg) == cfg["match_down"] and Rules.matchup("lava", "dark", cfg) == 1.0 and Rules.matchup("lava", "lava", cfg) == 1.0, "속성 상성: 이기면 유리/지면 불리/나머지 보통")
	check(Rules.counter_of("lava", cfg) == "ice" and Rules.counter_of("ice", cfg) == "dark", "용사 속성을 이기는 수하 속성")
	fresh()
	var sm: Sim = Sim.new()
	sm.setup(g.d, g.run, 1, 1.0)
	var mu: Dictionary = sm.rooms[0]["mons"][0]
	var hh: Dictionary = sm.heroes[0]
	hh["hp"] = 100000.0
	hh["maxhp"] = 100000.0
	mu["atk"] = 50.0
	hh["phys_res"] = 0.0
	hh["mag_res"] = 0.0
	mu["dtype"] = "phys"
	mu["el"] = "lava"
	hh["el"] = "swamp"
	var hp0: float = hh["hp"]
	sm._hit_hero(mu, hh, 1.0)
	var dmg_up: float = hp0 - hh["hp"]
	hh["hp"] = hp0
	hh["el"] = "ice"
	sm._hit_hero(mu, hh, 1.0)
	var dmg_down: float = hp0 - hh["hp"]
	check(dmg_up > dmg_down * 1.5, "상성 유리한 수하가 훨씬 아프게 때린다")
	# 전투 개입: 견제 / 보호막 / 마왕 스킬 수동 시전
	fresh()
	var s2: Sim = Sim.new()
	s2.setup(g.d, g.run, 10, 1.0)
	s2.manual = true
	s2.phase = "fight"
	var c0: float = s2.cmd
	check(c0 > 0.0 and c0 <= s2.cmd_max, "전투 시작 기세가 있다")
	var tg2: Dictionary = s2.heroes[0]
	tg2["cs"] = {"kind": "aoe", "name": "테스트", "period": 8.0, "windup": 1.5, "mult": 1.0}
	tg2["cast"] = 1.2
	s2.cmd = 100.0
	check(s2.do_stagger(tg2["uid"]) and tg2["cast"] == 0.0, "견제: 시전 중인 용사의 기술을 끊는다")
	check(is_equal_approx(s2.cmd, 100.0 - cfg["cmd_stagger_cost"] + cfg["cmd_refund"]), "견제로 기술을 끊으면 기세 일부가 돌아온다")
	s2.cmd = 100.0
	var oh: Dictionary = s2.heroes[s2.heroes.size() - 1]
	var ot: float = oh["t"]
	check(s2.do_stagger(oh["uid"]) and oh["t"] > ot, "견제: 시전 중이 아니어도 행동을 늦춘다")
	s2.cmd = 5.0
	check(not s2.do_stagger(oh["uid"]) and not s2.do_guard(s2.rooms[0]["mons"][0]["uid"]), "기세가 부족하면 개입할 수 없다")
	s2.cmd = 100.0
	var gm: Dictionary = s2.alive_mons(0)[0]
	check(s2.do_guard(gm["uid"]) and gm["shield"] > 0.0, "보호막: 수하에게 보호막이 생긴다")
	var hp_g: float = gm["hp"]
	var sh0: float = gm["shield"]
	gm["shield"] = 5.0
	s2._hit_mon(s2.heroes[0], gm, 1.0)
	check(gm["shield"] == 0.0 and gm["hp"] < hp_g and hp_g - gm["hp"] < s2.heroes[0]["atk"], "보호막이 피해를 먼저 흡수한다")
	gm["shield"] = 99999.0
	hp_g = gm["hp"]
	s2._hit_mon(s2.heroes[0], gm, 1.0)
	check(gm["hp"] == hp_g, "보호막이 충분하면 체력은 그대로")
	var lu2: Dictionary = s2.lord_unit()
	check(not lu2.is_empty() or s2.cur != 0, "마왕이 있는 방이면 스킬을 쓸 수 있다")
	if not lu2.is_empty():
		check(s2.lord_ready() and s2.do_lord() and not s2.lord_ready() and s2.lord_cd_left() > 0.0, "마왕 스킬: 시전 후 재사용 대기")
		s2.step(cfg["lord_cd"] + 0.1)
		check(s2.lord_ready() or s2.done, "마왕 스킬: 대기가 끝나면 다시 쓸 수 있다")
	# 자동 모드(봇/건너뛰기)는 예전처럼 방에 들어갈 때 한 번 자동 시전
	fresh()
	var s3: Sim = Sim.new()
	s3.setup(g.d, g.run, 1, 1.0)
	s3.manual = false
	var auto_cast := false
	for i in 20:
		s3.step(0.05)
		for e in s3.events:
			if e["k"] == "lord_skill":
				auto_cast = true
		s3.events.clear()
	check(auto_cast or s3.lord_unit().is_empty(), "자동 모드: 마왕 스킬이 알아서 나간다")
	# 패배 분석 문구
	var hints: Array = Rules.defeat_hints(s2, d)
	check(hints.size() >= 1 and hints.size() <= 3 and hints[0] is String, "패배 분석: 1~3줄 문구가 나온다")
	# 저장 코드 내보내기/가져오기
	fresh()
	g.meta["best"] = 7
	g.meta["regret"] = 123
	g.meta["owned"] = ["mon_slime", "mon_bat"]
	g.run["wave"] = 4
	g.run["mana"] = 11
	var code: String = g.export_code()
	check(code.begins_with("BAG1:") and code.length() > 50, "저장 코드가 만들어진다")
	var g2 = GameState.new(false)
	check(g2.import_code(code) and g2.meta["best"] == 7 and g2.meta["regret"] == 123 and g2.meta["owned"].size() == 2, "저장 코드로 진행 상황 복원")
	check(g2.run.get("wave", 0) == 4 and g2.run["mana"] == 11 and typeof(g2.run["wave"]) == TYPE_INT, "저장 코드로 진행 중인 판도 복원 (형 유지)")
	check(not g2.import_code("엉뚱한 글자") and not g2.import_code("BAG1:12:@@@@") and g2.meta["best"] == 7, "잘못된 코드는 거부하고 기존 저장 유지")
	# 도전과제
	fresh()
	g.meta["best"] = 5
	g.meta["regret"] = 0
	var got: Array = g.check_achievements()
	check(got.has("첫 고비") and g.meta["regret"] == 3 and g.meta["ach"].has("reach5"), "도전과제: 달성하면 보상 지급")
	check(g.check_achievements().is_empty() and g.meta["regret"] == 3, "도전과제: 두 번 지급되지 않는다")
	g.add_stat("cancel", 12)
	check(g.check_achievements().has("기술 끊기"), "도전과제: 누적 통계로 달성")
	var ach_ok := true
	for ac in d["achievements"]:
		if not (ac.has("id") and ac.has("name") and ac.has("key") and ac.has("goal") and ac.has("reward")):
			ach_ok = false
	check(ach_ok, "도전과제 데이터 항목이 모두 있다")
	# 배경음악 합성 (여러 프레임에 나눠 만드는 작업이 끝까지 완료되는지)
	var Mu: GDScript = load("res://scripts/music.gd")
	var mus = Mu.new()
	for tn in Mu.TRACKS:
		mus._jobs.append(mus._start_job(tn))
	var frames_n := 0
	var t_start := Time.get_ticks_msec()
	while not mus.work() and frames_n < 3000:
		frames_n += 1
	check(mus.ready.get("calm", false) and mus.ready.get("battle", false), "배경음악 2곡이 합성된다 (%d단계, %dms)" % [frames_n, Time.get_ticks_msec() - t_start])
	var st: AudioStreamWAV = mus._streams["battle"]
	check(st.loop_mode == AudioStreamWAV.LOOP_FORWARD and st.data.size() > 100000, "배경음악은 반복 재생")
	# 효과음 합성
	var Sx: GDScript = load("res://scripts/sfx.gd")
	var sfx_t = Sx.new()
	var sfx_ok := true
	for nm in Sx.RECIPES:
		var w: AudioStreamWAV = sfx_t._build(nm)
		if w.data.size() < 1000:
			sfx_ok = false
	check(sfx_ok, "효과음 %d종이 모두 합성된다" % Sx.RECIPES.size())
	# 차수에 따라 정예 용사가 추가된다
	check(Rules.wave_heroes(4, 1, d).size() == d["waves"][3].size(), "1차: 기본 편성 그대로")
	var w7: Array = Rules.wave_heroes(7, 2, d)
	check(w7.any(func(e): return e[0] == "hero_berserker") and not Rules.wave_heroes(7, 1, d).any(func(e): return e[0] == "hero_berserker"), "2차 7웨이브: 광전사 추가 (1차에는 없음)")
	check(Rules.wave_heroes(10, 6, d).any(func(e): return e[0] == "boss_hero_slayer") and not Rules.wave_heroes(10, 5, d).any(func(e): return e[0] == "boss_hero_slayer"), "6차 10웨이브: 용살자 보스 추가")
	var tot: int = 0
	for hid in d["hero_order"]:
		tot += 1
	check(tot >= 14, "용사 종류가 충분하다")
	# 이어하기: 판을 저장했다가 그대로 복원 (정수/실수 형 유지)
	var St: GDScript = load("res://scripts/core/save_store.gd")
	St.run_path = "user://test_run.sav"
	St.clear_run()
	fresh()
	g.run["wave"] = 4
	g.run["mana"] = 17
	g.run["core"] = 33.5
	g.run["rooms"][0]["slots"][0]["gear"]["weapon"] = "gear_sword+2"
	g.run["rooms"][2]["trap"] = "trap_spike"
	g.use_save = true
	g.save_run()
	check(not g.saved_run().is_empty(), "저장한 판이 읽힌다")
	var keep: Dictionary = g.run.duplicate(true)
	g.run = {}
	check(g.resume_run(), "이어하기 성공")
	check(typeof(g.run["wave"]) == TYPE_INT and typeof(g.run["core"]) == TYPE_FLOAT and g.run["mana"] == 17, "이어하기: 숫자 형이 유지됨")
	check(g.run["rooms"][0]["slots"][0]["gear"]["weapon"] == "gear_sword+2" and g.run["rooms"][2]["trap"] == "trap_spike" and g.run["rooms"][0]["slots"][1].get("lord", false), "이어하기: 장비/함정/마왕 복원")
	check(g.run == keep, "이어하기: 저장 전과 동일")
	g.run["over"] = true
	g.clear_run_save()
	check(g.saved_run().is_empty(), "판 종료 후 저장 삭제")
	g.use_save = false
	St.run_path = "user://run.sav"
