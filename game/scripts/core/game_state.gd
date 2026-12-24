extends RefCounted
# 게임 진행 상태와 경제/환생/아이템 규칙. 화면(노드)과 무관하게 동작해서 headless 테스트가 가능하다.

const Rules := preload("res://scripts/core/rules.gd")
const DataLoader := preload("res://scripts/core/data_loader.gd")
const SaveStore := preload("res://scripts/core/save_store.gd")

const SAVE_VERSION := 2

var cfg: Dictionary
var units: Dictionary
var items: Dictionary
var enemies: Dictionary
var bosses: Dictionary
var recipes: Array
var meta: Dictionary
var run: Dictionary
var use_save := true

func _init(p_use_save: bool = true) -> void:
	use_save = p_use_save
	var d := DataLoader.load_all()
	cfg = d["cfg"]
	units = d["units"]
	items = d["items"]
	enemies = d["enemies"]
	bosses = d["bosses"]
	recipes = d["recipes"]
	if not (use_save and _load()):
		meta = _default_meta()
		new_run()

func _default_meta() -> Dictionary:
	var slot_lv: Array = []
	for i in int(cfg["slot_count"]):
		slot_lv.append(0)
	var upg := {}
	for k in cfg["upgrades"]:
		upg[k] = 0
	return {
		"points": 0, "upg": upg, "best_stage": 0, "rebirths": 0,
		"unlocked": starter_ids(),
		"seen": {"units": {}, "enemies": {}, "recipes": {}},
		"slot_lv": slot_lv, "unit_lv": {},
		"trial": 0, "trial_max": 0, "legacy": "",
		"stats": {"kills": 0, "runs": 0},
		"settings": {"sound": true, "music": true, "speed": 1},
		"tutorial_done": false,
	}

# ── 해금 / 도감 ──
func starter_ids() -> Array:
	var out: Array = []
	for id in units:
		if units[id].get("starter", false):
			out.append(id)
	return out

func is_unlocked(id: String) -> bool:
	if int(units[id]["tier"]) >= 2:
		return true  # 상위 유닛은 조합으로 얻는다
	return meta["unlocked"].has(id)

func unlock_cost(id: String) -> int:
	return int(units[id].get("unlock_cost", 0))

func buy_unlock(id: String) -> bool:
	if is_unlocked(id) or int(meta["points"]) < unlock_cost(id):
		return false
	meta["points"] = int(meta["points"]) - unlock_cost(id)
	meta["unlocked"].append(id)
	mark_seen("units", id)
	save()
	return true

func mark_seen(kind: String, id: String) -> void:
	meta["seen"][kind][id] = true

func is_seen(kind: String, id: String) -> bool:
	return meta["seen"][kind].has(id)

# 도감에서 정보를 보여줄 수 있는 유닛인지 (1티어는 항상, 상위 유닛은 한 번 만들어 봐야)
func unit_known(id: String) -> bool:
	return int(units[id]["tier"]) == 1 or is_seen("units", id)

func mark_wave_enemies(w: Dictionary) -> void:
	for e in w["entries"]:
		mark_seen("enemies", e["type"])

# ── 영구 강화 (환생 포인트) ──
func upg_level(key: String) -> int:
	return int(meta["upg"].get(key, 0))

func upg_max(key: String) -> int:
	return int(cfg["upgrades"][key].get("max", 999))

func upg_cost(key: String) -> int:
	var u: Dictionary = cfg["upgrades"][key]
	return int(u["cost_base"]) + int(u["cost_step"]) * upg_level(key)

func upg_value(key: String) -> float:
	return upg_level(key) * float(cfg["upgrades"][key]["per"])

func atk_mult() -> float:
	return 1.0 + upg_value("atk")

func gold_mult() -> float:
	return 1.0 + upg_value("gold")

func village_hp() -> float:
	return float(cfg["village_hp"]) + upg_value("hp")

func interest_max() -> int:
	return int(cfg["interest_max"]) + int(upg_value("interest")) + int(run.get("interest_bonus", 0))

func buy_upgrade(key: String) -> bool:
	var cost := upg_cost(key)
	if int(meta["points"]) < cost or upg_level(key) >= upg_max(key):
		return false
	meta["points"] = int(meta["points"]) - cost
	meta["upg"][key] = upg_level(key) + 1
	save()
	return true

# 자리(칸) 강화
func slot_lv(i: int) -> int:
	return int(meta["slot_lv"][i])

