extends RefCounted
# 전투 시뮬레이션 (화면과 분리). step(dt)로 진행하고, 화면은 units/enemies/shots/fx를 읽어서 그린다.

const Rules := preload("res://scripts/core/rules.gd")

var units: Array = []
var enemies: Array = []
var shots: Array = []
var fx: Array = []
var queue: Array = []
var pending: Array = []          # 전투 중 새로 생기는 적(분열 등). step 끝에 합친다.
var center := Vector2.ZERO
var village_radius := 70.0
var bounds := Rect2()
var village_hp := 0.0
var village_max := 0.0
var time := 0.0
var finished := false
var won := false
var kills := 0
var total := 0
var bonus_gold := 0.0
var events: Array = []           # 화면이 소리/연출에 쓰는 이벤트: "kill", "village_hit", "seal", "shield", "summon", "split"
var enemy_defs: Dictionary = {}
var boss_defs: Dictionary = {}
var rng := RandomNumberGenerator.new()
var _uid := 0

# p: cfg, enemy_defs, boss_defs, unit_defs, items, slots, slot_items, perm, slot_pos, center,
#    village_radius, bounds, wave, village_hp, atk_mult
func setup(p: Dictionary) -> void:
	center = p["center"]
	village_radius = p["village_radius"]
	bounds = p["bounds"]
	village_hp = float(p["village_hp"])
	village_max = village_hp
	rng.seed = 12345
	enemy_defs = p["enemy_defs"]
	boss_defs = p.get("boss_defs", {})
	for e in p["wave"]["entries"]:
		var q: Dictionary = e.duplicate()
		q["def"] = enemy_defs[e["type"]]
		queue.append(q)
	total = queue.size()
	var cfg: Dictionary = p["cfg"]
	var slots: Array = p["slots"]
	var items: Dictionary = p.get("items", {})
	var slot_items: Array = p.get("slot_items", [])
	var perm: Array = p.get("perm", [])
	var buffs := Rules.compute_buffs(slots, p["unit_defs"], cfg, slot_items, items)
	for i in slots.size():
		var u: Variant = slots[i]
		if u == null:
			continue
		var d: Dictionary = p["unit_defs"][u["id"]].duplicate(true)
		var uit := str(u.get("item", ""))
		if uit != "" and items.has(uit):
			var it: Dictionary = items[uit]
			if it.has("splash_add"):
				d["splash"] = float(d.get("splash", 0.0)) + float(it["splash_add"])
			if it.has("slow_add"):
				if d.has("slow"):
					d["slow"]["amt"] = float(d["slow"]["amt"]) + float(it["slow_add"])
				else:
					d["slow"] = {"amt": float(it["slow_add"]), "dur": 1.5, "radius": 30.0}
		var kg := 0.0
		if slot_items.size() > i and str(slot_items[i]) != "" and items.has(slot_items[i]):
			kg = float(items[slot_items[i]].get("kill_gold", 0.0))
		var b: Dictionary = buffs[i]
		var cd: float = float(d["cooldown"]) / float(b["aspd"])
		var pm := float(perm[i]) if perm.size() > i else 1.0
		units.append({
			"slot": i, "def": d, "star": int(u["star"]), "pos": p["slot_pos"][i],
			"col": Color(cfg["elements"][d["element"]]["color"]),
			"dmg": float(d["damage"]) * Rules.star_mult(cfg, int(u["star"])) * float(b["dmg"]) * float(p["atk_mult"]) * pm,
			"range": float(d["range"]) * float(b["range"]),
			"cd": cd, "timer": rng.randf() * cd,
			"kill_gold": kg, "sealed": 0.0, "flash": 0.0,
		})

func step(dt: float) -> void:
	if finished:
		return
	time += dt
	while queue.size() > 0 and float(queue[0]["t"]) <= time:
		_spawn(queue.pop_front())
	for e in enemies:
		if e["dead"]:
			continue
		e["hit"] = maxf(0.0, float(e["hit"]) - dt)
		e["shield_t"] = maxf(0.0, float(e["shield_t"]) - dt)
		if e["boss"] != null:
			_boss_tick(e, dt)
		if e["slow_t"] > 0.0:
			e["slow_t"] -= dt
		var sp: float = float(e["speed"]) * (1.0 - float(e["slow_amt"]) if e["slow_t"] > 0.0 else 1.0)
		var to_c: Vector2 = center - e["pos"]
		var dist := to_c.length()
		var move := sp * dt
		if dist - move <= village_radius + float(e["radius"]) * 0.5:
			village_hp -= float(e["dmg"])
			e["dead"] = true
			events.append("village_hit")
		else:
			e["pos"] += to_c / dist * move
	for u in units:
		u["flash"] = maxf(0.0, float(u["flash"]) - dt)
		if float(u["sealed"]) > 0.0:
			u["sealed"] -= dt
			continue
		u["timer"] -= dt
		if u["timer"] <= 0.0:
			var t: Variant = _target(u)
			if t != null:
				_fire(u, t)
				u["timer"] += float(u["cd"])
			else:
				u["timer"] = 0.0
	enemies = enemies.filter(func(e): return not e["dead"])
	enemies.append_array(pending)
	pending.clear()
	for s in shots:
		s["ttl"] -= dt
	shots = shots.filter(func(s): return s["ttl"] > 0.0)
	for f in fx:
		f["ttl"] -= dt
	fx = fx.filter(func(f): return f["ttl"] > 0.0)
	if village_hp <= 0.0:
		village_hp = 0.0
		finished = true
		won = false
	elif queue.is_empty() and enemies.is_empty():
		finished = true
		won = true

