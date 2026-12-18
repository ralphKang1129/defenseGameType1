extends RefCounted
# 습격 전투 시뮬레이션. 용사 파티가 방을 차례로 돌파한다. step(dt)를 반복 호출.

var d: Dictionary
var cfg: Dictionary
var rooms: Array = []        # 방별 {el, trap, mons:[unit]}
var heroes: Array = []
var cur := 0
var phase := "enter"
var move_t := 0.0
var time := 0.0
var done := false
var leaked := false
var core_damage := 0.0
var disarm_left := 0
var trap_mult := 1.0
var events: Array = []
var _uid := 0
var saint_revive := 0

func setup(d_: Dictionary, run: Dictionary, wave: int, trap_mult_: float = 1.0) -> void:
	d = d_
	cfg = d["cfg"]
	trap_mult = trap_mult_
	var Rules := preload("res://scripts/core/rules.gd")
	for r in run["rooms"].size():
		var room: Dictionary = run["rooms"][r]
		var units: Array = []
		for s in room["slots"].size():
			var inst: Variant = room["slots"][s]
			if inst == null:
				continue
			var st: Dictionary = Rules.stats(inst, room, d)
			_uid += 1
			units.append({"uid": _uid, "inst": inst, "id": inst["id"], "room": r, "slot": s, "hp": st["hp"], "maxhp": st["hp"],
				"atk": st["atk"], "cd": st["cd"], "t": st["cd"] * (0.5 + 0.1 * s), "dtype": st["dtype"], "regen": st["regen"],
				"trait": d["monsters"][inst["id"]]["trait"], "dealt": 0.0, "kills": 0, "alive": true,
				"revived": false, "ghost": inst["ghost"]})
			var u: Dictionary = units[units.size() - 1]
			u["lord_skill"] = d["overlords"][inst["id"]]["skill"] if inst.get("lord", false) else ""
			u["revive"] = cfg["ghost_revive_hp"] if inst["ghost"] else (cfg["phoenix_revive_hp"] if u["trait"] == "phoenix" else 0.0)
		rooms.append({"el": room["el"], "trap": room["trap"], "mons": units})
	var g := Rules.hero_scale(wave, cfg)
	for e in d["waves"][wave - 1]:
		var hd: Dictionary = d["heroes"][e[0]]
		for n in int(e[1]):
			_uid += 1
			var hp: float = round(hd["hp"] * g)
			heroes.append({"uid": _uid, "id": e[0], "skill": hd["skill"], "hp": hp, "maxhp": hp, "atk": hd["atk"] * g,
				"cd": hd["cd"], "t": hd["cd"] * (0.6 + 0.12 * n), "dtype": hd["dtype"], "phys_res": hd["phys_res"],
				"mag_res": hd["mag_res"], "alive": true, "poison_t": 0.0, "slow_t": 0.0, "skill_t": 2.0, "g": g,
				"killed_by": -1})
			if hd["skill"] == "disarm":
				disarm_left += 1
			if hd["skill"] == "saint":
				saint_revive = 1

func alive_heroes() -> Array:
	return heroes.filter(func(h): return h["alive"])

func alive_mons(r: int) -> Array:
	return rooms[r]["mons"].filter(func(m): return m["alive"])

func _rally() -> float:
	for h in heroes:
		if h["alive"] and h["skill"] == "rally":
			return 1.2
	return 1.0

func _kill_hero(h: Dictionary, killer: Variant) -> void:
	h["hp"] = 0
	h["alive"] = false
	h["killed_by"] = killer["uid"] if killer != null else -1
	events.append({"k": "hero_die", "uid": h["uid"], "room": cur})
	if killer != null:
		killer["kills"] += 1
		if killer["trait"] == "grow":
			killer["inst"]["ab"] += 1.0
	if saint_revive > 0 and h["skill"] != "saint":
		for s in heroes:
			if s["alive"] and s["skill"] == "saint":
				saint_revive -= 1
				h["alive"] = true
				h["hp"] = round(h["maxhp"] * 0.5)
				h["killed_by"] = -1
				events.append({"k": "revive_hero", "uid": h["uid"]})
				break

