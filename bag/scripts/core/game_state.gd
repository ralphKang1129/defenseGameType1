extends RefCounted
# 런 상태, 던전 조작, 약탈, 유령, 도감, 저장. 화면과 분리되어 테스트 가능.

const Loader := preload("res://scripts/core/data_loader.gd")
const Rules := preload("res://scripts/core/rules.gd")
const Store := preload("res://scripts/core/save_store.gd")
const Sim := preload("res://scripts/core/sim.gd")
const SAVE_VERSION := 3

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
		if s.get("ver", 0) >= 1:  # v1 저장도 그대로 이어받는다 (새 항목은 기본값)
			for k in meta:
				if s.has(k):
					meta[k] = s[k]
	rng.randomize()

func _default_meta() -> void:
	meta = {"ver": SAVE_VERSION, "best": 0, "clears": 0, "runs": 0, "owned": [], "seen": [], "ghosts": [],
		"tutorial": false, "overlord": "overlord_pip", "recipes": [],
		"sound": true, "history": [], "stats": {}, "ach": [], "coach": [], "cycle": 1, "sel_cycle": 1, "regret": 0, "castle": {}, "relics": [], "relic_eq": "", "ending": false}

# ---------- 도전과제 ----------
var ach_pending: Array = []

func ach_value(key: String) -> int:
	match key:
		"best", "clears", "cycle":
			return int(meta[key])
		"ending":
			return 1 if meta["ending"] else 0
		"owned":
			return meta["owned"].size()
	return int(meta["stats"].get(key, 0))

func add_stat(key: String, n: int) -> void:
	meta["stats"][key] = int(meta["stats"].get(key, 0)) + n

# 새로 달성한 도전과제를 처리하고 보상(곳간의 미련)을 지급한다. 달성한 항목 이름 목록을 돌려준다.
func check_achievements() -> Array:
	var got: Array = []
	for a in d["achievements"]:
		if meta["ach"].has(a["id"]):
			continue
		if ach_value(a["key"]) >= int(a["goal"]):
			meta["ach"].append(a["id"])
			meta["regret"] = int(meta["regret"]) + int(a["reward"])
			got.append(a["name"])
	if not got.is_empty():
		ach_pending.append_array(got)
		save()
	return got

func save() -> void:
	if use_save:
		Store.save(meta)

func wipe_save() -> void:
	_default_meta()
	save()
	Store.clear_run()

# ---------- 이어하기 (진행 중인 판 저장) ----------
func save_run() -> void:
	if use_save and run.has("rooms") and not run.get("over", false) and not run.get("cleared", false):
		Store.save_run(run)

func saved_run() -> Dictionary:
	if not use_save:
		return {}
	var r := Store.load_run()
	# 필수 항목과 몬스터 id 가 유효한지 확인 (데이터가 바뀌어도 깨지지 않게)
	for k in ["overlord", "wave", "core", "mana", "rooms", "bench", "inv", "uid"]:
		if not r.has(k):
			return {}
	if not d["overlords"].has(r["overlord"]) or int(r["wave"]) > int(cfg["final_wave"]):
		return {}
	var all: Array = []
	for room in r["rooms"]:
		all.append_array(Rules.monsters_in(room))
	for m in r["bench"]:
		if m != null:
			all.append(m)
	for m in all:
		if not d["monsters"].has(m["id"]):
			return {}
	return r

func resume_run() -> bool:
	var r := saved_run()
	if r.is_empty():
		return false
	run = r
	return true

# ---------- 저장 코드 (기기 이동) ----------
# 진행 상황(meta)과 이어하기용 판(run)을 한 줄 문자열로 묶는다. 다른 기기에서 붙여 넣으면 이어서 할 수 있다.
const CODE_HEAD := "BAG1:"

func export_code() -> String:
	var payload := {"meta": meta, "run": var_to_str(run) if run.has("rooms") and not run.get("over", false) and not run.get("cleared", false) else ""}
	var raw := JSON.stringify(payload).to_utf8_buffer()
	var packed := raw.compress(FileAccess.COMPRESSION_DEFLATE)
	return CODE_HEAD + str(raw.size()) + ":" + Marshalls.raw_to_base64(packed)