func slot_cost(i: int) -> int:
	var p: Dictionary = cfg["perm"]
	return int(p["slot_cost_base"]) + int(p["slot_cost_step"]) * slot_lv(i)

func buy_slot_lv(i: int) -> bool:
	if slot_lv(i) >= int(cfg["perm"]["slot_max"]) or int(meta["points"]) < slot_cost(i):
		return false
	meta["points"] = int(meta["points"]) - slot_cost(i)
	meta["slot_lv"][i] = slot_lv(i) + 1
	save()
	return true

# 유닛 종류별 강화
func unit_lv(id: String) -> int:
	return int(meta["unit_lv"].get(id, 0))

func unit_cost(id: String) -> int:
	var p: Dictionary = cfg["perm"]
	return int(p["unit_cost_base"]) + int(p["unit_cost_step"]) * unit_lv(id)

func buy_unit_lv(id: String) -> bool:
	if not is_unlocked(id) or unit_lv(id) >= int(cfg["perm"]["unit_max"]) or int(meta["points"]) < unit_cost(id):
		return false
	meta["points"] = int(meta["points"]) - unit_cost(id)
	meta["unit_lv"][id] = unit_lv(id) + 1
	save()
	return true

# 칸별 영구 강화 배수 (자리 강화 x 유닛 강화)
func perm_mults() -> Array:
	var out: Array = []
	var p: Dictionary = cfg["perm"]
	for i in slots().size():
		var u: Variant = slots()[i]
		var m := 1.0 + slot_lv(i) * float(p["slot_dmg_per"])
		if u != null:
			m *= 1.0 + unit_lv(u["id"]) * float(p["unit_dmg_per"])
		out.append(m)
	return out

# 시련(난이도)
func set_trial(v: int) -> void:
	meta["trial"] = clampi(v, 0, int(meta["trial_max"]))

# ── 한 생애(run) ──
func new_run() -> void:
	var slots: Array = []
	var slot_items: Array = []
	for i in int(cfg["slot_count"]):
		slots.append(null)
		slot_items.append("")
	run = {
		"stage": 1, "cleared": 0,
		"gold": int(cfg["start_gold"]) + int(upg_value("start")),
		"lives": int(cfg["max_lives"]),
		"slots": slots, "slot_items": slot_items, "items": [],
		"offers": [], "reward": [], "start_choices": [],
		"seed": randi() % 1000000, "screen": "prep", "last_points": 0,
		"interest_bonus": 0, "free_rerolls": int(upg_value("reroll")),
		"trial": int(meta["trial"]),
	}
	meta["stats"]["runs"] = int(meta["stats"]["runs"]) + 1
	if int(meta["rebirths"]) > 0:
		roll_start_choices()
	roll_offers()
	save()

func slots() -> Array:
	return run["slots"]

func wave_for(stage: int) -> Dictionary:
	return Rules.build_wave(stage, int(run["seed"]), cfg, enemies, int(run["trial"]))

func boss_def(id: String) -> Dictionary:
	return bosses.get(id, {})

func roll_offers() -> void:
	var pool: Array = []
	for id in units:
		if int(units[id]["tier"]) == 1 and is_unlocked(id):
			pool.append(id)
	pool.sort()
	var offers: Array = []
	for i in int(cfg["offer_count"]):
		offers.append({"id": pool[randi() % pool.size()], "sold": false})
		mark_seen("units", offers[-1]["id"])
	run["offers"] = offers

func empty_slot() -> int:
	var s := slots()
	for i in s.size():
		if s[i] == null:
			return i
	return -1

func _collect_freed(events: Array) -> void:
	for e in events:
		if e.has("freed"):
			run["items"].append(e["freed"])

# 구매: {"ok": bool, "msg": String, "merges": Array}
func buy(offer_idx: int) -> Dictionary:
	var offer: Dictionary = run["offers"][offer_idx]
	if offer["sold"]:
		return {"ok": false, "msg": "품절", "merges": []}
	var cost := int(units[offer["id"]]["cost"])
	if int(run["gold"]) < cost:
		return {"ok": false, "msg": "골드가 부족해요", "merges": []}
	var slot := empty_slot()
	if slot < 0:
		return {"ok": false, "msg": "빈 칸이 없어요 (판매하거나 합쳐보세요)", "merges": []}
	run["gold"] = int(run["gold"]) - cost
	offer["sold"] = true
	slots()[slot] = {"id": offer["id"], "star": 1, "item": ""}
	var merges := Rules.merge_all(slots(), slot)
	_collect_freed(merges)
	return {"ok": true, "msg": "", "merges": merges}