func _make_enemy(pos: Vector2, type: String, hp: float, speed: float) -> Dictionary:
	var d: Dictionary = enemy_defs[type]
	_uid += 1
	return {"uid": _uid, "pos": pos, "hp": hp, "max": hp, "speed": speed,
		"radius": float(d["radius"]), "dmg": float(d["village_damage"]), "color": Color(d["color"]),
		"type": type, "dead": false, "slow_t": 0.0, "slow_amt": 0.0, "hit": 0.0,
		"boss": null, "boss_id": "", "ab_t": 0.0, "shield_t": 0.0, "base_hp": hp, "base_speed": speed}

func _spawn(q: Dictionary) -> void:
	var pos := Rules.edge_point(center, bounds, float(q["angle"]), 30.0)
	pos += Vector2.from_angle(float(q["angle"]) + PI / 2) * rng.randf_range(-18.0, 18.0)
	var e := _make_enemy(pos, q["type"], float(q["hp"]), float(q["speed"]))
	e["base_hp"] = float(q.get("base_hp", q["hp"]))
	e["base_speed"] = float(q.get("base_speed", q["speed"]))
	if q.has("boss_id") and boss_defs.has(q["boss_id"]):
		var bd: Dictionary = boss_defs[q["boss_id"]]
		e["boss"] = bd
		e["boss_id"] = q["boss_id"]
		e["radius"] = float(bd["radius"])
		e["color"] = Color(bd["color"])
		e["hp"] = float(e["hp"]) * float(bd["hp_mult"])
		e["max"] = e["hp"]
		e["ab_t"] = float(bd["ability"].get("every", 0.0))
	enemies.append(e)

func _boss_tick(e: Dictionary, dt: float) -> void:
	var ab: Dictionary = e["boss"]["ability"]
	match ab["type"]:
		"shield":
			e["ab_t"] -= dt
			if e["ab_t"] <= 0.0:
				e["shield_t"] = float(ab["dur"])
				e["ab_t"] = float(ab["every"])
				events.append("shield")
		"summon":
			e["ab_t"] -= dt
			if e["ab_t"] <= 0.0:
				e["ab_t"] = float(ab["every"])
				for i in int(ab["count"]):
					var pos: Vector2 = e["pos"] + Vector2(rng.randf_range(-30, 30), rng.randf_range(-30, 30))
					var m := _make_enemy(pos, "normal", float(e["base_hp"]), float(e["base_speed"]))
					pending.append(m)
					total += 1
				events.append("summon")
		"seal":
			e["ab_t"] -= dt
			if e["ab_t"] <= 0.0:
				e["ab_t"] = float(ab["every"])
				var ready: Array = units.filter(func(u): return float(u["sealed"]) <= 0.0)
				ready.shuffle()
				for u in ready.slice(0, int(ab["count"])):
					u["sealed"] = float(ab["dur"])
				events.append("seal")
		"heal":
			var r := float(ab["radius"])
			for o in enemies:
				if o != e and not o["dead"] and o["pos"].distance_to(e["pos"]) <= r:
					o["hp"] = minf(float(o["max"]), float(o["hp"]) + float(o["max"]) * float(ab["rate"]) * dt)

func _target(u: Dictionary) -> Variant:
	var best: Variant = null
	var best_d := INF
	for e in enemies:
		if e["dead"]:
			continue
		if u["pos"].distance_to(e["pos"]) <= float(u["range"]):
			var dc: float = e["pos"].distance_squared_to(center)
			if dc < best_d:
				best_d = dc
				best = e
	return best

func _hurt(e: Dictionary, amount: float, by: Dictionary) -> void:
	if float(e["shield_t"]) > 0.0:
		amount *= 0.1
	e["hp"] -= amount
	e["hit"] = 0.08
	if e["hp"] <= 0.0 and not e["dead"]:
		e["dead"] = true
		kills += 1
		bonus_gold += float(by["kill_gold"])
		events.append("kill")
		fx.append({"pos": e["pos"], "col": e["color"], "ttl": 0.35, "max": 0.35, "r": float(e["radius"])})
		if e["boss"] != null and e["boss"]["ability"]["type"] == "split":
			for i in int(e["boss"]["ability"]["count"]):
				var pos: Vector2 = e["pos"] + Vector2.from_angle(TAU * i / 6.0) * 26.0
				pending.append(_make_enemy(pos, "swift", float(e["base_hp"]) * 0.8, float(e["base_speed"]) * 1.4))
				total += 1
			events.append("split")

func _fire(u: Dictionary, t: Dictionary) -> void:
	var d: Dictionary = u["def"]
	var col: Color = u["col"]
	u["flash"] = 0.18
	_hurt(t, float(u["dmg"]), u)
	shots.append({"a": u["pos"], "b": t["pos"], "col": col, "ttl": 0.12, "ring": 0.0})
	if d.has("splash"):
		var r := float(d["splash"])
		for e in enemies:
			if e != t and not e["dead"] and e["pos"].distance_to(t["pos"]) <= r:
				_hurt(e, float(u["dmg"]) * 0.7, u)
		shots.append({"a": t["pos"], "b": t["pos"], "col": col, "ttl": 0.2, "ring": r})
	if d.has("slow"):
		var s: Dictionary = d["slow"]
		for e in enemies:
			if not e["dead"] and e["pos"].distance_to(t["pos"]) <= float(s["radius"]):
				e["slow_amt"] = maxf(float(e["slow_amt"]), float(s["amt"]))
				e["slow_t"] = float(s["dur"])
