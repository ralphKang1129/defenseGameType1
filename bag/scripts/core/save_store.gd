extends RefCounted
# user://save.json 저장/불러오기 (웹에서는 브라우저 저장소에 보관됨)
# 웹에서는 IndexedDB(user://)가 폰 브라우저에서 자주 유실되므로 localStorage 에도 이중 저장한다.

const PATH := "user://save.json"
const LS_PREFIX := "bag_hero_"

static func _web() -> bool:
	return OS.has_feature("web")

static func _ls_set(key: String, text: String) -> void:
	if not _web():
		return
	var js: Object = JavaScriptBridge.get_interface("localStorage")
	if js != null:
		js.setItem(LS_PREFIX + key, text)

static func _ls_get(key: String) -> String:
	if not _web():
		return ""
	var js: Object = JavaScriptBridge.get_interface("localStorage")
	if js == null:
		return ""
	var v: Variant = js.getItem(LS_PREFIX + key)
	return v if v is String else ""

static func _ls_del(key: String) -> void:
	if not _web():
		return
	var js: Object = JavaScriptBridge.get_interface("localStorage")
	if js != null:
		js.removeItem(LS_PREFIX + key)

static var _last := {}

# 웹: localStorage 는 동기 저장이라 탭을 닫아도 남는다. 파일(IndexedDB)은 비동기 동기화라
# 닫는 순간 유실되고 저장할 때마다 끊김도 생기므로, 웹에서는 localStorage 만 쓴다.
static func _same(key: String, txt: String) -> bool:
	if _last.get(key, "") == txt:
		return true
	_last[key] = txt
	return false

static func save(data: Dictionary) -> void:
	var txt := JSON.stringify(data)
	if _same("save", txt):
		return
	_ls_set("save", txt)
	if _web():
		return
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		push_warning("저장 실패")
		return
	f.store_string(txt)

static func load_data() -> Dictionary:
	var txt := ""
	txt = _ls_get("save")
	if txt == "" and FileAccess.file_exists(PATH):
		var f := FileAccess.open(PATH, FileAccess.READ)
		if f != null:
			txt = f.get_as_text()
	if txt == "":
		return {}
	var parsed: Variant = JSON.parse_string(txt)
	return parsed if parsed is Dictionary else {}

# ---------- 진행 중인 판 (이어하기) ----------
# JSON 은 정수를 실수로 바꾸므로 Godot 자체 직렬화(var_to_str)로 형을 보존한다.
static var run_path := "user://run.sav"

static func save_run(run: Dictionary) -> void:
	var txt := var_to_str(run)
	if _same("run", txt):
		return
	_ls_set("run", txt)
	if _web():
		return
	var f := FileAccess.open(run_path, FileAccess.WRITE)
	if f == null:
		push_warning("판 저장 실패")
		return
	f.store_string(txt)

static func load_run() -> Dictionary:
	var txt := _ls_get("run")
	if txt == "" and FileAccess.file_exists(run_path):
		var f := FileAccess.open(run_path, FileAccess.READ)
		if f != null:
			txt = f.get_as_text()
	if txt == "":
		return {}
	var v: Variant = str_to_var(txt)
	return v if v is Dictionary else {}

static func clear_run() -> void:
	_last.erase("run")
	_ls_del("run")
	if FileAccess.file_exists(run_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(run_path))
