extends RefCounted
# 몬스터 능력치 계산 등 순수 규칙. 방(room)은 {el, slots:[inst|null...], slot_lv:[...], trap}.

const GEAR_SLOTS := ["weapon", "armor", "acc"]
const GEAR_SLOT_NAME := {"weapon": "무기", "armor": "방어", "acc": "장신구"}

static func new_inst(id: String, uid: int) -> Dictionary:
	return {"uid": uid, "id": id, "star": 1, "hb": 0.0, "ab": 0.0, "kills": 0, "dealt": 0.0,
		"gear": {"weapon": "", "armor": "", "acc": ""}, "ghost": false, "glvl": 0}

# ---------- 장비 id ("gear_sword" 또는 강화된 "gear_sword+2") ----------
static func gear_base(id: String) -> String:
	return id.split("+")[0]

static func gear_plus(id: String) -> int:
	var p := id.split("+")
	return int(p[1]) if p.size() > 1 else 0

static func gear_id(base: String, plus: int) -> String:
	return base if plus <= 0 else "%s+%d" % [base, plus]

static func gear_list(inst: Dictionary) -> Array:
	var out: Array = []
	for k in GEAR_SLOTS:
		if inst["gear"][k] != "":
			out.append(inst["gear"][k])
	return out

# ---------- 등급 ----------
static func rarity_idx(rid: String, cfg: Dictionary) -> int:
	for i in cfg["rarities"].size():
		if cfg["rarities"][i]["id"] == rid:
			return i
	return 0

static func rarity_name(rid: String, cfg: Dictionary) -> String:
	return cfg["rarities"][rarity_idx(rid, cfg)]["name"]

static func rarity_color(rid: String, cfg: Dictionary) -> Color:
	return Color(cfg["rarities"][rarity_idx(rid, cfg)]["color"])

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

# 방 안에서 방 속성과 같은 속성인 몬스터 수 (속성 공명)
static func same_el_count(room: Dictionary, d: Dictionary) -> int:
	var n := 0
	for o in monsters_in(room):
		if d["monsters"][o["id"]]["element"] == room["el"]:
			n += 1
	return n

static func resonance_bonus(room: Dictionary, mon_el: String, d: Dictionary) -> float:
	if mon_el != room["el"]:
		return 0.0
	var n := same_el_count(room, d)
	var cfg: Dictionary = d["cfg"]
	return minf(maxi(0, n - 1) * cfg["resonance_per"], cfg["resonance_max"])

static func slot_level(room: Dictionary, inst: Dictionary) -> int:
	var lv: Array = room.get("slot_lv", [])
	for i in room["slots"].size():
		var o: Variant = room["slots"][i]
		if o != null and o["uid"] == inst["uid"]:
			return int(lv[i]) if i < lv.size() else 0
	return 0

# 장비 세트 보너스 배율 (몬스터가 낀 세트 조각 수 기준)
static func set_bonus(inst: Dictionary, d: Dictionary) -> float:
	var cnt := {}
	for gid in gear_list(inst):
		var sid: String = d["gear_set"].get(gear_base(gid), "")
		if sid != "":
			cnt[sid] = cnt.get(sid, 0) + 1
	var b := 0.0
	for sid in cnt:
		for k in d["cfg"]["set_bonus"]:
			if cnt[sid] >= int(k):
				b = maxf(b, d["cfg"]["set_bonus"][k])
	return b

