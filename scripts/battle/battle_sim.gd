extends RefCounted
# 전투 시뮬레이션 (화면과 분리). step(dt)로 진행하고, 화면은 units/enemies/shots를 읽어서 그린다.

const Rules := preload("res://scripts/core/rules.gd")

var units: Array = []
var enemies: Array = []
var shots: Array = []
var queue: Array = []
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
var rng := RandomNumberGenerator.new()

# p: cfg, enemy_defs, unit_defs, slots, slot_pos, center, village_radius, bounds, wave, village_hp, atk_mult
func setup(p: Dictionary) -> void:
	center = p["center"]
	village_radius = p["village_radius"]
	bounds = p["bounds"]
	village_hp = float(p["village_hp"])
	village_max = village_hp
	rng.seed = 12345
	var enemy_defs: Dictionary = p["enemy_defs"]
	for e in p["wave"]["entries"]:
		var q: Dictionary = e.duplicate()
		q["def"] = enemy_defs[e["type"]]
		queue.append(q)
	total = queue.size()
	var cfg: Dictionary = p["cfg"]
	var slots: Array = p["slots"]
	var buffs := Rules.compute_buffs(slots, p["unit_defs"], cfg)
	for i in slots.size():
		var u: Variant = slots[i]
		if u == null:
			continue
		var d: Dictionary = p["unit_defs"][u["id"]]
		var b: Dictionary = buffs[i]
		var cd: float = float(d["cooldown"]) / float(b["aspd"])
		units.append({
			"slot": i, "def": d, "star": int(u["star"]), "pos": p["slot_pos"][i],
			"col": Color(cfg["elements"][d["element"]]["color"]),
			"dmg": float(d["damage"]) * Rules.star_mult(cfg, int(u["star"])) * float(b["dmg"]) * float(p["atk_mult"]),
			"range": float(d["range"]) * float(b["range"]),
			"cd": cd,
			"timer": rng.randf() * cd,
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
		if e["slow_t"] > 0.0:
			e["slow_t"] -= dt
		var sp: float = float(e["speed"]) * (1.0 - float(e["slow_amt"]) if e["slow_t"] > 0.0 else 1.0)
		var to_c: Vector2 = center - e["pos"]
		var dist := to_c.length()
		var move := sp * dt
		if dist - move <= village_radius + float(e["radius"]) * 0.5:
			village_hp -= float(e["dmg"])
			e["dead"] = true
		else:
			e["pos"] += to_c / dist * move
	for u in units:
		u["timer"] -= dt
		if u["timer"] <= 0.0:
			var t: Variant = _target(u)
			if t != null:
				_fire(u, t)
				u["timer"] += float(u["cd"])
			else:
				u["timer"] = 0.0
	enemies = enemies.filter(func(e): return not e["dead"])
	for s in shots:
		s["ttl"] -= dt
	shots = shots.filter(func(s): return s["ttl"] > 0.0)
	if village_hp <= 0.0:
		village_hp = 0.0
		finished = true
		won = false
	elif queue.is_empty() and enemies.is_empty():
		finished = true
		won = true

func _spawn(q: Dictionary) -> void:
	var d: Dictionary = q["def"]
	var pos := Rules.edge_point(center, bounds, float(q["angle"]), 30.0)
	pos += Vector2.from_angle(float(q["angle"]) + PI / 2) * rng.randf_range(-18.0, 18.0)
	enemies.append({"pos": pos, "hp": float(q["hp"]), "max": float(q["hp"]), "speed": float(q["speed"]),
		"radius": float(d["radius"]), "dmg": float(d["village_damage"]), "color": Color(d["color"]),
		"type": q["type"], "dead": false, "slow_t": 0.0, "slow_amt": 0.0})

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

func _hurt(e: Dictionary, amount: float) -> void:
	e["hp"] -= amount
	if e["hp"] <= 0.0 and not e["dead"]:
		e["dead"] = true
		kills += 1

func _fire(u: Dictionary, t: Dictionary) -> void:
	var d: Dictionary = u["def"]
	var col: Color = u["col"]
	_hurt(t, float(u["dmg"]))
	shots.append({"a": u["pos"], "b": t["pos"], "col": col, "ttl": 0.12, "ring": 0.0})
	if d.has("splash"):
		var r := float(d["splash"])
		for e in enemies:
			if e != t and not e["dead"] and e["pos"].distance_to(t["pos"]) <= r:
				_hurt(e, float(u["dmg"]) * 0.7)
		shots.append({"a": t["pos"], "b": t["pos"], "col": col, "ttl": 0.2, "ring": r})
	if d.has("slow"):
		var s: Dictionary = d["slow"]
		for e in enemies:
			if not e["dead"] and e["pos"].distance_to(t["pos"]) <= float(s["radius"]):
				e["slow_amt"] = maxf(float(e["slow_amt"]), float(s["amt"]))
				e["slow_t"] = float(s["dur"])