func _kill_mon(m: Dictionary) -> void:
	if m["revive"] > 0.0 and not m["revived"]:
		m["revived"] = true
		m["hp"] = round(m["maxhp"] * m["revive"])
		events.append({"k": "mon_revive", "uid": m["uid"]})
		return
	m["alive"] = false
	m["hp"] = 0
	events.append({"k": "mon_die", "uid": m["uid"]})

func _res(h: Dictionary, dtype: String) -> float:
	return h["phys_res"] if dtype == "phys" else h["mag_res"]

func _hit_hero(m: Dictionary, h: Dictionary, mult: float) -> void:
	var dmg: float = m["atk"] * mult
	if m["trait"] == "rogue_bane" and h["skill"] == "disarm":
		dmg *= 1.5
	dmg = maxf(1.0, dmg * (1.0 - _res(h, m["dtype"])))
	h["hp"] -= dmg
	m["dealt"] += dmg
	m["inst"]["dealt"] += dmg
	if m["trait"] == "chill":
		h["slow_t"] = cfg["slow_time"]
	elif m["trait"] == "burn":
		h["poison_t"] = maxf(h["poison_t"], cfg["burn_time"])
	elif m["trait"] == "lifesteal":
		m["hp"] = minf(m["maxhp"], m["hp"] + dmg * cfg["lifesteal"])
	events.append({"k": "hero_hit", "uid": h["uid"], "v": int(round(dmg)), "src": m["uid"]})
	if h["hp"] <= 0 and h["alive"]:
		_kill_hero(h, m)

func _hit_mon(h: Dictionary, m: Dictionary, mult: float) -> void:
	var dmg: float = h["atk"] * mult * _rally()
	if m["trait"] == "magres" and h["dtype"] == "magic":
		dmg *= 0.5
	elif m["trait"] == "physres" and h["dtype"] == "phys":
		dmg *= 0.5
	dmg = maxf(1.0, dmg)
	m["hp"] -= dmg
	events.append({"k": "mon_hit", "uid": m["uid"], "v": int(round(dmg)), "src": h["uid"]})
	if m["hp"] <= 0 and m["alive"]:
		_kill_mon(m)

func _enter_room() -> void:
	var room: Dictionary = rooms[cur]
	events.append({"k": "enter", "room": cur})
	for m in alive_mons(cur):
		if m["lord_skill"] != "":
			_lord_skill(m)
			m["lord_skill"] = ""
	var trap: String = room["trap"]
	if trap != "":
		if disarm_left > 0:
			disarm_left -= 1
			events.append({"k": "disarm", "room": cur})
		else:
			var kind: String = d["traps"][trap]["kind"]
			for h in alive_heroes():
				match kind:
					"spike":
						var v: float = cfg["trap_spike"] * trap_mult
						h["hp"] -= v
						events.append({"k": "hero_hit", "uid": h["uid"], "v": int(v), "src": -1})
						if h["hp"] <= 0 and h["alive"]:
							_kill_hero(h, null)
					"poison":
						h["poison_t"] = cfg["trap_poison_time"]
			events.append({"k": "trap", "room": cur, "kind": kind})
	phase = "fight"

func _lord_skill(m: Dictionary) -> void:
	var name: String = d["overlords"][m["id"]]["skill_name"]
	match m["lord_skill"]:
		"roar":
			for h in alive_heroes():
				h["slow_t"] = cfg["lord_roar_time"]
		"fog":
			for h in alive_heroes():
				h["poison_t"] = maxf(h["poison_t"], cfg["lord_fog_time"])
		"mend":
			for o in alive_mons(cur):
				o["hp"] = minf(o["maxhp"], o["hp"] + o["maxhp"] * cfg["lord_mend"])
	events.append({"k": "lord_skill", "room": cur, "name": name})