# 성공하면 true. 형식이 틀리면 아무것도 바꾸지 않는다.
func import_code(code: String) -> bool:
	code = code.strip_edges().replace("\n", "").replace(" ", "")
	if not code.begins_with(CODE_HEAD):
		return false
	var parts := code.substr(CODE_HEAD.length()).split(":", false, 1)
	if parts.size() != 2 or not parts[0].is_valid_int():
		return false
	var packed := Marshalls.base64_to_raw(parts[1])
	if packed.is_empty():
		return false
	var raw := packed.decompress(int(parts[0]), FileAccess.COMPRESSION_DEFLATE)
	if raw.is_empty():
		return false
	var data: Variant = JSON.parse_string(raw.get_string_from_utf8())
	if not (data is Dictionary) or not (data.get("meta") is Dictionary) or int(data["meta"].get("ver", 0)) < 1:
		return false
	_default_meta()
	for k in meta:
		if data["meta"].has(k):
			meta[k] = data["meta"][k]
	save()
	run = {}
	if use_save:
		Store.clear_run()
	var rt: String = str(data.get("run", ""))
	if rt != "":
		var r: Variant = str_to_var(rt)
		if r is Dictionary and r.has("rooms"):
			run = r
			save_run()
	return true

func clear_run_save() -> void:
	if use_save:
		Store.clear_run()


# ---------- 회귀: 차수 / 곳간의 미련 / 마왕의 성 ----------
func currency_name() -> String:
	return d["cycle"]["currency"]

func sel_cycle() -> int:
	return clampi(int(meta["sel_cycle"]), 1, int(meta["cycle"]))

func change_cycle(delta: int) -> void:
	meta["sel_cycle"] = clampi(sel_cycle() + delta, 1, int(meta["cycle"]))
	save()

func castle_lv(id: String) -> int:
	return int(meta["castle"].get(id, 0))

func castle_def(id: String) -> Dictionary:
	for e in d["cycle"]["castle"]:
		if e["id"] == id:
			return e
	return {}

func castle_cost(id: String) -> int:
	var e := castle_def(id)
	var lv := castle_lv(id)
	return -1 if lv >= int(e["max"]) else int(e["cost"][lv])

func buy_castle(id: String) -> String:
	var c := castle_cost(id)
	if c < 0:
		return "이미 최대예요"
	if int(meta["regret"]) < c:
		return "%s이 부족해요" % currency_name()
	meta["regret"] = int(meta["regret"]) - c
	meta["castle"][id] = castle_lv(id) + 1
	save()
	return "%s 강화!" % castle_def(id)["name"]

func relic_def(id: String) -> Dictionary:
	for e in d["cycle"]["relics"]:
		if e["id"] == id:
			return e
	return {}

func buy_relic(id: String) -> String:
	var e := relic_def(id)
	if meta["relics"].has(id):
		return ""
	if int(meta["regret"]) < int(e["cost"]):
		return "%s이 부족해요" % currency_name()
	meta["regret"] = int(meta["regret"]) - int(e["cost"])
	meta["relics"].append(id)
	meta["relic_eq"] = id
	save()
	return "%s 획득! 장착했어요" % e["name"]

func equip_relic(id: String) -> void:
	meta["relic_eq"] = "" if meta["relic_eq"] == id else id
	save()