func reroll() -> bool:
	if int(run["free_rerolls"]) > 0:
		run["free_rerolls"] = int(run["free_rerolls"]) - 1
		roll_offers()
		return true
	var cost := int(cfg["reroll_cost"])
	if int(run["gold"]) < cost:
		return false
	run["gold"] = int(run["gold"]) - cost
	roll_offers()
	return true

func reroll_cost_now() -> int:
	return 0 if int(run["free_rerolls"]) > 0 else int(cfg["reroll_cost"])

func sell(slot: int) -> void:
	if slots()[slot] != null:
		var it := str(slots()[slot].get("item", ""))
		if it != "":
			run["items"].append(it)
		slots()[slot] = null
		run["gold"] = int(run["gold"]) + int(cfg["sell_refund"])

# 선택한 칸(from)을 to 칸으로: 빈 칸이면 이동, 레시피가 있으면 조합, 아니면 자리 교환
# 반환: {"kind": "move"|"swap"|"combine"|"none", "result": String, "merges": Array}
func move_or_combine(from: int, to: int) -> Dictionary:
	var s := slots()
	if from == to or s[from] == null:
		return {"kind": "none", "result": "", "merges": []}
	if s[to] == null:
		s[to] = s[from]
		s[from] = null
		return {"kind": "move", "result": "", "merges": []}
	var res := Rules.find_recipe(s[from]["id"], s[to]["id"], recipes)
	if res != "":
		var star := maxi(int(s[from]["star"]), int(s[to]["star"]))
		var keep_item := str(s[to].get("item", ""))
		var lost_item := str(s[from].get("item", ""))
		if lost_item != "":
			run["items"].append(lost_item)
		s[to] = {"id": res, "star": star, "item": keep_item}
		s[from] = null
		mark_seen("units", res)
		mark_seen("recipes", res)
		var merges := Rules.merge_all(s, to)
		_collect_freed(merges)
		return {"kind": "combine", "result": res, "merges": merges}
	var tmp: Variant = s[to]
	s[to] = s[from]
	s[from] = tmp
	return {"kind": "swap", "result": "", "merges": []}

# ── 아이템 ──
func inventory_full() -> bool:
	return run["items"].size() >= int(cfg["inventory_max"])

func give_item(id: String) -> bool:
	run["items"].append(id)  # 보상은 가득 차도 받는다(초과분은 인벤토리에서 정리)
	return true

func random_item_id() -> String:
	var ids: Array = items.keys()
	return ids[randi() % ids.size()]

# 인벤토리의 아이템을 칸에 장착. 반환: 메시지("" = 성공)
func equip(inv_idx: int, slot: int) -> String:
	var id: String = run["items"][inv_idx]
	var it: Dictionary = items[id]
	if it["kind"] == "slot":
		var old := str(run["slot_items"][slot])
		run["slot_items"][slot] = id
		run["items"].remove_at(inv_idx)
		if old != "":
			run["items"].append(old)
		return ""
	var u: Variant = slots()[slot]
	if u == null:
		return "유닛이 있는 칸에 장착하세요"
	var old_u := str(u.get("item", ""))
	u["item"] = id
	run["items"].remove_at(inv_idx)
	if old_u != "":
		run["items"].append(old_u)
	return ""

# 칸의 아이템(자리 아이템 + 유닛 장비)을 모두 인벤토리로
func unequip_all(slot: int) -> bool:
	var any := false
	if str(run["slot_items"][slot]) != "":
		run["items"].append(run["slot_items"][slot])
		run["slot_items"][slot] = ""
		any = true
	var u: Variant = slots()[slot]
	if u != null and str(u.get("item", "")) != "":
		run["items"].append(u["item"])
		u["item"] = ""
		any = true
	return any

func take_reward(i: int) -> void:
	if i < 0 or i >= run["reward"].size():
		return
	give_item(run["reward"][i])
	run["reward"] = []
	save()

