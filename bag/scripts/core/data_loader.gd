extends RefCounted
# data/*.json 로드

static func load_json(path: String) -> Variant:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("데이터 파일을 열 수 없음: " + path)
		return null
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if parsed == null:
		push_error("JSON 파싱 실패: " + path)
	return parsed

static func by_id(arr: Array) -> Dictionary:
	var d := {}
	for e in arr:
		d[e["id"]] = e
	return d

static func load_all() -> Dictionary:
	var loot: Dictionary = load_json("res://data/loot.json")
	var monsters: Array = load_json("res://data/monsters.json")
	var overlords: Array = load_json("res://data/overlords.json")
	var heroes: Array = load_json("res://data/heroes.json")
	var gear_set := {}
	for st in loot["set"]:
		for pid in st["pieces"]:
			gear_set[pid] = st["id"]
	var mon_by_id := by_id(monsters)
	for o in overlords:
		mon_by_id[o["id"]] = {"id": o["id"], "name": o["name"], "glyph": o["glyph"], "element": o["element"], "hp": o["hp"], "atk": o["atk"],
			"cd": o["cd"], "dtype": o["dtype"], "rarity": "special", "color": o["color"], "trait": "lord", "prey": false, "lord": true,
			"desc": o["skill_name"] + ": " + o["skill_desc"]}
	return {
		"cfg": load_json("res://data/config.json"),
		"monsters": mon_by_id,
		"monster_order": monsters.map(func(m): return m["id"]),
		"overlords": by_id(overlords),
		"overlord_order": overlords.map(func(o): return o["id"]),
		"heroes": by_id(heroes),
		"hero_order": heroes.map(func(h): return h["id"]),
		"gear": by_id(loot["gear"]),
		"traps": by_id(loot["trap"]),
		"sets": by_id(loot["set"]),
		"gear_set": gear_set,
		"recipes": load_json("res://data/recipes.json"),
		"cycle": load_json("res://data/cycle.json"),
		"achievements": load_json("res://data/achievements.json"),
		"waves": load_json("res://data/waves.json"),
		"symbiosis": load_json("res://data/symbiosis.json"),
	}
