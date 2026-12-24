extends RefCounted
# 스프라이트 로더. 파일이 없으면 null을 돌려주고, 화면은 도형으로 대체해서 그린다.
# (에셋을 직접 만든 것으로 바꾸거나 외부 에셋으로 교체할 때도 같은 경로 규칙만 지키면 된다)

static var _cache := {}

static func tex(path: String) -> Texture2D:
	if _cache.has(path):
		return _cache[path]
	var t: Texture2D = null
	if ResourceLoader.exists(path):
		t = load(path)
	_cache[path] = t
	return t

static func unit(id: String) -> Texture2D:
	return tex("res://assets/units/%s.png" % id)

static func enemy(type: String, boss_id: String = "") -> Texture2D:
	if boss_id != "":
		return tex("res://assets/enemies/boss_%s.png" % boss_id)
	return tex("res://assets/enemies/%s.png" % type)

static func item(id: String) -> Texture2D:
	return tex("res://assets/items/%s.png" % id)

static func env(name: String) -> Texture2D:
	return tex("res://assets/env/%s.png" % name)

static func clear() -> void:
	_cache.clear()