# 이번 판에 적용되는 보정 (저주 + 마왕의 성 + 유물). run["mods"] 에 저장된다.
func build_mods(cycle: int) -> Dictionary:
	var curses: Array = Rules.curses_for(cycle, d)
	var relic: String = meta["relic_eq"] if meta["relics"].has(meta["relic_eq"]) else ""
	var m := {"mon_mult": 1.0 + 0.04 * castle_lv("train"), "lord_mult": 1.0, "res_mult": 1.0, "curse_el": "", "curse_el_mult": 0.8,
		"hero_mult": Rules.cycle_hero_mult(cycle, d), "trap_mult": 1.0 + 0.1 * castle_lv("trap"), "core_dmg_mult": 1.0,
		"mana_wave": 0, "loot_extra": castle_lv("loot"), "heal_add": 2.0 * castle_lv("heal"), "heal_mult": 1.0, "mana_loot_minus": 0,
		"lord_skill_mult": 1.0 + 0.2 * castle_lv("lord_skill"), "start_mana": int(cfg["start_mana"]) + castle_lv("mana"),
		"core_max": float(cfg["core_hp"]) + 4.0 * castle_lv("core"), "lord_start": 1 + castle_lv("lord_start")}
	if curses.has("el"):
		var els: Array = cfg["elements"].keys()
		m["curse_el"] = els[rng.randi() % els.size()]
	if curses.has("mana"):
		m["start_mana"] = maxi(0, m["start_mana"] - 1)
		m["mana_loot_minus"] = 1
	if curses.has("trap"):
		m["trap_mult"] *= 0.7
	if curses.has("leak"):
		m["core_dmg_mult"] *= 1.25
	if curses.has("lord"):
		m["lord_mult"] *= 0.85
	if curses.has("heal"):
		m["heal_mult"] = 0.5
	match relic:
		"relic_key": m["loot_extra"] += 1
		"relic_crown": m["lord_mult"] *= 1.25
		"relic_wall": m["core_dmg_mult"] *= 0.8
		"relic_pouch": m["mana_wave"] = 1
		"relic_charm": m["res_mult"] = 1.5
	m["relic"] = relic
	m["curses"] = curses
	return m

func mods() -> Dictionary:
	return run.get("mods", {})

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
		# 시작 알로는 희귀 이하만 (상위 등급은 조합으로만 얻는다)
		if not pool.has(id) and Rules.rarity_idx(d["monsters"][id]["rarity"], cfg) <= 2:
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
		var lvs: Array = []
		for s in int(cfg["base_slots"]):
			slots.append(null)
			lvs.append(0)
		rooms.append({"el": els[r % els.size()], "slots": slots, "slot_lv": lvs, "trap": ""})
	var bench: Array = []
	for i in int(cfg["bench"]):
		bench.append(null)
	var inv: Array = []
	for i in int(cfg["inventory"]):
		inv.append("")
	var cyc := sel_cycle()
	var md := build_mods(cyc)
	run = {"overlord": overlord, "wave": 1, "core": md["core_max"], "mana": md["start_mana"], "rooms": rooms,
		"bench": bench, "inv": inv, "loot": [], "uid": 0, "over": false, "cleared": false, "result": {},
		"cycle": cyc, "mods": md, "reward": {}}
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
	# 마왕도 던전에서 함께 싸운다 (1방에 시작, 끌어서 다른 방/대기석으로 옮길 수 있다)
	var lord := Rules.new_inst(overlord, _uid())
	lord["lord"] = true
	lord["lv"] = int(md["lord_start"])
	run["rooms"][0]["slots"][1] = lord
	if md["relic"] == "relic_egg":
		run["bench"][0] = Rules.new_inst("mon_slime", _uid())
	elif md["relic"] == "relic_hammer":
		run["inv"][0] = "gear_sword+1"
	meta["runs"] += 1
	meta["overlord"] = overlord
	save()
	save_run()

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
	if m == null or m.get("lord", false):
		return 0
	_return_gear(m)
	set_mon(loc, null)
	run["mana"] += int(cfg["sell_mana"])
	return int(cfg["sell_mana"])

func _return_gear(m: Dictionary) -> void:
	for gid in Rules.gear_list(m):
		if not inv_add(gid):
			run["mana"] += 1
	for k in Rules.GEAR_SLOTS:
		m["gear"][k] = ""

