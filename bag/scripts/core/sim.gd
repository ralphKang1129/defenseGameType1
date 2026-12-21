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
const Rules := preload("res://scripts/core/rules.gd")
var mods: Dictionary = {}
var cycle := 1
# 지휘: 화면에서 직접 플레이할 때 쓰는 개입 (봇/건너뛰기는 manual=false 라 예전 방식 그대로)
var manual := false
var cmd := 0.0
var cmd_max := 100.0
var stat := {"cs": 0, "lord": 0, "stagger": 0, "cancel": 0, "guard": 0, "guard_abs": 0}

func setup(d_: Dictionary, run: Dictionary, wave: int, trap_mult_: float = 1.0) -> void:
	d = d_
	cfg = d["cfg"]
	trap_mult = trap_mult_
	mods = run.get("mods", {})
	cycle = int(run.get("cycle", 1))
	cmd_max = float(cfg.get("cmd_max", 100.0))
	cmd = minf(cmd_max, float(cfg.get("cmd_start", 40.0)) + float(mods.get("cmd_start_add", 0.0)))
	for r in run["rooms"].size():
		var room: Dictionary = run["rooms"][r]
		var units: Array = []
		for s in room["slots"].size():
			var inst: Variant = room["slots"][s]
			if inst == null:
				continue
			var st: Dictionary = Rules.stats(inst, room, d, mods)
			_uid += 1
			units.append({"uid": _uid, "inst": inst, "id": inst["id"], "room": r, "slot": s, "hp": st["hp"], "maxhp": st["hp"],
				"atk": st["atk"], "cd": st["cd"], "t": st["cd"] * (0.5 + 0.1 * s), "dtype": st["dtype"], "regen": st["regen"],
				"trait": d["monsters"][inst["id"]]["trait"], "el": d["monsters"][inst["id"]]["element"], "dealt": 0.0, "kills": 0, "alive": true,
				"revived": false, "ghost": inst["ghost"]})
			var u: Dictionary = units[units.size() - 1]
			u["lord_skill"] = d["overlords"][inst["id"]]["skill"] if inst.get("lord", false) else ""
			u["revive"] = cfg["ghost_revive_hp"] if inst["ghost"] else (cfg["phoenix_revive_hp"] if u["trait"] == "phoenix" else 0.0)
		rooms.append({"el": room["el"], "trap": room["trap"], "mons": units})
	var g := Rules.hero_scale(wave, cfg) * float(mods.get("hero_mult", 1.0))
	for e in Rules.wave_heroes(wave, cycle, d):
		var hd: Dictionary = d["heroes"][e[0]]
		for n in int(e[1]):
			_uid += 1
			var hp: float = round(hd["hp"] * g)
			heroes.append({"uid": _uid, "id": e[0], "skill": hd["skill"], "hp": hp, "maxhp": hp, "atk": hd["atk"] * g,
				"cd": hd["cd"], "t": hd["cd"] * (0.6 + 0.12 * n), "dtype": hd["dtype"], "phys_res": hd["phys_res"],
				"mag_res": hd["mag_res"], "alive": true, "poison_t": 0.0, "slow_t": 0.0, "skill_t": 2.0, "g": g,
				"killed_by": -1, "dealt": 0.0, "kills": 0, "el": hd["element"], "cs": Rules.hero_cs(e[0], cycle, d), "cs_t": 0.0, "cast": 0.0, "enraged": false})
			var hh: Dictionary = heroes[heroes.size() - 1]
			if not hh["cs"].is_empty() and hh["cs"].has("period"):
				hh["cs_t"] = hh["cs"]["period"] * (0.7 + 0.15 * n)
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
	if m.get("weak", 0.0) > 0.0:
		dmg *= m["weak_mult"]
	if m["trait"] == "rogue_bane" and h["skill"] == "disarm":
		dmg *= 1.5
	var mu := Rules.matchup(m["el"], h["el"], cfg)
	dmg *= mu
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
	events.append({"k": "hero_hit", "uid": h["uid"], "v": int(round(dmg)), "src": m["uid"], "mu": mu})
	if h["hp"] <= 0 and h["alive"]:
		_kill_hero(h, m)

