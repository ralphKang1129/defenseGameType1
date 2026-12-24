extends RefCounted
# 노드와 무관한 순수 규칙 로직 (합치기, 레시피, 시너지, 웨이브 생성). headless 테스트 가능.
# slots: 길이 12 배열. 비어있으면 null, 유닛이면 {"id": String, "star": int}

static func slot_angle(i: int, n: int) -> float:
	return -PI / 2 + TAU * float(i) / float(n)  # 0번 칸이 12시 방향, 시계방향

static func slot_positions(center: Vector2, radius: float, n: int) -> Array:
	var out: Array = []
	for i in n:
		out.append(center + Vector2.from_angle(slot_angle(i, n)) * radius)
	return out

# 중심에서 angle 방향으로 나갈 때 화면(bounds) 가장자리 + margin 지점
static func edge_point(center: Vector2, bounds: Rect2, angle: float, margin: float) -> Vector2:
	var dir := Vector2.from_angle(angle)
	var t := INF
	if absf(dir.x) > 0.0001:
		var tx: float = ((bounds.end.x if dir.x > 0 else bounds.position.x) - center.x) / dir.x
		t = minf(t, tx)
	if absf(dir.y) > 0.0001:
		var ty: float = ((bounds.end.y if dir.y > 0 else bounds.position.y) - center.y) / dir.y
		t = minf(t, ty)
	return center + dir * (t + margin)

static func star_mult(cfg: Dictionary, star: int) -> float:
	var arr: Array = cfg["star_mult"]
	return float(arr[clampi(star - 1, 0, arr.size() - 1)])

static func aura_scale(cfg: Dictionary, star: int) -> float:
	var arr: Array = cfg["aura_star_scale"]
	return float(arr[clampi(star - 1, 0, arr.size() - 1)])

# ── 레시피 ──
static func find_recipe(a_id: String, b_id: String, recipes: Array) -> String:
	for r in recipes:
		if (r["a"] == a_id and r["b"] == b_id) or (r["a"] == b_id and r["b"] == a_id):
			return r["result"]
	return ""

# ── 합치기: 같은 유닛, 같은 ★ 3개 → ★+1 (최대 ★3). prefer 칸이 있으면 그 칸을 남긴다.
static func merge_all(slots: Array, prefer: int = -1) -> Array:
	var events: Array = []
	var changed := true
	while changed:
		changed = false
		var groups := {}
		for i in slots.size():
			var u: Variant = slots[i]
			if u == null or int(u["star"]) >= 3:
				continue
			var key := "%s_%d" % [u["id"], int(u["star"])]
			if not groups.has(key):
				groups[key] = []
			groups[key].append(i)
		for key in groups:
			var idxs: Array = groups[key]
			if idxs.size() >= 3:
				var keep: int = prefer if idxs.has(prefer) else int(idxs[0])
				var removed := 0
				for idx in idxs:
					if idx != keep and removed < 2:
						if str(slots[idx].get("item", "")) != "":
							events.append({"freed": slots[idx]["item"]})  # 합쳐지며 사라지는 유닛의 장비는 돌려준다
						slots[idx] = null
						removed += 1
				slots[keep]["star"] = int(slots[keep]["star"]) + 1
				events.append({"id": slots[keep]["id"], "star": slots[keep]["star"], "slot": keep})
				prefer = keep
				changed = true
				break
	return events

# ── 버프 계산: 속성 시너지 + 인접 효과 ──
static func element_tier(count: int, thresholds: Array) -> int:
	var tier := 0
	for k in thresholds.size():
		if count >= int(thresholds[k]):
			tier = k + 1
	return tier

static func element_counts(slots: Array, defs: Dictionary) -> Dictionary:
	var counts := {}
	for u in slots:
		if u != null:
			var el: String = defs[u["id"]]["element"]
			counts[el] = int(counts.get(el, 0)) + 1
	return counts

# 반환: 칸별 {"dmg","aspd","range"} 배수 (1.0 = 보너스 없음)
static func _add_stats(target: Dictionary, stats: Dictionary, scale: float) -> void:
	for k in stats:
		target[k] += float(stats[k]) * scale