func _snare() -> float:
	var trap: String = rooms[cur]["trap"] if cur < rooms.size() else ""
	if trap != "" and d["traps"][trap]["kind"] == "snare":
		return 1.0 + (cfg["trap_snare"] - 1.0) * trap_mult
	return 1.0

func step(dt: float) -> void:
	if done:
		return
	time += dt
	for h in alive_heroes():
		if h["poison_t"] > 0:
			h["poison_t"] -= dt
			h["hp"] -= cfg["trap_poison_dps"] * trap_mult * dt
			if h["hp"] <= 0 and h["alive"]:
				_kill_hero(h, null)
		h["slow_t"] = maxf(0.0, h["slow_t"] - dt)
	if alive_heroes().is_empty():
		done = true
		return
	if time >= cfg["time_limit"]:
		phase = "core"
	match phase:
		"enter":
			_enter_room()
			if alive_heroes().is_empty():
				done = true
		"fight":
			_fight(dt)
		"move":
			move_t -= dt
			if move_t <= 0:
				cur += 1
				phase = "core" if cur >= rooms.size() else "enter"
		"core":
			var leak := 0.0
			for h in alive_heroes():
				leak += h["atk"] * _rally()
			core_damage = leak * cfg["leak_mult"]
			leaked = true
			events.append({"k": "core_hit", "v": int(core_damage)})
			done = true

func _fight(dt: float) -> void:
	var mons := alive_mons(cur)
	for m in mons:
		if m["regen"] > 0:
			m["hp"] = minf(m["maxhp"], m["hp"] + m["regen"] * dt)
		m["t"] -= dt
		if m["t"] > 0:
			continue
		var targets := alive_heroes()
		if targets.is_empty():
			break
		m["t"] += m["cd"]
		events.append({"k": "mon_atk", "uid": m["uid"]})
		if m["trait"] == "aoe":
			for h in targets:
				_hit_hero(m, h, 0.6)
		else:
			var tgt: Dictionary = targets[0]
			for h in targets:
				if h["skill"] == "taunt":
					tgt = h
					break
			_hit_hero(m, tgt, 1.0)
			if m["trait"] == "cleave":
				for h2 in targets:
					if h2 != tgt and h2["alive"]:
						_hit_hero(m, h2, cfg["cleave_second"])
						break
	var snare := _snare()
	for h in alive_heroes():
		var living := alive_mons(cur)
		if living.is_empty():
			break
		h["t"] -= dt
		if h["skill"] == "heal" or h["skill"] == "saint":
			h["skill_t"] -= dt
			var period := 2.0 if h["skill"] == "heal" else 3.0
			if h["skill_t"] <= 0:
				h["skill_t"] += period
				_heal(h)
		if h["t"] > 0:
			continue
		h["t"] += h["cd"] * snare * (cfg["slow_mult"] if h["slow_t"] > 0 else 1.0)
		events.append({"k": "hero_atk", "uid": h["uid"]})
		match h["skill"]:
			"aoe":
				for m in living:
					_hit_mon(h, m, 0.6)
			"snipe":
				var low: Dictionary = living[0]
				for m in living:
					if m["hp"] < low["hp"]:
						low = m
				_hit_mon(h, low, 1.0)
			_:
				_hit_mon(h, living[0], 1.0)
	if alive_mons(cur).is_empty() and not alive_heroes().is_empty():
		phase = "move"
		move_t = cfg["room_move_delay"]
	if alive_heroes().is_empty():
		done = true

func _heal(h: Dictionary) -> void:
	var amt: float = (10.0 if h["skill"] == "heal" else 8.0) * h["g"]
	if h["skill"] == "heal":
		var low: Dictionary = h
		for o in alive_heroes():
			if o["hp"] / o["maxhp"] < low["hp"] / low["maxhp"]:
				low = o
		low["hp"] = minf(low["maxhp"], low["hp"] + amt)
		events.append({"k": "heal", "uid": low["uid"], "v": int(amt)})
	else:
		for o in alive_heroes():
			o["hp"] = minf(o["maxhp"], o["hp"] + amt)
			events.append({"k": "heal", "uid": o["uid"], "v": int(amt)})