func _hit_mon(h: Dictionary, m: Dictionary, mult: float) -> void:
	var mu := Rules.matchup(h["el"], m["el"], cfg)
	var dmg: float = h["atk"] * mult * _rally() * mu
	if h["skill"] == "rage":
		dmg *= 1.0 + (1.0 - h["hp"] / h["maxhp"]) * 0.8
	if m["trait"] == "magres" and h["dtype"] == "magic":
		dmg *= 0.5
	elif m["trait"] == "physres" and h["dtype"] == "phys":
		dmg *= 0.5
	dmg = maxf(1.0, dmg)
	var sh: float = m.get("shield", 0.0)
	if sh > 0.0:
		var ab := minf(sh, dmg)
		m["shield"] = sh - ab
		dmg -= ab
		stat["guard_abs"] += int(ab)
		events.append({"k": "guard_hit", "uid": m["uid"], "v": int(ab)})
		if dmg <= 0.0:
			return
	m["hp"] -= dmg
	h["dealt"] += dmg
	events.append({"k": "mon_hit", "uid": m["uid"], "v": int(round(dmg)), "src": h["uid"], "mu": mu})
	if m["hp"] <= 0 and m["alive"]:
		h["kills"] += 1
		_kill_mon(m)

func _enter_room() -> void:
	var room: Dictionary = rooms[cur]
	events.append({"k": "enter", "room": cur})
	for m in alive_mons(cur):
		if m["lord_skill"] != "" and not manual:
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
				h["slow_t"] = cfg["lord_roar_time"] * float(mods.get("lord_skill_mult", 1.0))
		"fog":
			for h in alive_heroes():
				h["poison_t"] = maxf(h["poison_t"], cfg["lord_fog_time"] * float(mods.get("lord_skill_mult", 1.0)))
		"mend":
			for o in alive_mons(cur):
				o["hp"] = minf(o["maxhp"], o["hp"] + o["maxhp"] * cfg["lord_mend"] * float(mods.get("lord_skill_mult", 1.0)))
	events.append({"k": "lord_skill", "room": cur, "name": name, "skill": m["lord_skill"]})

func _snare() -> float:
	var trap: String = rooms[cur]["trap"] if cur < rooms.size() else ""
	if trap != "" and d["traps"][trap]["kind"] == "snare":
		return 1.0 + (cfg["trap_snare"] - 1.0) * trap_mult
	return 1.0

func step(dt: float) -> void:
	if done:
		return
	time += dt
	cmd = minf(cmd_max, cmd + float(cfg.get("cmd_regen", 4.0)) * float(mods.get("cmd_regen_mult", 1.0)) * dt)
	for r in rooms:
		for m in r["mons"]:
			if m.get("lord_cd", 0.0) > 0.0:
				m["lord_cd"] -= dt
			if m.get("shield_t", 0.0) > 0.0:
				m["shield_t"] -= dt
				if m["shield_t"] <= 0.0:
					m["shield"] = 0.0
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
			core_damage = leak * cfg["leak_mult"] * float(mods.get("core_dmg_mult", 1.0))
			leaked = true
			events.append({"k": "core_hit", "v": int(core_damage)})
			done = true

func _fight(dt: float) -> void:
	var mons := alive_mons(cur)
	for m in mons:
		if m["regen"] > 0:
			m["hp"] = minf(m["maxhp"], m["hp"] + m["regen"] * dt)
		if m.get("weak", 0.0) > 0.0:
			m["weak"] -= dt
		if m.get("stun", 0.0) > 0.0:
			m["stun"] -= dt
			continue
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
		if not h["cs"].is_empty():
			_hero_cs(h, dt)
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

# ---------- 차수 스킬 (회귀한 용사들이 새로 쓰는 기술) ----------
# 준비 동작(windup) 동안 경고가 뜨고, 그 사이에 시전자를 처치하면 취소된다.
func _hero_cs(h: Dictionary, dt: float) -> void:
	var cs: Dictionary = h["cs"]
	if cs["kind"] == "enrage":
		if not h["enraged"] and h["hp"] < h["maxhp"] * 0.5:
			h["enraged"] = true
			h["atk"] *= 1.4
			h["cd"] *= 0.8
			h["hp"] = minf(h["maxhp"], h["hp"] + h["maxhp"] * 0.1)
			events.append({"k": "hero_cs", "uid": h["uid"], "name": cs["name"], "kind": cs["kind"]})
		return
	if h["cast"] > 0.0:
		h["cast"] -= dt
		if h["cast"] <= 0.0:
			_cs_effect(h, cs)
		return
	h["cs_t"] -= dt
	if h["cs_t"] <= 0.0:
		h["cs_t"] = cs["period"]
		h["cast"] = cs["windup"]
		events.append({"k": "hero_warn", "uid": h["uid"], "name": cs["name"]})

