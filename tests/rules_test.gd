extends SceneTree
# 실행: Godot --headless --path . -s tests/rules_test.gd

const Rules := preload("res://scripts/core/rules.gd")
const GameState := preload("res://scripts/core/game_state.gd")
const Sim := preload("res://scripts/battle/battle_sim.gd")

var fails := 0

func check(cond: bool, name: String) -> void:
	if cond:
		print("  ok   ", name)
	else:
		print("  FAIL ", name)
		fails += 1

func empty_slots() -> Array:
	var s: Array = []
	for i in 12:
		s.append(null)
	return s

func _init() -> void:
	var g := GameState.new(false)
	var defs := g.units
	var cfg := g.cfg
	print("[merge]")
	var s := empty_slots()
	for i in 3:
		s[i] = {"id": "fire_knight", "star": 1}
	var ev := Rules.merge_all(s, 2)
	check(ev.size() == 1 and s[2] != null and int(s[2]["star"]) == 2 and s[0] == null and s[1] == null, "3개 합치면 ★2, prefer 칸에 남음")
	s = empty_slots()
	for i in 9:
		s[i] = {"id": "fire_knight", "star": 1}
	Rules.merge_all(s, 0)
	var stars3 := 0
	for u in s:
		if u != null and int(u["star"]) == 3:
			stars3 += 1
	check(stars3 == 1, "9개 → 연쇄 합치기로 ★3 하나")
	s = empty_slots()
	s[0] = {"id": "fire_knight", "star": 1}
	s[1] = {"id": "fire_knight", "star": 1}
	s[2] = {"id": "fire_mage", "star": 1}
	check(Rules.merge_all(s).is_empty(), "다른 유닛은 합쳐지지 않음")

	print("[recipe]")
	check(Rules.find_recipe("fire_mage", "water_archer", g.recipes) == "steam_cannon", "레시피 a,b")
	check(Rules.find_recipe("water_archer", "fire_mage", g.recipes) == "steam_cannon", "레시피 b,a (순서 무관)")
	check(Rules.find_recipe("fire_mage", "fire_knight", g.recipes) == "", "없는 레시피")
	g.run["slots"] = empty_slots()
	g.run["slots"][0] = {"id": "fire_mage", "star": 1}
	g.run["slots"][1] = {"id": "water_archer", "star": 2}
	var r := g.move_or_combine(0, 1)
	check(r["kind"] == "combine" and g.run["slots"][1]["id"] == "steam_cannon" and int(g.run["slots"][1]["star"]) == 2 and g.run["slots"][0] == null, "조합: 결과 ★은 높은 쪽")
	g.run["slots"][3] = {"id": "fire_knight", "star": 1}
	check(g.move_or_combine(3, 5)["kind"] == "move", "빈 칸으로 이동")
	g.run["slots"][6] = {"id": "water_priest", "star": 1}
	check(g.move_or_combine(5, 6)["kind"] == "swap", "레시피 없으면 교환")

	print("[synergy]")
	s = empty_slots()
	s[0] = {"id": "fire_knight", "star": 1}
	s[1] = {"id": "fire_mage", "star": 1}
	var b := Rules.compute_buffs(s, defs, cfg)
	check(is_equal_approx(b[0]["dmg"], 1.0 + 0.10 + 0.15), "불 2마리: 공격력 +10%, 이웃 같은 속성 +15%")
	check(is_equal_approx(b[1]["dmg"], 1.10), "불꽃술사는 시너지만")
	s = empty_slots()
	s[0] = {"id": "forest_sage", "star": 1}
	s[11] = {"id": "water_archer", "star": 1}
	s[1] = {"id": "fire_knight", "star": 1}
	b = Rules.compute_buffs(s, defs, cfg)
	check(is_equal_approx(b[11]["dmg"], 1.25) and is_equal_approx(b[1]["dmg"], 1.25), "현자 오라: 양옆 +25% (12번↔1번 원형 연결)")
	s[0]["star"] = 2
	b = Rules.compute_buffs(s, defs, cfg)
	check(is_equal_approx(b[11]["dmg"], 1.0 + 0.25 * 1.5), "오라는 ★에 따라 증가")

	print("[wave]")
	var w1 := g.wave_for(7)
	var w2 := g.wave_for(7)
	check(w1["dirs"] == w2["dirs"] and w1["entries"].size() == w2["entries"].size(), "같은 seed/스테이지 → 같은 웨이브")
	check(g.wave_for(10)["boss"] and not g.wave_for(9)["boss"], "10스테이지마다 보스")
	check(g.wave_for(15)["dirs"].size() == 2 and g.wave_for(14)["dirs"].size() == 1, "15스테이지부터 2방향")

	print("[economy]")
	g.new_run()
	g.run["gold"] = 25
	check(g.interest_now() == 2, "이자: 25골드 → 2")
	g.run["gold"] = 999
	check(g.interest_now() == 5, "이자 최대 5")
	g.new_run()
	g.run["offers"] = [{"id": "fire_knight", "sold": false}, {"id": "fire_knight", "sold": false}, {"id": "fire_knight", "sold": false}, {"id": "fire_knight", "sold": false}]
	g.run["gold"] = 12
	for i in 3:
		g.buy(i)
	check(g.run["slots"][2] != null and int(g.run["slots"][2]["star"]) == 2 and int(g.run["gold"]) == 3, "3번 구매 → 자동 합치기 ★2")

	print("[life/rebirth]")
	g.new_run()
	var lives := g.settle_fail()
	check(lives == 2, "실패 시 기회 -1")
	g.run["stage"] = 10
	g.run["lives"] = 2
	g.settle_win()
	check(int(g.run["lives"]) == 3 and int(g.run["stage"]) == 11, "보스 클리어: 기회 +1, 다음 스테이지")
	g.run["cleared"] = 10
	var pf := g.rebirth_points(false)
	var pv := g.rebirth_points(true)
	check(pv > pf and pf > 0, "선택적 환생이 보상 더 많음 (%d vs %d)" % [pv, pf])
	g.meta["points"] = 100
	check(g.buy_upgrade("atk") and g.atk_mult() > 1.0, "업그레이드 구매")

	print("[unlock/codex]")
	g.new_run()
	var starters: Array = g.starter_ids()
	check(starters.size() == 6 and not g.is_unlocked("wind_archer"), "기본 유닛 6종만 해금 상태")
	var ok_pool := true
	for i in 30:
		g.roll_offers()
		for o in g.run["offers"]:
			if not g.is_unlocked(o["id"]):
				ok_pool = false
	check(ok_pool, "상점에는 해금된 유닛만 등장")
	g.meta["points"] = 5
	check(not g.buy_unlock("wind_archer"), "포인트 부족하면 해금 실패")
	g.meta["points"] = 20
	check(g.buy_unlock("wind_archer") and g.is_unlocked("wind_archer") and int(g.meta["points"]) == 10, "해금 시 포인트 차감")
	check(not g.unit_known("blizzard"), "상위 유닛은 만들기 전에는 도감에서 숨김")
	g.run["slots"] = empty_slots()
	g.run["slots"][0] = {"id": "ice_mage", "star": 1}
	g.run["slots"][1] = {"id": "wind_archer", "star": 1}
	g.move_or_combine(0, 1)
	check(g.unit_known("blizzard") and g.is_seen("recipes", "blizzard"), "조합하면 도감에 등록")
	var all_recipes_valid := true
	for rc in g.recipes:
		if not (g.units.has(rc["a"]) and g.units.has(rc["b"]) and g.units.has(rc["result"])):
			all_recipes_valid = false
	check(all_recipes_valid, "모든 레시피가 존재하는 유닛을 가리킴")

	print("[items]")
	g.new_run()
	g.run["slots"] = empty_slots()
	g.run["slots"][0] = {"id": "fire_knight", "star": 1, "item": ""}
	g.run["items"] = ["altar_power", "sharp_blade", "resonance", "eagle_eye"]
	check(g.equip(0, 0) == "" and g.run["slot_items"][0] == "altar_power" and g.run["items"].size() == 3, "자리 아이템 장착 → 인벤토리 감소")
	check(g.equip(0, 0) == "" and g.run["slots"][0]["item"] == "sharp_blade", "유닛 장비 장착")
	check(g.equip(1, 5) != "" and g.run["items"].size() == 2, "빈 칸에 유닛 장비는 장착 불가")
	b = Rules.compute_buffs(g.run["slots"], defs, cfg, g.run["slot_items"], g.items)
	check(is_equal_approx(b[0]["dmg"], 1.0 + 0.30 + 0.40), "자리 +30% 와 장비 +40% 합산")
	g.equip(0, 1)  # 공명석을 1번 칸에
	b = Rules.compute_buffs(g.run["slots"], defs, cfg, g.run["slot_items"], g.items)
	check(is_equal_approx(b[0]["dmg"], 1.0 + 0.30 + 0.40 + 0.10), "공명석: 이웃 칸에 절반 전달 (0번 칸 +10%)")
	check(g.unequip_all(0) and g.run["slot_items"][0] == "" and g.run["slots"][0]["item"] == "", "해제하면 모두 인벤토리로")
	g.run["slots"] = empty_slots()
	for i in 3:
		g.run["slots"][i] = {"id": "fire_knight", "star": 1, "item": "swift_boots" if i == 1 else ""}
	var evs := Rules.merge_all(g.run["slots"], 0)
	var freed := 0
	for e2 in evs:
		if e2.has("freed"):
			freed += 1
	check(freed == 1, "합쳐져 사라지는 유닛의 장비는 돌려줌")

	print("[boss/trial/choices]")
	var wb := g.wave_for(10)
	check(wb["boss_id"] == "gatekeeper" and g.wave_for(20)["boss_id"] == "summoner" and g.wave_for(60)["boss_id"] == "gatekeeper", "보스 종류가 10스테이지마다 순환")
	g.run["trial"] = 0
	var hp_t0: float = g.wave_for(5)["entries"][0]["hp"]
	g.run["trial"] = 2
	var hp_t2: float = g.wave_for(5)["entries"][0]["hp"]
	check(hp_t2 > hp_t0 * 1.4, "시련 단계가 오르면 적 체력 증가")
	g.run["trial"] = 0
	g.meta["rebirths"] = 1
	g.new_run()
	check(g.run["start_choices"].size() == 3, "환생 이후 새 생애는 시작 보너스 3개 제시")
	var gold0: int = g.run["gold"]
	g.run["start_choices"][0] = {"kind": "gold", "id": ""}
	g.pick_start_choice(0)
	check(g.run["start_choices"].is_empty() and int(g.run["gold"]) == gold0 + 12, "시작 보너스 선택 적용")
	g.run["stage"] = 10
	var sres := g.settle_win()
	check(sres["boss"] and g.run["reward"].size() == 3, "보스 클리어 시 아이템 3개 중 선택")
	g.take_reward(1)
	check(g.run["reward"].is_empty(), "보상 선택 후 목록 비움")
	g.meta["points"] = 50
	check(g.buy_slot_lv(3) and g.slot_lv(3) == 1 and g.buy_unit_lv("fire_knight"), "자리/유닛 영구 강화 구매")
	g.run["slots"][3] = {"id": "fire_knight", "star": 1, "item": ""}
	var pm: Array = g.perm_mults()
	check(is_equal_approx(pm[3], (1.0 + float(cfg["perm"]["slot_dmg_per"])) * (1.0 + float(cfg["perm"]["unit_dmg_per"]))), "영구 강화 배수: 자리 x 유닛")
	g.run["trial"] = 0
	g.run["cleared"] = 25
	g.meta["trial_max"] = 0
	g.do_rebirth(false)
	check(int(g.meta["trial_max"]) == 1 and str(g.meta["legacy"]) != "", "20스테이지 클리어 → 시련 1단계 개방, 계승 유닛 기록")

	print("[boss sim]")
	for bid in ["gatekeeper", "summoner", "witch", "splitter", "healer_king"]:
		var st := 10 * (["gatekeeper", "summoner", "witch", "splitter", "healer_king"].find(bid) + 1)
		g.new_run()
		g.run["slots"] = empty_slots()
		for i in 12:
			g.run["slots"][i] = {"id": "forest_ranger", "star": 3, "item": ""}
		var sm := Sim.new()
		var c2 := Vector2(360, 540)
		sm.setup({"cfg": cfg, "enemy_defs": g.enemies, "boss_defs": g.bosses, "unit_defs": defs, "items": g.items,
			"slots": g.run["slots"], "slot_items": g.run["slot_items"], "perm": g.perm_mults(),
			"slot_pos": Rules.slot_positions(c2, 250.0, 12), "center": c2, "village_radius": 70.0,
			"bounds": Rect2(0, 0, 720, 1280), "wave": g.wave_for(st), "village_hp": 999.0, "atk_mult": 1.0})
		var tt := 0.0
		while not sm.finished and tt < 400.0:
			sm.step(0.05)
			tt += 0.05
		check(sm.finished and sm.kills >= 1, "보스 %s: 전투 종료 (%.0f초, 처치 %d/%d)" % [bid, tt, sm.kills, sm.total])

	print("[sim]")
	g.new_run()
	g.run["slots"][0] = {"id": "fire_knight", "star": 1}
	var sim := Sim.new()
	var center := Vector2(360, 540)
	sim.setup({"cfg": cfg, "enemy_defs": g.enemies, "unit_defs": defs, "slots": g.run["slots"],
		"slot_pos": Rules.slot_positions(center, 250.0, 12), "center": center, "village_radius": 70.0,
		"bounds": Rect2(0, 0, 720, 1280), "wave": g.wave_for(1), "village_hp": 20.0, "atk_mult": 1.0})
	var t := 0.0
	while not sim.finished and t < 300.0:
		sim.step(0.05)
		t += 0.05
	check(sim.finished, "전투가 종료됨 (%.1f초, 처치 %d/%d, 마을 %.0f)" % [t, sim.kills, sim.total, sim.village_hp])

	print("")
	print("결과: ", "모두 통과" if fails == 0 else "%d개 실패" % fails)
	quit(1 if fails > 0 else 0)
