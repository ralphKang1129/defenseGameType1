extends RefCounted
# 런 상태, 던전 조작, 약탈, 유령, 도감, 저장. 화면과 분리되어 테스트 가능.

const Loader := preload("res://scripts/core/data_loader.gd")
const Rules := preload("res://scripts/core/rules.gd")
const Store := preload("res://scripts/core/save_store.gd")
const Sim := preload("res://scripts/core/sim.gd")
const SAVE_VERSION := 1

var d: Dictionary
var cfg: Dictionary
var use_save := true
var meta := {}
var run := {}
var rng := RandomNumberGenerator.new()

func _init(use_save_: bool = true) -> void:
	use_save = use_save_
	d = Loader.load_all()
	cfg = d["cfg"]
	_default_meta()
	if use_save:
		var s := Store.load_data()
		if s.get("ver", 0) == SAVE_VERSION:
			for k in meta:
				if s.has(k):
					meta[k] = s[k]
	rng.randomize()

func _default_meta() -> void:
	meta = {"ver": SAVE_VERSION, "best": 0, "clears": 0, "runs": 0, "owned": [], "seen": [], "ghosts": [],
		"tutorial": false, "overlord": "overlord_pip"}

func save() -> void:
	if use_save:
		Store.save(meta)

func wipe_save() -> void:
	_default_meta()
	save()

# ---------- 해금 ----------
func overlord_unlocked(id: String) -> bool:
	match id:
		"overlord_madam": return meta["owned"].size() >= int(cfg["unlock_madam_dex"])
		"overlord_grum": return meta["clears"] >= int(cfg["unlock_grum_clears"])
	return true

func starter_pool() -> Array:
	var pool: Array = []
	for id in cfg["starter_default"]:
		pool.append(id)
	for id in meta["owned"]:
		if not pool.has(id):
			pool.append(id)
	return pool

func roll_starters() -> Array:
	var pool := starter_pool()
	var out: Array = []
	while out.size() < 3 and not pool.is_empty():
		var i := rng.randi() % pool.size()
		out.append(pool[i])
		pool.remove_at(i)
	return out

func _own(id: String) -> void:
	if not meta["owned"].has(id):
		meta["owned"].append(id)

func _see(id: String) -> void:
	if not meta["seen"].has(id):
		meta["seen"].append(id)

# ---------- 런 ----------
func _uid() -> int:
	run["uid"] += 1
	return run["uid"]

func overlord_passive() -> String:
	return d["overlords"][run["overlord"]]["passive"]