func _strongest(mons: Array) -> Dictionary:
	var best: Dictionary = mons[0]
	for m in mons:
		if m["atk"] > best["atk"]:
			best = m
	return best

func _cs_effect(h: Dictionary, cs: Dictionary) -> void:
	var living := alive_mons(cur)
	stat["cs"] += 1
	events.append({"k": "hero_cs", "uid": h["uid"], "name": cs["name"], "kind": cs["kind"]})
	match cs["kind"]:
		"heal_all":
			for o in alive_heroes():
				var amt: float = o["maxhp"] * cs["pct"]
				o["hp"] = minf(o["maxhp"], o["hp"] + amt)
				events.append({"k": "heal", "uid": o["uid"], "v": int(amt)})
			return
	if living.is_empty():
		return
	match cs["kind"]:
		"stun":
			var t: Dictionary = _strongest(living)
			t["stun"] = cs["dur"]
			events.append({"k": "mon_stun", "uid": t["uid"]})
		"aoe":
			for m in living:
				_hit_mon(h, m, cs["mult"])
		"assassinate":
			var low: Dictionary = living[0]
			for m in living:
				if m["hp"] / m["maxhp"] < low["hp"] / low["maxhp"]:
					low = m
			_hit_mon(h, low, cs["mult"])
		"snipe":
			_hit_mon(h, _strongest(living), cs["mult"])
		"weaken":
			for m in living:
				m["weak"] = cs["dur"]
				m["weak_mult"] = cs["mult"]


# ---------- 플레이어 개입 ----------
func lord_unit() -> Dictionary:
	if cur >= rooms.size():
		return {}
	for m in alive_mons(cur):
		if m["lord_skill"] != "":
			return m
	return {}

func lord_ready() -> bool:
	var m := lord_unit()
	return not m.is_empty() and m.get("lord_cd", 0.0) <= 0.0 and phase == "fight" and not done

func lord_cd_left() -> float:
	var m := lord_unit()
	return 0.0 if m.is_empty() else maxf(0.0, m.get("lord_cd", 0.0))

func do_lord() -> bool:
	if not lord_ready():
		return false
	var m := lord_unit()
	m["lord_cd"] = float(cfg.get("lord_cd", 12.0))
	stat["lord"] += 1
	_lord_skill(m)
	return true

# 용사 견제: 시전 중이면 기술을 끊고 (기세 일부 환급), 아니면 잠깐 행동을 늦춘다
func do_stagger(uid: int) -> bool:
	var cost := float(cfg.get("cmd_stagger_cost", 35.0))
	if cmd < cost or phase != "fight" or done:
		return false
	for h in heroes:
		if h["uid"] != uid or not h["alive"]:
			continue
		cmd -= cost
		stat["stagger"] += 1
		var cancelled := false
		if h["cast"] > 0.0:
			cancelled = true
			stat["cancel"] += 1
			h["cast"] = 0.0
			if not h["cs"].is_empty() and h["cs"].has("period"):
				h["cs_t"] = h["cs"]["period"]
			cmd = minf(cmd_max, cmd + float(cfg.get("cmd_refund", 20.0)))
		var delay := float(cfg.get("cmd_stagger_time", 1.6))
		h["t"] += delay
		h["skill_t"] += delay
		events.append({"k": "stagger", "uid": uid, "cancel": cancelled, "name": h["cs"].get("name", "") if not h["cs"].is_empty() else ""})
		return true
	return false

# 수하 보호막: 최대 체력 비율만큼 피해를 흡수 (잠시 동안)
func do_guard(uid: int) -> bool:
	var cost := float(cfg.get("cmd_guard_cost", 30.0))
	if cmd < cost or phase != "fight" or done:
		return false
	for m in alive_mons(cur):
		if m["uid"] != uid:
			continue
		cmd -= cost
		stat["guard"] += 1
		m["shield"] = m["maxhp"] * float(cfg.get("cmd_guard_pct", 0.4))
		m["shield_t"] = float(cfg.get("cmd_guard_time", 6.0))
		events.append({"k": "guard", "uid": uid})
		return true
	return false
