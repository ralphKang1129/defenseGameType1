extends SceneTree
# 간단한 봇으로 밸런스를 가늠한다. (저장 데이터는 건드리지 않음)
# 실행: Godot --headless --path . -s tests/balance_sim.gd -- [생애수] [smart]

const Rules := preload("res://scripts/core/rules.gd")
const GameState := preload("res://scripts/core/game_state.gd")
const Sim := preload("res://scripts/battle/battle_sim.gd")

var g
var smart := false

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var lives_to_run := int(args[0]) if args.size() > 0 else 3
	smart = args.has("smart")
	g = GameState.new(false)
	for life in lives_to_run:
		g.new_run()
		var reached := _play_life()
		g.do_rebirth(false)
		var pts: int = g.run["last_points"]
		_spend_points()
		print("생애 %d: 스테이지 %d 클리어, 포인트 +%d, 업글 %s" % [life + 1, reached, pts, str(g.meta["upg"])])
	quit()

func _spend_points() -> void:
	var order := ["atk", "start", "gold", "hp"]
	var i := 0
	while true:
		var k: String = order[i % order.size()]
		if not g.buy_upgrade(k):
			break
		i += 1

# 일반 봇: 보이는 순서대로 구매. smart 봇: 가진 유닛/레시피 짝을 우선 구매.
func _pick_offer() -> int:
	var s: Array = g.slots()
	var first := -1
	for i in g.run["offers"].size():
		if g.run["offers"][i]["sold"]:
			continue
		if first < 0:
			first = i
		if smart:
			var id: String = g.run["offers"][i]["id"]
			for u in s:
				if u != null and (u["id"] == id or Rules.find_recipe(u["id"], id, g.recipes) != ""):
					return i
	return first

func _shop() -> void:
	var guard := 0
	while guard < 30:
		guard += 1
		var idx := _pick_offer()
		if idx < 0 or int(g.run["gold"]) < 3 or g.empty_slot() < 0:
			break
		g.buy(idx)
		_try_recipes()

func _try_recipes() -> void:
	var s: Array = g.slots()
	for i in s.size():
		for j in s.size():
			if i != j and s[i] != null and s[j] != null and Rules.find_recipe(s[i]["id"], s[j]["id"], g.recipes) != "":
				g.move_or_combine(i, j)
				return

func _battle(stage: int) -> bool:
	var center := Vector2(360, 540)
	var sim := Sim.new()
	sim.setup({"cfg": g.cfg, "enemy_defs": g.enemies, "unit_defs": g.units, "slots": g.slots(),
		"slot_pos": Rules.slot_positions(center, 250.0, 12), "center": center, "village_radius": 70.0,
		"bounds": Rect2(0, 0, 720, 1280), "wave": g.wave_for(stage), "village_hp": g.village_hp(), "atk_mult": g.atk_mult()})
	var t := 0.0
	while not sim.finished and t < 400.0:
		sim.step(0.05)
		t += 0.05
	return sim.won

func _play_life() -> int:
	while true:
		_shop()
		var stage: int = g.run["stage"]
		if _battle(stage):
			g.settle_win()
			if stage >= 80:
				return stage
		else:
			if g.settle_fail() <= 0:
				return int(g.run["cleared"])
	return 0