func equip(inv_i: int, loc: Dictionary) -> String:
	var id: String = run["inv"][inv_i]
	var m: Variant = get_mon(loc)
	if id == "" or m == null or not d["gear"].has(Rules.gear_base(id)):
		return "장비는 몬스터에게 끌어서 주세요"
	var slot: String = d["gear"][Rules.gear_base(id)]["slot"]
	var old: String = m["gear"][slot]
	# 같은 장비(같은 강화)를 겹쳐 끼면 한 단계 강화된다
	if old == id and Rules.gear_plus(id) < int(cfg["gear_plus_max"]):
		m["gear"][slot] = Rules.gear_id(Rules.gear_base(id), Rules.gear_plus(id) + 1)
		run["inv"][inv_i] = ""
		return ""
	m["gear"][slot] = id
	run["inv"][inv_i] = old
	return ""

# 전리품 카드에 보여줄 "고르면 이어지는 조합/합성/강화" 안내. 없으면 ""
func loot_hint(o: Dictionary) -> String:
	match o["t"]:
		"egg":
			var id: String = o["id"]
			var same := 0
			var owned := {}
			for l in all_locs():
				var m: Variant = get_mon(l)
				if m == null or m["ghost"]:
					continue
				owned[m["id"]] = true
				if m["id"] == id and int(m["star"]) == 1:
					same += 1
			if same >= 2:
				return "★ 합성 가능!"
			for rc in d["recipes"]:
				var partner := ""
				if rc["a"] == id:
					partner = rc["b"]
				elif rc["b"] == id:
					partner = rc["a"]
				if partner != "" and owned.has(partner):
					return "조합 가능: " + d["monsters"][rc["to"]]["name"]
			if same == 1:
				return "같은 몬스터 1/3"
		"gear":
			var gid: String = o["id"]
			if Rules.gear_plus(gid) >= int(cfg["gear_plus_max"]):
				return ""
			for it in run["inv"]:
				if it == gid:
					return "+ 강화 가능!"
			for l in all_locs():
				var m2: Variant = get_mon(l)
				if m2 != null and m2["gear"].values().has(gid):
					return "+ 강화 가능!"
	return ""

# 보관함 안에서 같은 장비 둘을 합쳐 +1 강화
func merge_gear(i: int, j: int) -> String:
	var a: String = run["inv"][i]
	var b: String = run["inv"][j]
	if i == j or a == "" or a != b or not d["gear"].has(Rules.gear_base(a)):
		return "같은 장비끼리만 합칠 수 있어요"
	if Rules.gear_plus(a) >= int(cfg["gear_plus_max"]):
		return "이미 최대 강화예요"
	run["inv"][j] = Rules.gear_id(Rules.gear_base(a), Rules.gear_plus(a) + 1)
	run["inv"][i] = ""
	return "%s 강화!" % item_name(run["inv"][j])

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

func unequip(loc: Dictionary, slot: String) -> bool:
	var m: Variant = get_mon(loc)
	if m == null or m["gear"][slot] == "":
		return false
	if inv_add(m["gear"][slot]):
		m["gear"][slot] = ""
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
	run["rooms"][r]["slot_lv"].append(0)
	return ""

# ---------- 칸 강화 ----------
func slot_up_cost(r: int, s: int) -> int:
	var lv: int = run["rooms"][r]["slot_lv"][s]
	if lv >= int(cfg["slot_lv_max"]):
		return -1
	return int(cfg["slot_up_cost"][lv])

func upgrade_slot(r: int, s: int) -> String:
	var c := slot_up_cost(r, s)
	if c < 0:
		return "이미 최대 강화예요"
	if run["mana"] < c:
		return "마석이 부족해요"
	run["mana"] -= c
	run["rooms"][r]["slot_lv"][s] += 1
	return "%d방 %d번 칸 강화 Lv%d" % [r + 1, s + 1, run["rooms"][r]["slot_lv"][s]]

# ---------- 합치기 (★업 / 조합) ----------
func all_locs() -> Array:
	var out: Array = []
	for r in run["rooms"].size():
		for s in run["rooms"][r]["slots"].size():
			out.append(loc_room(r, s))
	for i in run["bench"].size():
		out.append(loc_bench(i))
	return out

