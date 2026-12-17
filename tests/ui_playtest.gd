extends SceneTree
# 실제 화면(씬)을 띄워 사람이 하듯 버튼/칸을 눌러 끝까지 플레이한다. 저장 데이터는 쓰지 않는다.
# 실행: Godot --path . --fixed-fps 20 -s tests/ui_playtest.gd -- --nosave

const Rules := preload("res://scripts/core/rules.gd")

var view
var fails := 0
var log_lines: Array = []

func check(cond: bool, name: String) -> void:
	if cond:
		print("  ok   ", name)
	else:
		print("  FAIL ", name)
		fails += 1

func frames(n: int) -> void:
	for i in n:
		await process_frame

func has_btn(id: String) -> bool:
	for b in view.buttons:
		if b["id"] == id:
			return true
	return false

# 화면에 그려진 버튼을 눌러 본다 (모달/비모달 규칙도 실제 입력 경로 그대로)
func tap_btn(id: String) -> bool:
	for i in range(view.buttons.size() - 1, -1, -1):
		var b: Dictionary = view.buttons[i]
		if b["id"] == id:
			view._on_tap(b["rect"].get_center())
			await frames(2)
			return true
	return false

func tap_pos(p: Vector2) -> void:
	view._on_tap(p)
	await frames(2)

func _initialize() -> void:
	run()

