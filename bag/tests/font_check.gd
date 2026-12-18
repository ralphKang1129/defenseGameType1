extends SceneTree
# 화면 문자열과 데이터에 쓰인 모든 글자가 폰트에 있는지 확인한다.
# 실행: Godot --headless --path bag -s tests/font_check.gd

func _init() -> void:
	var font: Font = load("res://fonts/NotoSansKR.ttf")
	var missing := {}
	var files := ["res://scripts/view.gd", "res://scripts/core/game_state.gd", "res://scripts/core/rules.gd", "res://scripts/core/sim.gd"]
	var dir := DirAccess.open("res://data")
	for f in dir.get_files():
		if f.ends_with(".json"):
			files.append("res://data/" + f)
	for path in files:
		var txt := FileAccess.get_file_as_string(path)
		# 주석(# ...)은 화면에 나오지 않으므로 제외
		var lines := txt.split("\n")
		for line in lines:
			var l: String = line
			if path.ends_with(".gd"):
				var idx := l.find("#")
				var q := l.find("\"")
				if idx >= 0 and (q < 0 or idx < q):
					l = l.substr(0, idx)
			for ch in l:
				if ch.unicode_at(0) > 127 and not font.has_char(ch.unicode_at(0)):
					if not missing.has(ch):
						missing[ch] = path.get_file()
	if missing.is_empty():
		print("폰트 누락 없음")
	else:
		for k in missing:
			print("누락: ", k, " (", missing[k], ")")
	quit(0 if missing.is_empty() else 1)