func _same_loc(a: Dictionary, b: Dictionary) -> bool:
	return a["k"] == b["k"] and a["s"] == b["s"] and a.get("r", -1) == b.get("r", -1)

# 같은 종, 같은 ★의 다른 몬스터 위치 (대기석 우선)
func star_partners(loc: Dictionary) -> Array:
	var m: Variant = get_mon(loc)
	if m == null or m["ghost"] or m.get("lord", false) or m["star"] >= int(cfg["star_max"]):
		return []
	var bench: Array = []
	var rooms_: Array = []
	for l in all_locs():
		var o: Variant = get_mon(l)
		if o == null or _same_loc(l, loc) or o["ghost"] or o["id"] != m["id"] or o["star"] != m["star"]:
			continue
		if l["k"] == "bench":
			bench.append(l)
		else:
			rooms_.append(l)
	return (bench + rooms_).slice(0, 2)

func can_star_merge(loc: Dictionary) -> bool:
	return star_partners(loc).size() >= 2

func star_merge(loc: Dictionary) -> String:
	var ps := star_partners(loc)
	if ps.size() < 2:
		return "같은 몬스터가 3마리 필요해요"
	var m: Dictionary = get_mon(loc)
	var hb: float = m["hb"]
	var ab: float = m["ab"]
	for l in ps:
		var o: Dictionary = get_mon(l)
		hb += o["hb"]
		ab += o["ab"]
		m["kills"] += o["kills"]
		m["dealt"] += o["dealt"]
		_return_gear(o)
		set_mon(l, null)
	m["hb"] = hb * cfg["merge_inherit"]
	m["ab"] = ab * cfg["merge_inherit"]
	m["star"] += 1
	return "%s ★%d 으로 강해졌다!" % [d["monsters"][m["id"]]["name"], m["star"]]

# 이 몬스터가 재료인 조합 중, 짝이 있는 것들 [{to, partner}]
func recipe_options(loc: Dictionary) -> Array:
	var m: Variant = get_mon(loc)
	var out: Array = []
	if m == null or m["ghost"]:
		return out
	for rc in d["recipes"]:
		var partner_id := ""
		if rc["a"] == m["id"]:
			partner_id = rc["b"]
		elif rc["b"] == m["id"]:
			partner_id = rc["a"]
		if partner_id == "":
			continue
		for l in all_locs():
			var o: Variant = get_mon(l)
			if o != null and not _same_loc(l, loc) and not o["ghost"] and o["id"] == partner_id:
				out.append({"to": rc["to"], "partner": l})
				break
	return out

func combine(loc: Dictionary, opt: Dictionary) -> String:
	var m: Variant = get_mon(loc)
	var o: Variant = get_mon(opt["partner"])
	if m == null or o == null:
		return "조합할 수 없어요"
	var inst := Rules.new_inst(opt["to"], _uid())
	inst["hb"] = (m["hb"] + o["hb"]) * cfg["combine_inherit"]
	inst["ab"] = (m["ab"] + o["ab"]) * cfg["combine_inherit"]
	inst["kills"] = m["kills"] + o["kills"]
	inst["dealt"] = m["dealt"] + o["dealt"]
	var n1: String = d["monsters"][m["id"]]["name"]
	var n2: String = d["monsters"][o["id"]]["name"]
	_return_gear(m)
	_return_gear(o)
	set_mon(opt["partner"], null)
	set_mon(loc, inst)
	_own(opt["to"])
	if not meta["recipes"].has(opt["to"]):
		meta["recipes"].append(opt["to"])
	save()
	return "%s + %s → %s 조합 성공!" % [n1, n2, d["monsters"][opt["to"]]["name"]]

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
	return d["monsters"][a["id"]]["trait"] == "devour" and d["monsters"][b["id"]].get("prey", false)

