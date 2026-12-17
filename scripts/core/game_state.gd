extends RefCounted
# 게임 진행 상태와 경제/환생 규칙. 화면(노드)과 무관하게 동작해서 headless 테스트가 가능하다.

const Rules := preload("res://scripts/core/rules.gd")
const DataLoader := preload("res://scripts/core/data_loader.gd")
const SaveStore := preload("res://scripts/core/save_store.gd")

const SAVE_VERSION := 1

var cfg: Dictionary
var units: Dictionary
var enemies: Dictionary
var recipes: Array
var meta: Dictionary
var run: Dictionary
var use_save := true

func _init(p_use_save: bool = true) -> void:
	use_save = p_use_save
	var d := DataLoader.load_all()
	cfg = d["cfg"]
	units = d["units"]
	enemies = d["enemies"]
	recipes = d["recipes"]
	if not (use_save and _load()):
		meta = _default_meta()
		new_run()

func _default_meta() -> Dictionary:
	return {"points": 0, "upg": {"atk": 0, "gold": 0, "start": 0, "hp": 0}, "best_stage": 0, "rebirths": 0}

# ── 업그레이드(영구 능력치) ──
func upg_level(key: String) -> int:
	return int(meta["upg"].get(key, 0))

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

func buy_upgrade(key: String) -> bool:
	var cost := upg_cost(key)
	if int(meta["points"]) < cost:
		return false
	meta["points"] = int(meta["points"]) - cost
	meta["upg"][key] = upg_level(key) + 1
	save()
	return true

# ── 한 생애(run) ──
func new_run() -> void:
	var slots: Array = []
	for i in int(cfg["slot_count"]):
		slots.append(null)
	run = {
		"stage": 1,
		"cleared": 0,
		"gold": int(cfg["start_gold"]) + int(upg_value("start")),
		"lives": int(cfg["max_lives"]),
		"slots": slots,
		"offers": [],
		"seed": randi() % 1000000,
		"screen": "prep",
		"last_points": 0,
	}
	roll_offers()
	save()

func slots() -> Array:
	return run["slots"]

func wave_for(stage: int) -> Dictionary:
	return Rules.build_wave(stage, int(run["seed"]), cfg, enemies)

func roll_offers() -> void:
	var pool: Array = []
	for id in units:
		if int(units[id]["tier"]) == 1:
			pool.append(id)
	pool.sort()
	var offers: Array = []
	for i in int(cfg["offer_count"]):
		offers.append({"id": pool[randi() % pool.size()], "sold": false})
	run["offers"] = offers

func empty_slot() -> int:
	var s := slots()
	for i in s.size():
		if s[i] == null:
			return i
	return -1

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
	slots()[slot] = {"id": offer["id"], "star": 1}
	var merges := Rules.merge_all(slots(), slot)
	return {"ok": true, "msg": "", "merges": merges}

func reroll() -> bool:
	var cost := int(cfg["reroll_cost"])
	if int(run["gold"]) < cost:
		return false
	run["gold"] = int(run["gold"]) - cost
	roll_offers()
	return true

func sell(slot: int) -> void:
	if slots()[slot] != null:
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
		s[to] = {"id": res, "star": star}
		s[from] = null
		var merges := Rules.merge_all(s, to)
		return {"kind": "combine", "result": res, "merges": merges}
	var tmp: Variant = s[to]
	s[to] = s[from]
	s[from] = tmp
	return {"kind": "swap", "result": "", "merges": []}

# ── 스테이지 정산 ──
func income_for(stage: int) -> int:
	return int(floor((float(cfg["income_base"]) + float(cfg["income_per_stage"]) * stage) * gold_mult()))

func interest_now() -> int:
	return mini(int(run["gold"]) / int(cfg["interest_per"]), int(cfg["interest_max"]))

func settle_win() -> Dictionary:
	var stage := int(run["stage"])
	var income := income_for(stage)
	var interest := interest_now()
	run["gold"] = int(run["gold"]) + income + interest
	var life_up := false
	if Rules.is_boss_stage(stage, cfg) and int(run["lives"]) < int(cfg["max_lives"]):
		run["lives"] = int(run["lives"]) + 1
		life_up = true
	run["cleared"] = stage
	run["stage"] = stage + 1
	roll_offers()
	save()
	return {"stage": stage, "income": income, "interest": interest, "life_up": life_up}

func settle_fail() -> int:
	run["lives"] = int(run["lives"]) - 1
	save()
	return int(run["lives"])

# ── 환생 ──
func rebirth_points(voluntary: bool) -> int:
	var cleared := int(run["cleared"])
	var r: Dictionary = cfg["rebirth"]
	var pts := int(floor(pow(float(cleared), float(r["points_exp"])) * float(r["points_mult"])))
	if voluntary:
		pts = int(pts * float(cfg["voluntary_bonus"]))
	return pts

func can_voluntary_rebirth() -> bool:
	return int(run["stage"]) >= int(cfg["voluntary_rebirth_stage"])

func do_rebirth(voluntary: bool) -> int:
	var pts := rebirth_points(voluntary)
	meta["points"] = int(meta["points"]) + pts
	meta["rebirths"] = int(meta["rebirths"]) + 1
	meta["best_stage"] = maxi(int(meta["best_stage"]), int(run["cleared"]))
	run["screen"] = "rebirth"
	run["last_points"] = pts
	save()
	return pts

# ── 저장 ──
func save() -> void:
	if use_save:
		SaveStore.save({"ver": SAVE_VERSION, "meta": meta, "run": run})

func _load() -> bool:
	var d := SaveStore.load_data()
	if d.is_empty() or int(d.get("ver", 0)) != SAVE_VERSION:
		return false
	meta = _default_meta()
	for k in ["points", "best_stage", "rebirths"]:
		meta[k] = int(d["meta"].get(k, 0))
	for k in meta["upg"]:
		meta["upg"][k] = int(d["meta"].get("upg", {}).get(k, 0))
	var r: Dictionary = d["run"]
	var s: Array = []
	for u in r["slots"]:
		s.append(null if u == null else {"id": str(u["id"]), "star": int(u["star"])})
	var offers: Array = []
	for o in r["offers"]:
		offers.append({"id": str(o["id"]), "sold": bool(o["sold"])})
	run = {
		"stage": int(r["stage"]), "cleared": int(r["cleared"]), "gold": int(r["gold"]),
		"lives": int(r["lives"]), "slots": s, "offers": offers, "seed": int(r["seed"]),
		"screen": str(r.get("screen", "prep")), "last_points": int(r.get("last_points", 0)),
	}
	if s.size() != int(cfg["slot_count"]):
		return false
	return true