static func compute_buffs(slots: Array, defs: Dictionary, cfg: Dictionary, slot_items: Array = [], items: Dictionary = {}) -> Array:
	var n := slots.size()
	var add: Array = []
	for i in n:
		add.append({"dmg": 0.0, "aspd": 0.0, "range": 0.0})
	var counts := element_counts(slots, defs)
	for i in n:
		var u: Variant = slots[i]
		if u == null:
			continue
		var d: Dictionary = defs[u["id"]]
		var el: Dictionary = cfg["elements"][d["element"]]
		var tier := element_tier(int(counts[d["element"]]), cfg["element_thresholds"])
		if tier > 0:
			add[i][el["stat"]] += float(el["values"][tier - 1])
		for j in [(i - 1 + n) % n, (i + 1) % n]:
			var nb: Variant = slots[j]
			if d.has("aura") and nb != null:
				var sc := aura_scale(cfg, int(u["star"]))
				for stat in d["aura"]:
					add[j][stat] += float(d["aura"][stat]) * sc
			if d.has("adj_same") and nb != null and defs[nb["id"]]["element"] == d["element"]:
				for stat in d["adj_same"]:
					add[i][stat] += float(d["adj_same"][stat])
	# 아이템: 자리 아이템은 칸에, 유닛 장비는 유닛에 붙는다
	for i in n:
		if slot_items.size() == n and str(slot_items[i]) != "":
			var it: Dictionary = items[slot_items[i]]
			var st: Dictionary = it.get("stats", {})
			_add_stats(add[i], st, 1.0)
			var share := float(it.get("share", 0.0))
			if share > 0.0:
				for j in [(i - 1 + n) % n, (i + 1) % n]:
					_add_stats(add[j], st, share)
		var u: Variant = slots[i]
		if u != null and str(u.get("item", "")) != "":
			_add_stats(add[i], items[u["item"]].get("stats", {}), 1.0)
	var out: Array = []
	for i in n:
		out.append({"dmg": 1.0 + add[i]["dmg"], "aspd": 1.0 + add[i]["aspd"], "range": 1.0 + add[i]["range"]})
	return out

# 화면 표시용 속성 시너지 요약
static func synergy_summary(slots: Array, defs: Dictionary, cfg: Dictionary) -> Array:
	var counts := element_counts(slots, defs)
	var out: Array = []
	for el in cfg["elements"]:
		var c := int(counts.get(el, 0))
		var tier := element_tier(c, cfg["element_thresholds"])
		var info: Dictionary = cfg["elements"][el]
		out.append({"element": el, "name": info["name"], "count": c, "tier": tier, "color": info["color"],
			"stat_name": info["stat_name"], "bonus": float(info["values"][tier - 1]) if tier > 0 else 0.0})
	return out

# ── 웨이브 생성 (같은 seed + stage → 항상 같은 결과. 재도전/미리보기 일치) ──
static func is_boss_stage(stage: int, cfg: Dictionary) -> bool:
	return stage % int(cfg["wave"]["boss_every"]) == 0

static func build_wave(stage: int, run_seed: int, cfg: Dictionary, enemy_defs: Dictionary, trial: int = 0) -> Dictionary:
	var w: Dictionary = cfg["wave"]
	var n: int = int(cfg["slot_count"])
	var rng := RandomNumberGenerator.new()
	rng.seed = run_seed * 7919 + stage * 104729
	var dir_count := 2 if stage >= int(w["two_dir_from"]) else 1
	var dirs: Array = []
	while dirs.size() < dir_count:
		var d := rng.randi() % n
		if not dirs.has(d):
			dirs.append(d)
	var angles: Array = []
	for d in dirs:
		angles.append(slot_angle(d, n))
	var hp0: float = float(w["base_hp"]) * pow(float(w["hp_growth"]), stage - 1) * (1.0 + float(cfg["trial"]["hp_per"]) * trial)
	var spd0: float = minf(float(w["speed_base"]) + float(w["speed_per_stage"]) * (stage - 1), float(w["speed_max"]))
	var boss := is_boss_stage(stage, cfg)
	var count := int(float(w["base_count"]) + float(w["count_per_stage"]) * (stage - 1))
	if boss:
		count = int(count * 0.6)
	var entries: Array = []
	for i in count:
		var type := "normal"
		var roll := rng.randf()
		var edge := 0.0
		if stage >= int(w["brute_from"]):
			edge += float(w["brute_chance"])
			if roll < edge:
				type = "brute"
		if type == "normal" and stage >= int(w["swift_from"]):
			edge += float(w["swift_chance"])
			if roll < edge:
				type = "swift"
		if type == "normal" and stage >= int(w["swarm_from"]):
			edge += float(w["swarm_chance"])
			if roll < edge:
				type = "swarm"
		var ed: Dictionary = enemy_defs[type]
		entries.append({"t": i * float(w["spawn_interval"]), "angle": angles[i % angles.size()], "type": type,
			"hp": hp0 * float(ed["hp_mult"]), "speed": spd0 * float(ed["speed_mult"]), "base_hp": hp0, "base_speed": spd0})
	if boss:
		var bd: Dictionary = enemy_defs["boss"]
		var order: Array = cfg["boss_order"]
		var boss_id: String = order[(stage / int(w["boss_every"]) - 1) % order.size()]
		entries.append({"t": count * float(w["spawn_interval"]) * 0.5, "angle": angles[0], "type": "boss", "boss_id": boss_id,
			"hp": hp0 * float(w["boss_hp_mult"]) * float(bd["hp_mult"]), "speed": spd0 * float(bd["speed_mult"]), "base_hp": hp0, "base_speed": spd0})
	entries.sort_custom(func(a, b): return a["t"] < b["t"])
	var boss_id_out := ""
	for e in entries:
		if e.has("boss_id"):
			boss_id_out = e["boss_id"]
	return {"stage": stage, "dirs": dirs, "angles": angles, "entries": entries, "boss": boss, "boss_id": boss_id_out}