# ── 환생 시작 보너스 ──
func roll_start_choices() -> void:
	var kinds: Array = ["gold", "item", "interest", "star2"]
	if str(meta["legacy"]) != "":
		kinds.append("legacy")
	kinds.shuffle()
	var out: Array = []
	for k in kinds.slice(0, 3):
		var c := {"kind": k, "id": ""}
		if k == "item":
			c["id"] = random_item_id()
		elif k == "star2":
			var pool: Array = []
			for id in units:
				if int(units[id]["tier"]) == 1 and is_unlocked(id):
					pool.append(id)
			c["id"] = pool[randi() % pool.size()]
		elif k == "legacy":
			c["id"] = meta["legacy"]
		out.append(c)
	run["start_choices"] = out

func choice_text(c: Dictionary) -> Array:
	var sc: Dictionary = cfg["start_choice"]
	match c["kind"]:
		"gold":
			return ["시작 골드 +%d" % int(sc["gold"]), "이번 생애 시작 자금"]
		"item":
			return ["아이템: %s" % items[c["id"]]["name"], items[c["id"]]["desc"]]
		"interest":
			return ["이자 상한 +%d" % int(sc["interest"]), "이번 생애 동안 이자를 더 받아요"]
		"star2":
			return ["%s ★2 지급" % units[c["id"]]["name"], "강화된 유닛으로 시작"]
		_:
			return ["계승: %s" % units[c["id"]]["name"], "지난 생애의 가장 강한 유닛이 돕습니다"]

func pick_start_choice(i: int) -> void:
	var c: Dictionary = run["start_choices"][i]
	match c["kind"]:
		"gold":
			run["gold"] = int(run["gold"]) + int(cfg["start_choice"]["gold"])
		"item":
			give_item(c["id"])
		"interest":
			run["interest_bonus"] = int(run["interest_bonus"]) + int(cfg["start_choice"]["interest"])
		"star2", "legacy":
			var slot := empty_slot()
			if slot >= 0:
				slots()[slot] = {"id": c["id"], "star": 2 if c["kind"] == "star2" else 1, "item": ""}
	run["start_choices"] = []
	save()

# ── 스테이지 정산 ──
func income_for(stage: int) -> int:
	return int(floor((float(cfg["income_base"]) + float(cfg["income_per_stage"]) * stage) * gold_mult()))

func interest_now() -> int:
	return mini(int(run["gold"]) / int(cfg["interest_per"]), interest_max())

func add_kills(n: int) -> void:
	meta["stats"]["kills"] = int(meta["stats"]["kills"]) + n

# bonus_gold: 전투 중 금화 항아리로 번 골드
func settle_win(bonus_gold: int = 0) -> Dictionary:
	var stage := int(run["stage"])
	var income := income_for(stage)
	var interest := interest_now()
	run["gold"] = int(run["gold"]) + income + interest + bonus_gold
	var life_up := false
	var is_boss := Rules.is_boss_stage(stage, cfg)
	if is_boss and int(run["lives"]) < int(cfg["max_lives"]):
		run["lives"] = int(run["lives"]) + 1
		life_up = true
	var drop := ""
	var choices := 0
	if is_boss:
		var ids: Array = items.keys()
		ids.shuffle()
		choices = int(cfg["reward_choices"]) + int(upg_value("boss"))
		run["reward"] = ids.slice(0, mini(choices, ids.size()))
	elif stage % int(cfg["drop_every"]) == 0:
		drop = random_item_id()
		give_item(drop)
	run["cleared"] = stage
	run["stage"] = stage + 1
	run["free_rerolls"] = int(upg_value("reroll"))
	roll_offers()
	save()
	return {"stage": stage, "income": income, "interest": interest, "bonus": bonus_gold,
		"life_up": life_up, "boss": is_boss, "drop": drop}

func settle_fail() -> int:
	run["lives"] = int(run["lives"]) - 1
	save()
	return int(run["lives"])

# ── 환생 ──
func rebirth_points(voluntary: bool) -> int:
	var cleared := int(run["cleared"])
	var r: Dictionary = cfg["rebirth"]
	var pts := float(floor(pow(float(cleared), float(r["points_exp"])) * float(r["points_mult"])))
	pts *= 1.0 + float(cfg["trial"]["points_per"]) * int(run["trial"])
	if voluntary:
		pts *= float(cfg["voluntary_bonus"])
	return int(pts)

func can_voluntary_rebirth() -> bool:
	return int(run["stage"]) >= int(cfg["voluntary_rebirth_stage"])

func _best_unit_id() -> String:
	var best := ""
	var best_score := -1
	for u in slots():
		if u != null:
			var sc := int(units[u["id"]]["tier"]) * 10 + int(u["star"])
			if sc > best_score:
				best_score = sc
				best = u["id"]
	return best