func devour(pred: Dictionary, prey: Dictionary) -> String:
	if not can_devour(pred, prey):
		return "삼킬 수 없어요"
	var a: Dictionary = get_mon(pred)
	var b: Dictionary = get_mon(prey)
	var gain: float = cfg["devour_gain"] * (1.5 if overlord_passive() == "devour" else 1.0)
	var bd: Dictionary = d["monsters"][b["id"]]
	a["hb"] += (bd["hp"] + b["hb"]) * gain
	a["ab"] += (bd["atk"] + b["ab"]) * gain
	_return_gear(b)
	set_mon(prey, null)
	return "%s이(가) %s을(를) 삼켰다!" % [d["monsters"][a["id"]]["name"], bd["name"]]

# ---------- 습격 ----------
func trap_mult() -> float:
	return (1.5 if overlord_passive() == "trap_mana" else 1.0) * float(mods().get("trap_mult", 1.0))

func has_monsters() -> bool:
	for r in run["rooms"]:
		for m in Rules.monsters_in(r):
			if not m.get("lord", false):
				return true
	return false

# ---------- 마왕 ----------
func find_lord() -> Dictionary:
	for l in all_locs():
		var m: Variant = get_mon(l)
		if m != null and m.get("lord", false):
			return l
	return {}

func lord_inst() -> Variant:
	var l := find_lord()
	return get_mon(l) if not l.is_empty() else null

func lord_up_cost() -> int:
	var m: Variant = lord_inst()
	if m == null or m["lv"] >= int(cfg["lord_lv_max"]):
		return -1
	return int(cfg["lord_up_cost"][m["lv"] - 1])

func upgrade_lord() -> String:
	var c := lord_up_cost()
	if c < 0:
		return "마왕은 이미 최고 레벨이에요"
	if run["mana"] < c:
		return "마석이 부족해요"
	run["mana"] -= c
	var m: Dictionary = lord_inst()
	m["lv"] += 1
	return "마왕 Lv%d! 체력·공격이 올랐다" % m["lv"]

func start_battle() -> Sim:
	var s := Sim.new()
	s.setup(d, run, run["wave"], trap_mult())
	for e in Rules.wave_heroes(run["wave"], int(run.get("cycle", 1)), d):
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
	add_stat("heroes_killed", killed.size())
	add_stat("cancel", int(sim.stat["cancel"]))
	add_stat("lord", int(sim.stat["lord"]))
	add_stat("guard_abs", int(sim.stat["guard_abs"]))
	var boss := Rules.is_boss_wave(run["wave"], d, int(run.get("cycle", 1)))
	var res := {"leaked": sim.leaked, "core_dmg": int(sim.core_damage), "killed": killed, "boss": boss, "survivors": sim.alive_heroes().size()}
	# 마왕이 쓰러지면 곳간이 흔들린다
	var lord_fell := false
	for room in sim.rooms:
		for m in room["mons"]:
			if m["inst"].get("lord", false) and not m["alive"]:
				lord_fell = true
	res["lord_fell"] = lord_fell
	res["why"] = Rules.defeat_hints(sim, d)
	res["stat"] = sim.stat.duplicate()
	run["core"] -= sim.core_damage + (cfg["lord_death_core"] if lord_fell else 0.0)
	if run["core"] <= 0:
		run["core"] = 0
		run["over"] = true
		_end_run(false)
		res["over"] = true
		run["result"] = res
		return res
	var md: Dictionary = mods()
	var heal: float = (cfg["core_heal_per_wave"] + (cfg["core_heal_boss"] if boss else 0)) * float(md.get("heal_mult", 1.0)) + float(md.get("heal_add", 0.0))
	run["core"] = minf(float(md.get("core_max", cfg["core_hp"])), run["core"] + heal)
	run["mana"] += int(md.get("mana_wave", 0))
	meta["best"] = maxi(meta["best"], run["wave"])
	check_achievements()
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
	save_run()
	run["result"] = res
	return res