func new_run(overlord: String, starter: Dictionary) -> void:
	var els: Array = cfg["elements"].keys()
	for i in range(els.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var t: Variant = els[i]
		els[i] = els[j]
		els[j] = t
	var rooms: Array = []
	for r in int(cfg["rooms"]):
		var slots: Array = []
		for s in int(cfg["base_slots"]):
			slots.append(null)
		rooms.append({"el": els[r % els.size()], "slots": slots, "trap": ""})
	var bench: Array = []
	for i in int(cfg["bench"]):
		bench.append(null)
	var inv: Array = []
	for i in int(cfg["inventory"]):
		inv.append("")
	run = {"overlord": overlord, "wave": 1, "core": float(cfg["core_hp"]), "mana": int(cfg["start_mana"]), "rooms": rooms,
		"bench": bench, "inv": inv, "loot": [], "uid": 0, "over": false, "cleared": false, "result": {}}
	var inst: Dictionary
	if starter["kind"] == "ghost":
		var g: Dictionary = meta["ghosts"][starter["idx"]]
		inst = Rules.new_inst(g["id"], _uid())
		inst["ghost"] = true
		inst["glvl"] = g["lvl"]
		inst["hb"] = g["hb"]
		inst["ab"] = g["ab"]
		g["lvl"] += 1
	else:
		inst = Rules.new_inst(starter["id"], _uid())
	_own(inst["id"])
	run["rooms"][0]["slots"][0] = inst
	meta["runs"] += 1
	meta["overlord"] = overlord
	save()

# ---------- 위치 ----------
func loc_room(r: int, s: int) -> Dictionary:
	return {"k": "room", "r": r, "s": s}

func loc_bench(s: int) -> Dictionary:
	return {"k": "bench", "s": s}

func loc_valid(loc: Dictionary) -> bool:
	if loc["k"] == "bench":
		return loc["s"] >= 0 and loc["s"] < run["bench"].size()
	return loc["r"] >= 0 and loc["r"] < run["rooms"].size() and loc["s"] >= 0 and loc["s"] < run["rooms"][loc["r"]]["slots"].size()

func get_mon(loc: Dictionary) -> Variant:
	if not loc_valid(loc):
		return null
	return run["bench"][loc["s"]] if loc["k"] == "bench" else run["rooms"][loc["r"]]["slots"][loc["s"]]

func set_mon(loc: Dictionary, v: Variant) -> void:
	if loc["k"] == "bench":
		run["bench"][loc["s"]] = v
	else:
		run["rooms"][loc["r"]]["slots"][loc["s"]] = v

func add_monster(inst: Dictionary) -> bool:
	for r in run["rooms"].size():
		for s in run["rooms"][r]["slots"].size():
			if run["rooms"][r]["slots"][s] == null:
				run["rooms"][r]["slots"][s] = inst
				return true
	for s in run["bench"].size():
		if run["bench"][s] == null:
			run["bench"][s] = inst
			return true
	return false

func free_spot() -> bool:
	for room in run["rooms"]:
		if room["slots"].has(null):
			return true
	return run["bench"].has(null)

func inv_add(id: String) -> bool:
	for i in run["inv"].size():
		if run["inv"][i] == "":
			run["inv"][i] = id
			return true
	return false

func move(a: Dictionary, b: Dictionary) -> bool:
	if not loc_valid(a) or not loc_valid(b) or get_mon(a) == null:
		return false
	var t: Variant = get_mon(b)
	set_mon(b, get_mon(a))
	set_mon(a, t)
	return true

func sell(loc: Dictionary) -> int:
	var m: Variant = get_mon(loc)
	if m == null:
		return 0
	if m["gear"] != "":
		inv_add(m["gear"])
	set_mon(loc, null)
	run["mana"] += int(cfg["sell_mana"])
	return int(cfg["sell_mana"])

func equip(inv_i: int, loc: Dictionary) -> String:
	var id: String = run["inv"][inv_i]
	var m: Variant = get_mon(loc)
	if id == "" or m == null or not d["gear"].has(id):
		return "장비는 몬스터에게 끌어서 주세요"
	var old: String = m["gear"]
	m["gear"] = id
	run["inv"][inv_i] = old
	return ""

func set_trap(inv_i: int, r: int) -> String:
	var id: String = run["inv"][inv_i]
	if id == "" or not d["traps"].has(id):
		return "함정은 방에 설치해요"
	var old: String = run["rooms"][r]["trap"]
	run["rooms"][r]["trap"] = id
	run["inv"][inv_i] = old
	return ""

func remove_trap(r: int) -> void:
	var t: String = run["rooms"][r]["trap"]
	if t != "" and inv_add(t):
		run["rooms"][r]["trap"] = ""

func unequip(loc: Dictionary) -> bool:
	var m: Variant = get_mon(loc)
	if m == null or m["gear"] == "":
		return false
	if inv_add(m["gear"]):
		m["gear"] = ""
		return true
	return false

func slot_cost(r: int) -> int:
	var have: int = run["rooms"][r]["slots"].size()
	if have >= int(cfg["max_slots"]):
		return -1
	return int(cfg["slot_cost"][have - int(cfg["base_slots"])])

func expand_slot(r: int) -> String:
	var c := slot_cost(r)
	if c < 0:
		return "더 늘릴 수 없어요"
	if run["mana"] < c:
		return "마석이 부족해요"
	run["mana"] -= c
	run["rooms"][r]["slots"].append(null)
	return ""

func change_element(r: int) -> String:
	var c := int(cfg["element_cost"])
	if run["mana"] < c:
		return "마석이 부족해요"
	var els: Array = cfg["elements"].keys()
	var i := els.find(run["rooms"][r]["el"])
	run["mana"] -= c
	run["rooms"][r]["el"] = els[(i + 1) % els.size()]
	return ""

func can_devour(pred: Dictionary, prey: Dictionary) -> bool:
	if pred["k"] != "room" or prey["k"] != "room" or pred["r"] != prey["r"] or absi(pred["s"] - prey["s"]) != 1:
		return false
	var a: Variant = get_mon(pred)
	var b: Variant = get_mon(prey)
	if a == null or b == null:
		return false
	return d["monsters"][a["id"]]["trait"] == "devour" and d["monsters"][b["id"]]["prey"]

func devour(pred: Dictionary, prey: Dictionary) -> String:
	if not can_devour(pred, prey):
		return "삼킬 수 없어요"
	var a: Dictionary = get_mon(pred)
	var b: Dictionary = get_mon(prey)
	var gain: float = cfg["devour_gain"] * (1.5 if overlord_passive() == "devour" else 1.0)
	var bd: Dictionary = d["monsters"][b["id"]]
	a["hb"] += (bd["hp"] + b["hb"]) * gain
	a["ab"] += (bd["atk"] + b["ab"]) * gain
	if b["gear"] != "":
		inv_add(b["gear"])
	set_mon(prey, null)
	return "%s이(가) %s을(를) 삼켰다!" % [d["monsters"][a["id"]]["name"], bd["name"]]

# ---------- 습격 ----------
func trap_mult() -> float:
	return 1.5 if overlord_passive() == "trap_mana" else 1.0

func has_monsters() -> bool:
	for r in run["rooms"]:
		for m in Rules.monsters_in(r):
			return true
	return false

func start_battle() -> Sim:
	var s := Sim.new()
	s.setup(d, run, run["wave"], trap_mult())
	for e in d["waves"][run["wave"] - 1]:
		_see(e[0])
	return s

func finish_battle(sim: Sim) -> Dictionary:
	# 인스턴스에 전투 결과 반영(처치 수, 누적 피해). 성장은 sim 에서 이미 반영됨.
	for room in sim.rooms:
		for m in room["mons"]:
			m["inst"]["kills"] += m["kills"]
	var killed: Array = []
	for h in sim.heroes:
		if not h["alive"]:
			killed.append(h["id"])
	var boss := Rules.is_boss_wave(run["wave"], d)
	var res := {"leaked": sim.leaked, "core_dmg": int(sim.core_damage), "killed": killed, "boss": boss, "survivors": sim.alive_heroes().size()}
	run["core"] -= sim.core_damage
	if run["core"] <= 0:
		run["core"] = 0
		run["over"] = true
		_end_run(false)
		res["over"] = true
		run["result"] = res
		return res
	run["core"] = minf(float(cfg["core_hp"]), run["core"] + cfg["core_heal_per_wave"] + (cfg["core_heal_boss"] if boss else 0))
	meta["best"] = maxi(meta["best"], run["wave"])
	if run["wave"] >= int(cfg["final_wave"]):
		run["cleared"] = true
		_end_run(true)
		res["cleared"] = true
	else:
		var sources: Array = killed.duplicate()
		if killed.size() < 2:
			# 거의 못 잡았어도 도망친 용사가 흘린 짐에서 전리품이 나온다 (악순환 방지)
			for h in sim.alive_heroes():
				if not sources.has(h["id"]) and not d["heroes"][h["id"]].get("boss", false):
					sources.append(h["id"])
		run["loot"] = roll_loot(sources, run["wave"])
		run["picks"] = int(cfg["loot_picks"])
		run["wave"] += 1
	save()
	run["result"] = res
	return res

func top_monsters(n: int) -> Array:
	var all: Array = []
	for room in run["rooms"]:
		all.append_array(Rules.monsters_in(room))
	for m in run["bench"]:
		if m != null:
			all.append(m)
	all.sort_custom(func(a, b): return a["dealt"] > b["dealt"])
	return all.slice(0, n)

func _end_run(won: bool) -> void:
	if won:
		meta["clears"] += 1
		meta["best"] = int(cfg["final_wave"])
	else:
		meta["best"] = maxi(meta["best"], run["wave"] - 1)
		for m in top_monsters(2):
			_save_ghost(m)
	save()

func _save_ghost(m: Dictionary) -> void:
	for g in meta["ghosts"]:
		if g["id"] == m["id"]:
			g["hb"] = maxf(g["hb"], m["hb"] * 0.5)
			g["ab"] = maxf(g["ab"], m["ab"] * 0.5)
			return
	meta["ghosts"].append({"id": m["id"], "hb": m["hb"] * 0.5, "ab": m["ab"] * 0.5, "lvl": 0})
	while meta["ghosts"].size() > int(cfg["ghost_cap"]):
		meta["ghosts"].remove_at(0)

# ---------- 약탈 ----------
func loot_count() -> int:
	var n: int = int(cfg["loot_choices"])
	if overlord_passive() == "early_loot" and run["wave"] <= 3:
		n += 1
	for room in run["rooms"]:
		for m in Rules.monsters_in(room):
			if d["monsters"][m["id"]]["trait"] == "loot":
				return n + 1
	return n

func _weighted(w: Dictionary) -> String:
	var total := 0.0
	for k in w:
		total += w[k]
	var x := rng.randf() * total
	for k in w:
		x -= w[k]
		if x <= 0:
			return k
	return w.keys()[0]

func _roll_egg(wave: int) -> String:
	var w := {}
	for id in d["monster_order"]:
		w[id] = 3.0 if d["monsters"][id]["tier"] == 1 else 1.0 + 0.25 * wave
	return _weighted(w)

func roll_loot(killed: Array, wave: int) -> Array:
	var opts: Array = []
	var madam: int = 1 if overlord_passive() == "trap_mana" else 0
	for id in killed:
		var hd: Dictionary = d["heroes"][id]
		if hd.get("boss", false):
			opts.append({"t": "gear", "id": hd["boss_gear"], "from": id})
	var guard := 0
	var want := loot_count()
	while opts.size() < want and guard < 60:
		guard += 1
		var opt := {}
		if killed.is_empty():
			opt = {"t": "mana", "n": int(cfg["mana_loot"]) + madam, "from": ""}
		else:
			var from: String = killed[rng.randi() % killed.size()]
			var hd2: Dictionary = d["heroes"][from]
			var w: Dictionary = {}
			for k in hd2["loot"]:
				if hd2["loot"][k] > 0 and not (k == "gear" and hd2["gear"].is_empty()):
					w[k] = hd2["loot"][k]
			match _weighted(w):
				"egg": opt = {"t": "egg", "id": _roll_egg(wave), "from": from}
				"gear": opt = {"t": "gear", "id": hd2["gear"][rng.randi() % hd2["gear"].size()], "from": from}
				"trap": opt = {"t": "trap", "id": d["traps"].keys()[rng.randi() % d["traps"].size()], "from": from}
				_: opt = {"t": "mana", "n": int(cfg["mana_loot"]) + madam, "from": from}
		var dup := false
		for o in opts:
			if o["t"] == opt["t"] and o.get("id", "") == opt.get("id", "") and o["t"] != "mana":
				dup = true
		if not dup:
			opts.append(opt)
	return opts

func take_loot(i: int) -> String:
	var o: Dictionary = run["loot"][i]
	var msg := ""
	match o["t"]:
		"egg":
			var inst := Rules.new_inst(o["id"], _uid())
			_own(o["id"])
			if add_monster(inst):
				msg = "%s이(가) 부화했다!" % d["monsters"][o["id"]]["name"]
			else:
				run["mana"] += 2
				msg = "자리가 없어 마석 +2로 바꿨어요"
		"gear", "trap":
			if inv_add(o["id"]):
				msg = "보관함에 넣었다"
			else:
				run["mana"] += 1
				msg = "보관함이 가득 차서 마석 +1"
		"mana":
			run["mana"] += o["n"]
			msg = "마석 +%d" % o["n"]
	run["loot"].remove_at(i)
	run["picks"] = run.get("picks", 1) - 1
	if run["picks"] <= 0 or run["loot"].is_empty():
		run["loot"] = []
		run["picks"] = 0
	save()
	return msg

func item_name(id: String) -> String:
	if d["gear"].has(id):
		return d["gear"][id]["name"]
	if d["traps"].has(id):
		return d["traps"][id]["name"]
	return id
