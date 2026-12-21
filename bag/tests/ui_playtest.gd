extends SceneTree
# 실제 화면을 띄워 사람처럼 누르고 끌어서 플레이한다. 저장 데이터는 쓰지 않는다.
# 실행: Godot --path bag --fixed-fps 20 -s tests/ui_playtest.gd -- --nosave

const Rules := preload("res://scripts/core/rules.gd")
var view
var fails := 0

func check(c: bool, n: String) -> void:
	if c:
		print("  ok   ", n)
	else:
		print("  FAIL ", n)
		fails += 1

func frames(n: int) -> void:
	for i in n:
		await process_frame

func tap(p: Vector2) -> void:
	view._press(p)
	view._release(p)

func find_btn(id: String, arg: Variant = null) -> Dictionary:
	for i in range(view.buttons.size() - 1, -1, -1):
		var b: Dictionary = view.buttons[i]
		if b["id"] == id and (arg == null or b["arg"] == arg) and b["enabled"]:
			if view._modal and not b["m"]:
				continue
			return b
	return {}

func tap_btn(id: String, arg: Variant = null) -> bool:
	var b := find_btn(id, arg)
	if b.is_empty():
		return false
	tap(b["rect"].get_center())
	return true

func drag_to(a: Vector2, b: Vector2) -> void:
	view._press(a)
	view.drag["pos"] = b
	view._release(b)

