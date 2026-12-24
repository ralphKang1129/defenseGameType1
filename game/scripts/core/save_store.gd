extends RefCounted
# user://save.json 저장/불러오기 (웹에서는 브라우저 저장소에 보관됨)

const PATH := "user://save.json"

static func save(data: Dictionary) -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		push_warning("저장 실패")
		return
	f.store_string(JSON.stringify(data))

static func load_data() -> Dictionary:
	if not FileAccess.file_exists(PATH):
		return {}
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	return parsed if parsed is Dictionary else {}
