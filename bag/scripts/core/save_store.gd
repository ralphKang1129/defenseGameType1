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

# ---------- 진행 중인 판 (이어하기) ----------
# JSON 은 정수를 실수로 바꾸므로 Godot 자체 직렬화(var_to_str)로 형을 보존한다.
static var run_path := "user://run.sav"

static func save_run(run: Dictionary) -> void:
	var f := FileAccess.open(run_path, FileAccess.WRITE)
	if f == null:
		push_warning("판 저장 실패")
		return
	f.store_string(var_to_str(run))

static func load_run() -> Dictionary:
	if not FileAccess.file_exists(run_path):
		return {}
	var f := FileAccess.open(run_path, FileAccess.READ)
	if f == null:
		return {}
	var v: Variant = str_to_var(f.get_as_text())
	return v if v is Dictionary else {}

static func clear_run() -> void:
	if FileAccess.file_exists(run_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(run_path))
