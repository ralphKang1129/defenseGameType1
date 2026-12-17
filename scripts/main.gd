extends Node2D
# 임시 부트스트랩: 터치/렌더링 확인용. 기획 확정 후 교체 예정.

var taps: Array = []  # {pos, t}

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		taps.append({"pos": event.position, "t": 0.0})
	elif event is InputEventMouseButton and event.pressed:
		taps.append({"pos": event.position, "t": 0.0})

func _process(delta: float) -> void:
	for tap in taps:
		tap.t += delta
	taps = taps.filter(func(t): return t.t < 0.6)
	queue_redraw()

func _draw() -> void:
	var size := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, size), Color("#111827"))
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(0, size.y / 2 - 10), "Defense Game", HORIZONTAL_ALIGNMENT_CENTER, size.x, 48, Color("#e5e7eb"))
	draw_string(font, Vector2(0, size.y / 2 + 30), "setup OK · %d fps · touch me" % Engine.get_frames_per_second(), HORIZONTAL_ALIGNMENT_CENTER, size.x, 22, Color("#9ca3af"))
	for tap in taps:
		var a: float = tap.t / 0.6
		draw_arc(tap.pos, 15 + a * 70, 0, TAU, 48, Color(0.38, 0.65, 0.98, 1.0 - a), 4.0)