func run() -> void:
	var scene: PackedScene = load("res://scenes/main.tscn")
	var main := scene.instantiate()
	root.add_child(main)
	await frames(5)
	view = main.get_child(0)
	check(view != null and view.phase == view.Phase.TITLE, "시작 화면에서 출발")

	print("[시작/튜토리얼]")
	await frames(2)
	check(has_btn("continue") and has_btn("settings") and has_btn("newgame"), "시작 화면 버튼 3개")
	await tap_btn("settings")
	check(view.show_settings, "설정 열림")
	await tap_btn("tog:sound")
	check(not bool(view.game.meta["settings"]["sound"]), "효과음 끄기 토글")
	await tap_btn("tog:sound")
	await tap_btn("settings_close")
	check(not view.show_settings, "설정 닫힘")
	await tap_btn("continue")
	check(view.phase == view.Phase.PREP and view.tut_step == 0, "시작 → 준비 + 튜토리얼 시작")
	var steps := 0
	while view.tut_step >= 0 and steps < 12:
		await tap_btn("tut_next")
		steps += 1
	check(view.tut_step < 0 and steps == view.TUTORIAL.size(), "튜토리얼 %d단계 완료" % steps)

	print("[준비: 구매/배치/합치기]")
	var g = view.game
	g.run["gold"] = 40
	await frames(2)
	var bought := 0
	for k in 4:
		if has_btn("buy:%d" % k):
			await tap_btn("buy:%d" % k)
			bought += 1
	check(bought >= 1 and g.slots().any(func(u): return u != null), "유닛 구매 → 칸에 배치 (%d개)" % bought)
	# 유닛 선택 → 이동
	var first := -1
	for i in 12:
		if g.slots()[i] != null:
			first = i
			break
	await tap_pos(view.slot_positions[first])
	check(view.selected == first, "유닛 선택")
	var empty: int = g.empty_slot()
	await tap_pos(view.slot_positions[empty])
	check(g.slots()[empty] != null and g.slots()[first] == null, "빈 칸으로 이동")
	# 판매
	await tap_pos(view.slot_positions[empty])
	var gold_before: int = g.run["gold"]
	await tap_btn("sell")
	check(g.run["gold"] == gold_before + 2 and g.slots()[empty] == null, "판매 +2골드")
	# 같은 유닛 3개 → ★2
	g.run["slots"][0] = {"id": "fire_knight", "star": 1, "item": ""}
	g.run["slots"][1] = {"id": "fire_knight", "star": 1, "item": ""}
	g.run["offers"][0] = {"id": "fire_knight", "sold": false}
	await frames(2)
	await tap_btn("buy:0")
	var star2 := false
	for u in g.slots():
		if u != null and u["id"] == "fire_knight" and int(u["star"]) == 2:
			star2 = true
	check(star2, "같은 유닛 3개 → 자동 합치기 ★2")
	# 조합
	for i in 12:
		g.run["slots"][i] = null
	g.run["slots"][4] = {"id": "ice_mage", "star": 1, "item": ""}
	g.run["slots"][5] = {"id": "wind_archer", "star": 1, "item": ""}
	await frames(2)
	await tap_pos(view.slot_positions[4])
	await tap_pos(view.slot_positions[5])
	check(g.slots()[5] != null and g.slots()[5]["id"] == "blizzard", "탭 두 번으로 조합 → 눈보라")
	# 아이템 장착
	g.run["items"] = ["sharp_blade", "seal_haste"]
	await frames(2)
	await tap_btn("inv:0")
	await tap_pos(view.slot_positions[5])
	check(str(g.slots()[5]["item"]) == "sharp_blade", "인벤토리 → 유닛 장비 장착")
	await tap_btn("inv:0")
	await tap_pos(view.slot_positions[7])
	check(str(g.run["slot_items"][7]) == "seal_haste", "인벤토리 → 자리 아이템 장착(빈 칸)")
	await tap_pos(view.slot_positions[5])
	await tap_btn("unequip")
	check(str(g.slots()[5]["item"]) == "" and g.run["items"].size() == 1, "해제하면 인벤토리로 복귀")
	await tap_btn("codex")
	check(view.show_codex, "도감 열림")
	await tap_btn("tab:enemies")
	await tap_btn("tab:recipes")
	await tap_btn("codex_close")
	check(not view.show_codex, "도감 닫힘")

	print("[전투 → 결과 → 보상 → 환생까지 자동 진행]")
	# 보스 포함 여러 스테이지를 실제 흐름대로 진행한다
	for i in 12:
		g.run["slots"][i] = {"id": ["forest_ranger", "wind_archer", "fire_mage", "ice_mage"][i % 4], "star": 2, "item": ""}
	await frames(2)
	view.speed = 3.0
	var stages_won := 0
	var saw_reward := false
	var saw_fail := false
	var reached_rebirth := false
	var guard := 0
	while guard < 400 and not reached_rebirth:
		guard += 1
		if view.phase == view.Phase.PREP:
			if not g.run["start_choices"].is_empty():
				await tap_btn("choice:0")
				continue
			# 매 스테이지 구매 가능하면 구매
			for k in 4:
				if has_btn("buy:%d" % k) and int(g.run["gold"]) >= 3 and g.empty_slot() >= 0:
					await tap_btn("buy:%d" % k)
			# 인벤토리 아이템 자동 장착
			if g.run["items"].size() > 0:
				await tap_btn("inv:0")
				await tap_pos(view.slot_positions[0])
				view.inv_sel = -1
			await tap_btn("start")
		elif view.phase == view.Phase.BATTLE:
			await frames(30)
		elif view.phase == view.Phase.RESULT:
			if view.result["won"]:
				stages_won += 1
				if not g.run["reward"].is_empty():
					saw_reward = true
					await tap_btn("reward:0")
					await tap_btn("reward_ok")
				await tap_btn("next")
			else:
				saw_fail = true
				if has_btn("retry"):
					await tap_btn("retry")
				else:
					await tap_btn("to_rebirth")
		elif view.phase == view.Phase.REBIRTH:
			reached_rebirth = true
		else:
			await frames(1)
		# 약한 판을 만들기 위해 일정 스테이지 이후 유닛을 줄여 실패를 유도
		if stages_won >= 14 and view.phase == view.Phase.PREP:
			for i in 12:
				g.run["slots"][i] = null
	check(stages_won >= 3, "스테이지 %d개 클리어" % stages_won)
	check(saw_reward, "보스 보상 선택 화면 진행")
	check(saw_fail, "실패/재도전 흐름 확인")
	check(reached_rebirth, "기회 소진 → 환생 화면 도달 (반복 %d회)" % guard)

	print("[환생 화면]")
	await frames(3)
	var pts0: int = g.meta["points"]
	check(pts0 > 0, "환생 포인트 획득 (%d)" % pts0)
	await tap_btn("upg:atk")
	check(g.upg_level("atk") == 1, "강화 구매")
	await tap_btn("tab:slots")
	await tap_btn("slot:3")
	g.meta["points"] += 20
	await tap_btn("slot_buy")
	check(g.slot_lv(3) == 1, "자리 영구 강화 구매")
	await tap_btn("tab:units")
	await tap_btn("sel:wind_archer")
	await tap_btn("unlock")
	check(g.is_unlocked("wind_archer"), "유닛 해금")
	await tap_btn("sel:fire_knight")
	await tap_btn("unit_buy")
	check(g.unit_lv("fire_knight") == 1, "유닛 영구 강화 구매")
	await tap_btn("tab:enemies")
	await tap_btn("tab:recipes")
	await tap_btn("newlife")
	check(view.phase == view.Phase.PREP and g.run["start_choices"].size() == 3, "새 생애 시작 → 시작 보너스 3택")
	await tap_btn("choice:1")
	check(g.run["start_choices"].is_empty(), "시작 보너스 선택")
	await tap_btn("start")
	await frames(60)
	check(view.phase == view.Phase.BATTLE or view.phase == view.Phase.RESULT, "새 생애에서 전투 진입")

	print("")
	print("결과: ", "모두 통과" if fails == 0 else "%d개 실패" % fails)
	quit(1 if fails > 0 else 0)