# 한 몬스터의 실제 전투 능력치 (방 속성, 공명, 무리, 공생, 장비, ★, 칸 강화, 유령 반영)
static func stats(inst: Dictionary, room: Dictionary, d: Dictionary, mods: Dictionary = {}) -> Dictionary:
	var cfg: Dictionary = d["cfg"]
	var md: Dictionary = d["monsters"][inst["id"]]
	var sm: float = pow(cfg["star_mult"], int(inst.get("star", 1)) - 1)
	if inst.get("lord", false):
		sm = 1.0 + cfg["lord_lv_gain"] * (int(inst["lv"]) - 1)
	var hp: float = md["hp"] * sm + inst["hb"]
	var atk: float = md["atk"] * sm + inst["ab"]
	var cd: float = md["cd"]
	var dtype: String = md["dtype"]
	var regen := 0.0
	for gid in gear_list(inst):
		var g: Dictionary = d["gear"][gear_base(gid)]
		var pm: float = 1.0 + cfg["gear_plus_gain"] * gear_plus(gid)
		hp += g.get("hp", 0) * pm
		atk += g.get("atk", 0) * pm
		cd *= 1.0 - (1.0 - g.get("cd_mult", 1.0)) * pm
		dtype = g.get("dtype", dtype)
		regen += g.get("regen", 0.0) * pm
	var sb := set_bonus(inst, d)
	var mh := element_mult(md["element"], room["el"], cfg) * (1.0 + sb)
	var ma := mh
	var res := resonance_bonus(room, md["element"], d) * float(mods.get("res_mult", 1.0))
	mh *= 1.0 + res
	ma *= 1.0 + res
	var lvb: float = 1.0 + cfg["slot_up_gain"] * slot_level(room, inst)
	mh *= lvb
	ma *= lvb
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
	var mm: float = cfg.get("mon_mult", 1.0) * float(mods.get("mon_mult", 1.0))
	if inst.get("lord", false):
		mm *= float(mods.get("lord_mult", 1.0))
	if mods.get("curse_el", "") == md["element"]:
		mm *= float(mods.get("curse_el_mult", 0.8))
	return {"hp": round(hp * mh * mm), "atk": atk * ma * mm, "cd": cd, "dtype": dtype, "regen": regen}

static func hero_scale(wave: int, cfg: Dictionary) -> float:
	var sc: float = 1.0 + cfg["wave_growth"] * (wave - 1)
	var ease_: Array = cfg.get("wave_ease", [])
	if wave <= ease_.size():
		sc *= ease_[wave - 1]
	return sc

# 웨이브에 나오는 용사 [id, 수] 목록. 차수가 오르면 정예 용사가 추가된다.
static func wave_heroes(wave: int, cycle: int, d: Dictionary) -> Array:
	var out: Array = []
	for e in d["waves"][wave - 1]:
		out.append([e[0], int(e[1])])
	for ex in d["cycle"].get("extra_heroes", []):
		var hit := false
		for w in ex["waves"]:
			if int(w) == wave:
				hit = true
		if cycle >= int(ex["cycle"]) and hit:
			for a in ex["add"]:
				var found := false
				for o in out:
					if o[0] == a[0]:
						o[1] += int(a[1])
						found = true
				if not found:
					out.append([a[0], int(a[1])])
	return out

# 상성: 공격 속성이 방어 속성을 이기면 유리, 지면 불리
static func matchup(att: String, def: String, cfg: Dictionary) -> float:
	var b: Dictionary = cfg["beats"]
	if b.get(att, "") == def:
		return cfg["match_up"]
	if b.get(def, "") == att:
		return cfg["match_down"]
	return 1.0

# 해당 속성 용사를 이기는 수하 속성
static func counter_of(el: String, cfg: Dictionary) -> String:
	for k in cfg["beats"]:
		if cfg["beats"][k] == el:
			return k
	return ""

static func is_boss_wave(wave: int, d: Dictionary, cycle: int = 1) -> bool:
	for e in wave_heroes(wave, cycle, d):
		if d["heroes"][e[0]].get("boss", false):
			return true
	return false

# 웨이브 힌트 문구
static func wave_hint(wave: int, d: Dictionary, cycle: int = 1) -> String:
	var parts: Array = []
	var seen := {}
	for e in wave_heroes(wave, cycle, d):
		seen[e[0]] = true
	var cfg: Dictionary = d["cfg"]
	var els := {}
	for hid in seen:
		els[d["heroes"][hid]["element"]] = true
	var cn: Array = []
	for el in els:
		cn.append("%s(%s 용사)" % [cfg["elements"][counter_of(el, cfg)]["name"], cfg["elements"][el]["name"]])
	parts.append("상성 추천: " + ", ".join(cn))
	if seen.has("hero_warrior") or seen.has("hero_knight") or seen.has("hero_paladin"):
		parts.append("물리 저항 → 마법·마도서")
	if seen.has("hero_mage"):
		parts.append("마법사: 방 전체 공격")
	if seen.has("hero_rogue"):
		parts.append("도적: 함정 해제")
	if seen.has("hero_berserker"):
		parts.append("광전사: 다칠수록 강해짐")
	if seen.has("hero_assassin") or seen.has("hero_ranger"):
		parts.append("암살자·레인저: 약한 수하 저격")
	if seen.has("hero_archmage"):
		parts.append("대마법사: 방 전체 공격")
	if seen.has("hero_paladin"):
		parts.append("성기사: 물리·마법 모두 강함")
	if seen.has("hero_cleric") or seen.has("boss_hero_saint") or seen.has("hero_priest"):
		parts.append("회복: 빨리 처치")
	if seen.has("hero_archer"):
		parts.append("궁수: 약한 몬스터 저격")
	for hid in seen:
		var cs := hero_cs(hid, cycle, d)
		if not cs.is_empty():
			parts.append("주의 " + cs["hint"])
	if is_boss_wave(wave, d):
		parts.append("보스 웨이브")
	return "  /  ".join(parts) if not parts.is_empty() else "무난한 상대예요"