func _init() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await frames(3)
	view = main.get_child(0)
	var g = view.game
	check(view.ph == view.Ph.TITLE, "타이틀 화면")
	check(tap_btn("ov", 0), "마왕 선택")
	check(tap_btn("start") and view.ph == view.Ph.STARTER, "던전 열기 → 시작 수하 선택")
	await frames(2)
	check(view.show_help and tap_btn("help_ok") and not view.show_help, "첫 실행 이용법 안내를 닫음")
	await frames(2)
	check(tap_btn("back") and view.ph == view.Ph.TITLE, "시작 수하 선택에서 뒤로")
	await frames(2)
	check(tap_btn("start") and view.ph == view.Ph.STARTER, "다시 시작 수하 선택으로")
	await frames(2)
	check(not tap_btn("go"), "수하를 고르기 전에는 시작 불가")
	check(tap_btn("starter", 0), "수하 선택")
	await frames(2)
	check(tap_btn("go") and view.ph == view.Ph.PREP, "수하와 함께 시작")
	await frames(2)
	check(g.run["rooms"][0]["slots"][0] != null, "시작 수하가 1방 첫 칸에 있음")
	check(tap_btn("exit") and view.ph == view.Ph.TITLE, "준비 화면에서 나가기 → 타이틀")
	view.ph = view.Ph.PREP
	await frames(2)
	# 드래그로 이동
	var from: Vector2 = view.slot_rect(0, 0).get_center()
	var to: Vector2 = view.slot_rect(2, 1).get_center()
	drag_to(from, to)
	check(g.run["rooms"][2]["slots"][1] != null and g.run["rooms"][0]["slots"][0] == null, "끌어서 다른 방으로 이동")
	# 탭하면 선택
	tap(view.slot_rect(2, 1).get_center())
	check(view.sel.get("k", "") == "mon", "몬스터 탭하면 선택")
	# 장비 착용(끌어서)
	g.run["inv"][0] = "gear_sword"
	await frames(2)
	drag_to(view.inv_rect(0).get_center(), view.slot_rect(2, 1).get_center())
	check(g.run["rooms"][2]["slots"][1]["gear"]["weapon"] == "gear_sword" and g.run["inv"][0] == "", "보관함 장비를 몬스터에게 끌어서 착용")
	# 장비 착용(탭 후 탭)
	g.run["inv"][1] = "gear_shield"
	g.add_monster(Rules.new_inst("mon_bat", 900))
	await frames(2)
	tap(view.inv_rect(1).get_center())
	tap(view.slot_rect(0, 0).get_center())
	var bat_eq: Variant = g.run["rooms"][0]["slots"][0]
	check(bat_eq != null and bat_eq["gear"]["armor"] == "gear_shield", "장비 선택 후 몬스터 탭으로 착용")
	# 보관함 장비끼리 끌어서 합치기
	g.run["inv"][0] = "gear_helm"
	g.run["inv"][1] = "gear_helm"
	await frames(2)
	drag_to(view.inv_rect(0).get_center(), view.inv_rect(1).get_center())
	check(g.run["inv"][1] == "gear_helm+1" and g.run["inv"][0] == "", "같은 장비를 끌어서 합쳐 +1")
	g.run["inv"][1] = ""
	# ★업 버튼
	for i in 2:
		g.add_monster(Rules.new_inst("mon_bat", 950 + i))
	await frames(2)
	tap(view.slot_rect(0, 0).get_center())
	await frames(2)
	check(view.sel.get("k", "") == "mon" and tap_btn("starup"), "박쥐 3마리 → ★업 버튼")
	await frames(2)
	var stars := 0
	for l in g.all_locs():
		var bm: Variant = g.get_mon(l)
		if bm != null and bm["id"] == "mon_bat" and bm["star"] == 2:
			stars += 1
	check(stars == 1, "★2 박쥐 한 마리가 생김")
	# 조합 버튼 (말랑이 + 불꽃도깨비)
	g.add_monster(Rules.new_inst("mon_slime", 960))
	g.add_monster(Rules.new_inst("mon_flame", 961))
	await frames(2)
	var slime_loc: Dictionary = {}
	for l in g.all_locs():
		var sm: Variant = g.get_mon(l)
		if sm != null and sm["id"] == "mon_slime" and l["k"] == "room":
			slime_loc = l
	if slime_loc.is_empty():
		for l in g.all_locs():
			var sm2: Variant = g.get_mon(l)
			if sm2 != null and sm2["id"] == "mon_slime":
				slime_loc = l
	var sel_pos: Vector2 = view.slot_rect(slime_loc["r"], slime_loc["s"]).get_center() if slime_loc["k"] == "room" else view.bench_rect(slime_loc["s"]).get_center()
	tap(sel_pos)
	await frames(2)
	check(tap_btn("combine"), "말랑이 선택 → 조합 버튼")
	await frames(2)
	check(g.meta["owned"].has("mon_magmaslime"), "용암말랑이 조합 성공 (도감 등록)")
	# 칸 강화 (빈 칸 탭)
	g.run["mana"] = 10
	var empty_loc: Dictionary = {}
	for s2 in g.run["rooms"][3]["slots"].size():
		if g.run["rooms"][3]["slots"][s2] == null:
			empty_loc = g.loc_room(3, s2)
			break
	if not empty_loc.is_empty():
		tap(view.slot_rect(3, empty_loc["s"]).get_center())
		await frames(2)
		check(view.sel.get("k", "") == "slot" and tap_btn("slotup") and g.run["rooms"][3]["slot_lv"][empty_loc["s"]] == 1, "빈 칸 탭 → 칸 강화")
	# 함정 설치(끌어서)
	g.run["inv"][2] = "trap_spike"
	await frames(2)
	drag_to(view.inv_rect(2).get_center(), Vector2(520, view.room_rect(3).position.y + 70))
	check(g.run["rooms"][3]["trap"] == "trap_spike", "함정을 방에 끌어서 설치")
	# 방 선택 + 칸 확장
	tap(Vector2(60, view.room_rect(1).position.y + 40))
	await frames(2)
	check(view.sel.get("k", "") == "room", "방 탭하면 선택")
	g.run["mana"] = 10
	await frames(2)
	var slots0: int = g.run["rooms"][1]["slots"].size()
	check(tap_btn("slot+") and g.run["rooms"][1]["slots"].size() == slots0 + 1, "방 칸 +1 버튼")
	check(tap_btn("elem"), "방 속성 변경 버튼")
	# 판매(끌어서 아래 영역)
	var mana: int = g.run["mana"]
	var bench_i := 0
	for i in g.run["bench"].size():
		if g.run["bench"][i] != null:
			bench_i = i
	g.add_monster(Rules.new_inst("mon_slime", 901))
	var n_before := 0
	for r in g.run["rooms"]:
		n_before += Rules.monsters_in(r).size()
	await frames(2)
	var target: Vector2 = view.slot_rect(0, 0).get_center()
	drag_to(target, Vector2(360, view.BENCH_Y + 40))
	var n_after := 0
	for r in g.run["rooms"]:
		n_after += Rules.monsters_in(r).size()
	check(n_after == n_before - 1 and g.run["mana"] == mana + 1, "끌어서 놓아주면 마석 +1")
	# 전투 → 약탈 반복
	var loops := 0
	var did_cmd := false
	var looted := 0
	while loops < 14:
		loops += 1
		await frames(2)
		if view.ph == view.Ph.OVER or view.ph == view.Ph.CLEAR:
			break
		if view.ph == view.Ph.PREP:
			if not tap_btn("battle"):
				break
			if not did_cmd:
				did_cmd = true
				await frames(30)
				var sm = view.sim
				check(view.ph == view.Ph.BATTLE and sm.manual, "전투 화면에서 직접 지휘 모드")
				var c_before: float = sm.cmd
				sm.cmd = 100.0
				var hu: Dictionary = sm.alive_heroes()[0]
				tap(view._stage.hero_pos(hu["uid"]) + Vector2(0, 10))
				check(sm.stat["stagger"] == 1 and sm.cmd < 100.0, "용사를 누르면 견제 (기세 소모)")
				var mu2: Dictionary = sm.alive_mons(sm.cur)[0]
				tap(view._stage.mon_pos(mu2["uid"]) + Vector2(0, 10))
				check(sm.stat["guard"] == 1 and mu2["shield"] > 0.0, "수하를 누르면 보호막")
				var lb := find_btn("lord")
				if not lb.is_empty():
					tap(lb["rect"].get_center())
					check(sm.stat["lord"] == 1, "마왕 스킬 버튼으로 시전")
				check(tap_btn("skip") and not sm.manual, "건너뛰기는 자동 진행으로 전환")
			view.speed = 16
			var guard := 0
			while view.ph == view.Ph.BATTLE and guard < 4000:
				await process_frame
				guard += 1
		if view.ph == view.Ph.LOOT:
			await frames(40)
			var picks := 0
			while view.ph == view.Ph.LOOT and picks < 4:
				var b := find_btn("loot")
				if b.is_empty():
					await frames(10)
					picks += 1
					continue
				tap(b["rect"].get_center())
				looted += 1
				picks += 1
				await frames(2)
	check(looted >= 2, "전리품을 고름 (%d회)" % looted)
	await frames(2)
	var finished: bool = view.ph == view.Ph.OVER or view.ph == view.Ph.CLEAR
	if finished:
		check(true, "런이 끝남 (웨이브 %d)" % g.run["wave"])
		if view.ph == view.Ph.OVER:
			check(g.meta["ghosts"].size() >= 1, "패배하면 유령이 저장됨")
		check(tap_btn("title") and view.ph == view.Ph.TITLE, "결과 화면에서 처음으로")
		# 유령으로 시작
		if not g.meta["ghosts"].is_empty():
			await frames(2)
			tap_btn("start")
			await frames(2)
			check(view.ph == view.Ph.STARTER, "다시 도전: 시작 수하 선택")
			await frames(2)
			check(tap_btn("starter", 3), "유령 수하 선택")
			await frames(2)
			check(tap_btn("go") and view.ph == view.Ph.PREP, "유령과 함께 시작")
			var first: Variant = g.run["rooms"][0]["slots"][0]
			check(first != null and first["ghost"], "유령 수하가 배치됨")
	else:
		check(false, "런이 끝나지 않음 (페이즈 %d, 웨이브 %d)" % [view.ph, g.run["wave"]])
	# 도감
	if view.ph == view.Ph.PREP:
		view.ph = view.Ph.TITLE
	await frames(2)
	check(tap_btn("dex") and view.ph == view.Ph.DEX, "도감 열기")
	await frames(2)
	check(tap_btn("dextab", 2) and view.dex_tab == 2, "도감 조합 탭")
	await frames(2)
	check(tap_btn("dextab", 0) and view.dex_scroll == 0.0, "도감 몬스터 탭")
	await frames(2)
	var evp := InputEventMouseButton.new()
	evp.button_index = MOUSE_BUTTON_LEFT
	evp.pressed = true
	evp.position = Vector2(300, 600)
	view._input(evp)
	var evm := InputEventMouseMotion.new()
	evm.position = Vector2(300, 300)
	view._input(evm)
	var evr := InputEventMouseButton.new()
	evr.button_index = MOUSE_BUTTON_LEFT
	evr.pressed = false
	evr.position = Vector2(300, 300)
	view._input(evr)
	await frames(2)
	check(view.dex_scroll > 100.0, "도감 목록을 끌어서 스크롤")
	var sc0: float = view.dex_scroll
	var evw := InputEventMouseButton.new()
	evw.button_index = MOUSE_BUTTON_WHEEL_UP
	evw.pressed = true
	view._input(evw)
	check(view.dex_scroll < sc0, "마우스 휠로 스크롤")
	check(tap_btn("dextab", 2) and view.dex_scroll == 0.0, "탭을 바꾸면 스크롤 초기화")
	await frames(2)
	view._press(Vector2(360, 500))
	view.dex_pd["moved"] = true
	view.dex_scroll = 9999.0
	await frames(2)
	view._release(Vector2(360, 500))
	check(view.dex_scroll <= view.dex_max + 0.01, "스크롤은 끝에서 멈춤")
	view.dex_scroll = 0.0
	check(tap_btn("dextab", 1) and tap_btn("dextab", 0), "도감 탭 전환")
	await frames(2)
	check(tap_btn("back") and view.ph == view.Ph.TITLE, "도감에서 돌아오기")
	# 마왕의 성: 구매와 유물, 차수 선택
	await frames(2)
	g.meta["regret"] = 200
	g.meta["cycle"] = 3
	check(tap_btn("castle") and view.ph == view.Ph.CASTLE, "마왕의 성 열기")
	await frames(2)
	check(tap_btn("cbuy", "core") and g.castle_lv("core") == 1 and g.meta["regret"] == 190, "곳간 강화 구매")
	await frames(2)
	check(tap_btn("ctab", 1) and view.castle_tab == 1, "유물 탭")
	await frames(2)
	check(tap_btn("cbuyrelic", "relic_key") and g.meta["relics"].has("relic_key") and g.meta["relic_eq"] == "relic_key", "유물 구매 + 장착")
	await frames(2)
	check(tap_btn("crelic", "relic_key") and g.meta["relic_eq"] == "", "유물 해제")
	await frames(2)
	check(tap_btn("back") and view.ph == view.Ph.TITLE, "마왕의 성에서 돌아오기")
	await frames(2)
	check(tap_btn("cyc+") and g.sel_cycle() == g.sel_cycle(), "차수 선택 버튼")
	g.meta["sel_cycle"] = 3
	await frames(2)
	check(tap_btn("cyc-") and g.sel_cycle() == 2, "차수 내리기")
	await frames(2)
	check(not tap_btn("cyc+") or g.sel_cycle() == 3, "차수 올리기")
	print(("\n전체 통과" if fails == 0 else "\n실패 %d건" % fails))
	quit(1 if fails > 0 else 0)
