extends SceneTree
# 간단한 규칙으로 자동 플레이하여 난이도를 가늠한다.
# 실행: Godot --headless --path bag -s tests/balance_bot.gd -- 30 [wave_growth]

const Rules := preload("res://scripts/core/rules.gd")
const GameState := preload("res://scripts/core/game_state.gd")
const Sim := preload("res://scripts/core/sim.gd")

var g
var cyc := 1
var castle_lv := 0

func _init() -> void:
	var n := 30
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		n = int(args[0])
	g = GameState.new(false)
	if args.size() > 1:
		g.cfg["wave_growth"] = float(args[1])
	if args.size() > 2 and args[2] != "v":
		g.cfg["mon_mult"] = float(args[2])
	if args.size() > 3:
		cyc = int(args[3])
	if args.size() > 4:
		castle_lv = int(args[4])
	print("차수 %d, 곳간 강화 레벨 %d" % [cyc, castle_lv])
	for ov in g.d["overlord_order"]:
		var waves: Array = []
		for i in n:
			waves.append(play_run(ov))
		waves.sort()
		var clears := waves.count(int(g.cfg["final_wave"]) + 1)
		var sum := 0
		for w in waves:
			sum += w
		var hist := {}
		for w in waves:
			hist[w] = hist.get(w, 0) + 1
		var hs := ""
		for w in range(1, int(g.cfg["final_wave"]) + 2):
			hs += "%d:%d " % [w, hist.get(w, 0)]
		print("  사망 웨이브 분포(11=클리어) ", hs)
		print("%-16s 평균 %.1f  중앙 %d  최저 %d  최고 %d  클리어 %d/%d" % [ov, float(sum) / n, waves[n / 2], waves[0], waves[n - 1], clears, n])
	quit()

func all_mons() -> Array:
	var out: Array = []
	for room in g.run["rooms"]:
		out.append_array(Rules.monsters_in(room))
	for m in g.run["bench"]:
		if m != null:
			out.append(m)
	return out

func arrange() -> void:
	var mons := all_mons()
	for room in g.run["rooms"]:
		for i in room["slots"].size():
			room["slots"][i] = null
	for i in g.run["bench"].size():
		g.run["bench"][i] = null
	# 단단한 순서로, 속성이 맞는 방을 우선
	mons.sort_custom(func(a, b): return g.d["monsters"][a["id"]]["hp"] + a["hb"] > g.d["monsters"][b["id"]]["hp"] + b["hb"])
	var rest: Array = []
	for m in mons:
		var el: String = g.d["monsters"][m["id"]]["element"]
		var placed := false
		for room in g.run["rooms"]:
			if room["el"] == el:
				var i: int = room["slots"].find(null)
				if i >= 0:
					room["slots"][i] = m
					placed = true
					break
		if not placed:
			rest.append(m)
	for m in rest:
		g.add_monster(m)

func prep() -> void:
	# 삼키기
	for r in g.run["rooms"].size():
		for s in g.run["rooms"][r]["slots"].size():
			for t in [s - 1, s + 1]:
				if g.can_devour(g.loc_room(r, s), g.loc_room(r, t)):
					g.devour(g.loc_room(r, s), g.loc_room(r, t))
					break
	# 칸 확장
	while g.run["mana"] >= 4 and g.free_spot() == false:
		var done := false
		for r in g.run["rooms"].size():
			if g.slot_cost(r) >= 0 and g.run["mana"] >= g.slot_cost(r):
				g.expand_slot(r)
				done = true
				break
		if not done:
			break
	# 합치기: ★업과 조합 (가능한 것은 모두)
	var again := true
	while again:
		again = false
		for l in g.all_locs():
			if g.get_mon(l) != null and g.can_star_merge(l):
				g.star_merge(l)
				again = true
				break
		if again:
			continue
		for l in g.all_locs():
			if g.get_mon(l) == null:
				continue
			var opts: Array = g.recipe_options(l)
			if not opts.is_empty():
				g.combine(l, opts[0])
				again = true
				break
	arrange()
	# 남은 마석으로 칸 강화 (몬스터가 있는 칸, 낮은 레벨 우선)
	var guard_up := 0
	while guard_up < 40:
		guard_up += 1
		var pick := Vector2i(-1, -1)
		var best_lv := 99
		for r in g.run["rooms"].size():
			for s in g.run["rooms"][r]["slots"].size():
				if g.run["rooms"][r]["slots"][s] != null:
					var lv: int = g.run["rooms"][r]["slot_lv"][s]
					var c: int = g.slot_up_cost(r, s)
					if c >= 0 and c <= g.run["mana"] and lv < best_lv:
						best_lv = lv
						pick = Vector2i(r, s)
		if pick.x < 0:
			break
		g.upgrade_slot(pick.x, pick.y)
	# 마왕 강화: 칸 강화 뒤 남는 마석으로
	while g.lord_up_cost() >= 0 and g.lord_up_cost() <= g.run["mana"]:
		g.upgrade_lord()
	# 장비/함정
	for i in g.run["inv"].size():
		var id: String = g.run["inv"][i]
		if id == "":
			continue
		if g.d["gear"].has(id):
			var slot: String = g.d["gear"][Rules.gear_base(id)]["slot"]
			var best: Variant = null
			for m in all_mons():
				if (m["gear"][slot] == "" or m["gear"][slot] == id) and (best == null or g.d["monsters"][m["id"]]["atk"] > g.d["monsters"][best["id"]]["atk"]):
					best = m
			if best != null:
				for r in g.run["rooms"].size():
					for s2 in g.run["rooms"][r]["slots"].size():
						if g.run["rooms"][r]["slots"][s2] == best:
							g.equip(i, g.loc_room(r, s2))
		elif g.d["traps"].has(id):
			for r in g.run["rooms"].size():
				if g.run["rooms"][r]["trap"] == "":
					g.set_trap(i, r)
					break

func pick_loot() -> void:
	var best := 0
	var bs := -1.0
	for i in g.run["loot"].size():
		var o: Dictionary = g.run["loot"][i]
		var sc := 1.0
		match o["t"]:
			"egg": sc = 5.0 if g.free_spot() else 1.0
			"gear": sc = 4.0
			"trap": sc = 2.5
			"mana": sc = 2.0
		if sc > bs:
			bs = sc
			best = i
	g.take_loot(best)

func play_run(ov: String) -> int:
	g.meta["cycle"] = cyc
	g.meta["sel_cycle"] = cyc
	g.meta["castle"] = {}
	for e in g.d["cycle"]["castle"]:
		g.meta["castle"][e["id"]] = mini(castle_lv, int(e["max"]))
	var pool: Array = g.starter_pool()
	g.new_run(ov, {"kind": "egg", "id": pool[g.rng.randi() % pool.size()]})
	while true:
		prep()
		var s: Sim = g.start_battle()
		var guard := 0
		while not s.done and guard < 20000:
			s.step(0.05)
			s.events.clear()
			guard += 1
		if OS.get_cmdline_user_args().has("v"):
			print("  w", g.run["wave"], " 몬스터 ", all_mons().size(), " 장비 ", all_mons().filter(func(m): return not Rules.gear_list(m).is_empty()).size(), " 핵 ", int(g.run["core"]), " 생존 ", s.alive_heroes().size(), "/", s.heroes.size())
		g.finish_battle(s)
		if g.run["over"]:
			return g.run["wave"]
		if g.run["cleared"]:
			return int(g.cfg["final_wave"]) + 1
		while not g.run["loot"].is_empty():
			pick_loot()
	return 0
