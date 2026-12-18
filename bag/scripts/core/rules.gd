extends RefCounted
# 몬스터 능력치 계산 등 순수 규칙. 방(room)은 {el, slots:[inst|null...], trap}.

static func new_inst(id: String, uid: int) -> Dictionary:
	return {"uid": uid, "id": id, "hb": 0.0, "ab": 0.0, "kills": 0, "dealt": 0.0, "gear": "", "ghost": false, "glvl": 0}

static func monsters_in(room: Dictionary) -> Array:
	var out: Array = []
	for m in room["slots"]:
		if m != null:
			out.append(m)
	return out

static func element_mult(mon_el: String, room_el: String, cfg: Dictionary) -> float:
	if mon_el == room_el:
		return cfg["element_same"]
	if cfg["elements"][mon_el]["opp"] == room_el:
		return cfg["element_opp"]
	return 1.0

static func has_partner(id: String, others: Array, sym: Array) -> bool:
	for pair in sym:
		var partner := ""
		if pair[0] == id:
			partner = pair[1]
		elif pair[1] == id:
			partner = pair[0]
		if partner != "":
			for o in others:
				if o["id"] == partner:
					return true
	return false

# 한 몬스터의 실제 전투 능력치 (방 속성, 무리, 공생, 장비, 유령 반영)
static func stats(inst: Dictionary, room: Dictionary, d: Dictionary) -> Dictionary:
	var cfg: Dictionary = d["cfg"]
	var md: Dictionary = d["monsters"][inst["id"]]
	var hp: float = md["hp"] + inst["hb"]
	var atk: float = md["atk"] + inst["ab"]
	var cd: float = md["cd"]
	var dtype: String = md["dtype"]
	var regen := 0.0
	if inst["gear"] != "":
		var g: Dictionary = d["gear"][inst["gear"]]
		hp += g.get("hp", 0)
		atk += g.get("atk", 0)
		cd *= g.get("cd_mult", 1.0)
		dtype = g.get("dtype", dtype)
		regen = g.get("regen", 0.0)
	var mh := element_mult(md["element"], room["el"], cfg)
	var ma := mh
	var mates := monsters_in(room)
	var others: Array = mates.filter(func(o): return o["uid"] != inst["uid"])
	if md["trait"] == "pack":
		var same := 0
		for o in others:
			if o["id"] == inst["id"]:
				same += 1
		var pk: float = minf(same * cfg["pack_per"], cfg["pack_max"])
		mh *= 1.0 + pk
		ma *= 1.0 + pk
	if has_partner(inst["id"], others, d["symbiosis"]):
		ma *= 1.0 + cfg["symbiosis"]
	if inst["ghost"]:
		var gm: float = minf(cfg["ghost_base"] + inst["glvl"] * cfg["ghost_level_gain"], cfg["ghost_max"])
		mh *= gm
		ma *= gm
	var mm: float = cfg.get("mon_mult", 1.0)
	return {"hp": round(hp * mh * mm), "atk": atk * ma * mm, "cd": cd, "dtype": dtype, "regen": regen}

static func hero_scale(wave: int, cfg: Dictionary) -> float:
	return 1.0 + cfg["wave_growth"] * (wave - 1)

static func is_boss_wave(wave: int, d: Dictionary) -> bool:
	for e in d["waves"][wave - 1]:
		if d["heroes"][e[0]].get("boss", false):
			return true
	return false

# 웨이브 힌트 문구
static func wave_hint(wave: int, d: Dictionary) -> String:
	var parts: Array = []
	var seen := {}
	for e in d["waves"][wave - 1]:
		seen[e[0]] = true
	if seen.has("hero_warrior") or seen.has("hero_knight"):
		parts.append("물리 저항 → 마법·마도서")
	if seen.has("hero_mage"):
		parts.append("마법사: 방 전체 공격")
	if seen.has("hero_rogue"):
		parts.append("도적: 함정 해제")
	if seen.has("hero_cleric") or seen.has("boss_hero_saint"):
		parts.append("회복: 빨리 처치")
	if seen.has("hero_archer"):
		parts.append("궁수: 약한 몬스터 저격")
	if is_boss_wave(wave, d):
		parts.append("보스 웨이브")
	return "  /  ".join(parts) if not parts.is_empty() else "무난한 상대예요"