# 끝난 판 기록 (최근 10판)
func _log_history(cleared: bool) -> void:
	var h: Array = meta["history"]
	h.append({"ov": run["overlord"], "wave": int(run["wave"]), "clear": cleared, "cycle": int(meta["cycle"])})
	while h.size() > 10:
		h.pop_front()

func top_monsters(n: int) -> Array:
	var all: Array = []
	for room in run["rooms"]:
		all.append_array(Rules.monsters_in(room))
	for m in run["bench"]:
		if m != null:
			all.append(m)
	all = all.filter(func(m): return not m.get("lord", false))
	all.sort_custom(func(a, b): return a["dealt"] > b["dealt"])
	return all.slice(0, n)

func _end_run(won: bool) -> void:
	var cyc: int = int(run.get("cycle", 1))
	var gain := Rules.cycle_reward(won, cyc, int(run["wave"]) if not won else int(cfg["final_wave"]), d)
	var rw := {"regret": gain, "cycle": cyc, "cycle_up": false, "ending": false}
	_log_history(won)
	meta["regret"] = int(meta["regret"]) + gain
	if won:
		meta["clears"] += 1
		meta["best"] = int(cfg["final_wave"])
		if cyc >= int(meta["cycle"]):
			meta["cycle"] = cyc + 1
			meta["sel_cycle"] = cyc + 1
			rw["cycle_up"] = true
		if cyc >= int(d["cycle"]["ending_cycle"]) and not meta["ending"]:
			meta["ending"] = true
			rw["ending"] = true
	else:
		meta["best"] = maxi(meta["best"], run["wave"] - 1)
		for m in top_monsters(2):
			_save_ghost(m)
	run["reward"] = rw
	save()
	check_achievements()
	clear_run_save()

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
	var extra := 0
	for room in run["rooms"]:
		for m in Rules.monsters_in(room):
			var tr: String = d["monsters"][m["id"]]["trait"]
			if tr == "loot2":
				extra = maxi(extra, 2)
			elif tr == "loot":
				extra = maxi(extra, 1)
	return n + extra + int(mods().get("loot_extra", 0))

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
		match d["monsters"][id]["rarity"]:
			"normal": w[id] = 3.0
			"rare": w[id] = 1.0 + 0.25 * wave
			"unique":
				if wave >= 5:
					w[id] = 0.3 * (wave - 4)
	return _weighted(w)

# 장비는 등급이 높을수록 드물게 나온다
func _pick_gear(list: Array) -> String:
	var w := {}
	for gid in list:
		w[gid] = [1.0, 0.7, 0.45, 0.25, 0.12][mini(Rules.rarity_idx(d["gear"][gid]["rarity"], cfg), 4)]
	return _weighted(w)

func _mana_loot(madam: int) -> int:
	return maxi(1, int(cfg["mana_loot"]) + madam - int(mods().get("mana_loot_minus", 0)))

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
			opt = {"t": "mana", "n": _mana_loot(madam), "from": ""}
		else:
			var from: String = killed[rng.randi() % killed.size()]
			var hd2: Dictionary = d["heroes"][from]
			var w: Dictionary = {}
			for k in hd2["loot"]:
				if hd2["loot"][k] > 0 and not (k == "gear" and hd2["gear"].is_empty()):
					w[k] = hd2["loot"][k]
			match _weighted(w):
				"egg": opt = {"t": "egg", "id": _roll_egg(wave), "from": from}
				"gear": opt = {"t": "gear", "id": _pick_gear(hd2["gear"]), "from": from}
				"trap": opt = {"t": "trap", "id": d["traps"].keys()[rng.randi() % d["traps"].size()], "from": from}
				_: opt = {"t": "mana", "n": _mana_loot(madam), "from": from}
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
	var base := Rules.gear_base(id)
	if d["gear"].has(base):
		var pl := Rules.gear_plus(id)
		return d["gear"][base]["name"] + (" +%d" % pl if pl > 0 else "")
	if d["traps"].has(id):
		return d["traps"][id]["name"]
	return id
