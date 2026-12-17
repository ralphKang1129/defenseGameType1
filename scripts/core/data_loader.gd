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

static func load_all() -> Dictionary:
	var units := {}
	for u in load_json("res://data/units.json"):
		units[u["id"]] = u
	var items := {}
	for it in load_json("res://data/items.json"):
		items[it["id"]] = it
	return {
		"units": units,
		"items": items,
		"bosses": load_json("res://data/bosses.json"),
		"enemies": load_json("res://data/enemies.json"),
		"recipes": load_json("res://data/recipes.json"),
		"cfg": load_json("res://data/config.json"),
	}
