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
	slime["gear"] = "gear_book"
	var gb: Dictionary = Rules.stats(slime, room, d)
	check(gb["dtype"] == "magic" and gb["atk"] > neu["atk"], "마도서: 마법 피해로 변환, 공격 +2")
	slime["gear"] = ""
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
	check(g.equip(0, g.loc_room(2, 1)) == "" and g.get_mon(g.loc_room(2, 1))["gear"] == "gear_sword", "장비 착용")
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
	print(("\n전체 통과" if fails == 0 else "\n실패 %d건" % fails))
	quit(1 if fails > 0 else 0)