func do_rebirth(voluntary: bool) -> int:
	var pts := rebirth_points(voluntary)
	meta["points"] = int(meta["points"]) + pts
	meta["rebirths"] = int(meta["rebirths"]) + 1
	var cleared := int(run["cleared"])
	meta["best_stage"] = maxi(int(meta["best_stage"]), cleared)
	meta["legacy"] = _best_unit_id()
	# 시련 단계 해금: 현재 최고 단계를 기준 스테이지 이상 클리어하면 다음 단계 개방
	var t := int(run["trial"])
	var need := int(cfg["trial"]["unlock_stage_base"]) + int(cfg["trial"]["unlock_stage_step"]) * t
	if t >= int(meta["trial_max"]) and cleared >= need and int(meta["trial_max"]) < int(cfg["trial"]["max"]):
		meta["trial_max"] = int(meta["trial_max"]) + 1
	run["screen"] = "rebirth"
	run["last_points"] = pts
	save()
	return pts

# ── 저장 ──
func save() -> void:
	if use_save:
		SaveStore.save({"ver": SAVE_VERSION, "meta": meta, "run": run})

func wipe_save() -> void:
	meta = _default_meta()
	new_run()

func _load() -> bool:
	var d := SaveStore.load_data()
	if d.is_empty() or int(d.get("ver", 0)) != SAVE_VERSION:
		return false
	var m: Dictionary = d["meta"]
	meta = _default_meta()
	for k in ["points", "best_stage", "rebirths", "trial", "trial_max"]:
		meta[k] = int(m.get(k, 0))
	meta["legacy"] = str(m.get("legacy", ""))
	meta["tutorial_done"] = bool(m.get("tutorial_done", false))
	for k in meta["upg"]:
		meta["upg"][k] = int(m.get("upg", {}).get(k, 0))
	for k in ["kills", "runs"]:
		meta["stats"][k] = int(m.get("stats", {}).get(k, 0))
	for k in meta["settings"]:
		meta["settings"][k] = m.get("settings", {}).get(k, meta["settings"][k])
	var sl: Array = m.get("slot_lv", [])
	for i in meta["slot_lv"].size():
		meta["slot_lv"][i] = int(sl[i]) if i < sl.size() else 0
	for id in m.get("unit_lv", {}):
		if units.has(str(id)):
			meta["unit_lv"][str(id)] = int(m["unit_lv"][id])
	if m.has("unlocked"):
		meta["unlocked"] = []
		for id in m["unlocked"]:
			if units.has(str(id)):
				meta["unlocked"].append(str(id))
		for id in starter_ids():
			if not meta["unlocked"].has(id):
				meta["unlocked"].append(id)
	for kind in ["units", "enemies", "recipes"]:
		for id in m.get("seen", {}).get(kind, {}):
			meta["seen"][kind][id] = true
	var r: Dictionary = d["run"]
	var s: Array = []
	for u in r["slots"]:
		s.append(null if u == null else {"id": str(u["id"]), "star": int(u["star"]), "item": str(u.get("item", ""))})
	if s.size() != int(cfg["slot_count"]):
		return false
	var offers: Array = []
	for o in r["offers"]:
		offers.append({"id": str(o["id"]), "sold": bool(o["sold"])})
	var slot_items: Array = []
	for x in r["slot_items"]:
		slot_items.append(str(x))
	var inv: Array = []
	for x in r["items"]:
		inv.append(str(x))
	var reward: Array = []
	for x in r.get("reward", []):
		reward.append(str(x))
	var choices: Array = []
	for c in r.get("start_choices", []):
		choices.append({"kind": str(c["kind"]), "id": str(c.get("id", ""))})
	run = {
		"stage": int(r["stage"]), "cleared": int(r["cleared"]), "gold": int(r["gold"]),
		"lives": int(r["lives"]), "slots": s, "slot_items": slot_items, "items": inv,
		"offers": offers, "reward": reward, "start_choices": choices, "seed": int(r["seed"]),
		"screen": str(r.get("screen", "prep")), "last_points": int(r.get("last_points", 0)),
		"interest_bonus": int(r.get("interest_bonus", 0)), "free_rerolls": int(r.get("free_rerolls", 0)),
		"trial": int(r.get("trial", 0)),
	}
	return true