# ---------- 회귀(차수) ----------
# 차수 c 에서 걸리는 저주 id 목록 (2차부터 하나씩 쌓인다)
static func curses_for(cycle: int, d: Dictionary) -> Array:
	var all: Array = d["cycle"]["curses"]
	var n := mini(maxi(0, cycle - 1), all.size())
	return all.slice(0, n).map(func(c): return c["id"])

static func cycle_hero_mult(cycle: int, d: Dictionary) -> float:
	return 1.0 + float(d["cycle"]["hero_gain"]) * maxi(0, cycle - 1)

# 차수에서 해금된 용사 스킬 (없으면 빈 딕셔너리)
static func hero_cs(hero_id: String, cycle: int, d: Dictionary) -> Dictionary:
	var t: Dictionary = d["cycle"]["hero_skills"]
	if t.has(hero_id) and cycle >= int(t[hero_id]["cycle"]):
		return t[hero_id]
	return {}

static func cycle_reward(won: bool, cycle: int, wave: int, d: Dictionary) -> int:
	var r: Dictionary = d["cycle"]["reward"]
	if won:
		return int(r["clear_base"] + r["clear_cycle"] * (cycle - 1))
	return int(round(r["defeat_per_wave"] * wave * (1.0 + r["defeat_cycle_gain"] * (cycle - 1))))


# 패배 분석: 한 줄씩 "왜 졌는지" 알려준다
static func defeat_hints(sim, d: Dictionary) -> Array:
	var out: Array = []
	var cfg: Dictionary = d["cfg"]
	var top: Dictionary = {}
	for h in sim.heroes:
		if top.is_empty() or h["dealt"] > top["dealt"]:
			top = h
	if not top.is_empty() and top["dealt"] > 0.0:
		var hd: Dictionary = d["heroes"][top["id"]]
		out.append("가장 아팠던 용사: %s (피해 %d, 처치 %d)" % [hd["name"], int(top["dealt"]), int(top["kills"])])
	# 수하가 적은 방
	var weak_room := -1
	var weak_n := 99
	var most := 0
	for r in sim.rooms.size():
		var n: int = sim.rooms[r]["mons"].size()
		most = maxi(most, n)
		if n < weak_n:
			weak_n = n
			weak_room = r
	if weak_room >= 0 and weak_n < most and weak_n <= 2:
		out.append("%d방에는 수하가 %d마리뿐이라 쉽게 뚫렸어요" % [weak_room + 1, weak_n])
	# 상성: 용사 속성이 우리 수하에게 유리했는지
	var bad := 0
	var total := 0
	for h in sim.heroes:
		for room in sim.rooms:
			for m in room["mons"]:
				total += 1
				if matchup(h["el"], m["el"], cfg) > 1.0:
					bad += 1
	if total > 0 and float(bad) / float(total) >= 0.3:
		out.append("용사 속성이 우리 수하에게 유리한 편이었어요 (상성 확인!)")
	var st: Dictionary = sim.stat
	if st["cs"] >= 1 and st["cancel"] == 0:
		out.append("용사 기술이 %d번 터졌어요. 준비 중인 용사를 눌러 끊을 수 있어요" % st["cs"])
	if sim.manual and st["lord"] == 0:
		out.append("마왕 스킬을 한 번도 쓰지 않았어요")
	if out.size() > 3:
		out.resize(3)
	if out.is_empty():
		out.append("용사 파티가 너무 강했어요. 수하를 더 키워 보세요")
	return out
