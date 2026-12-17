extends Node2D
# 게임 화면: 입력, 단계(준비/전투/결과/환생) 진행, 모든 그리기를 담당한다.
# 규칙은 core/rules.gd, 상태는 core/game_state.gd, 전투 계산은 battle_sim.gd 에 있다.

const GameState := preload("res://scripts/core/game_state.gd")
const Rules := preload("res://scripts/core/rules.gd")
const Sim := preload("res://scripts/battle/battle_sim.gd")
const FONT := preload("res://fonts/NotoSansKR.ttf")  # 웹에서는 시스템 폰트가 없어 한글 폰트를 직접 넣어야 함

const VILLAGE_RADIUS := 70.0
const SLOT_RADIUS := 36.0

const COL_BG := Color("#111827")
const COL_RING := Color("#1f2937")
const COL_VILLAGE := Color("#b45309")
const COL_SLOT := Color("#374151")
const COL_SELECT := Color("#60a5fa")
const COL_RECIPE := Color("#fbbf24")
const COL_TEXT := Color("#e5e7eb")
const COL_SUB := Color("#9ca3af")
const COL_PANEL := Color("#1f2937")
const COL_BTN := Color("#2563eb")
const COL_BTN_OFF := Color("#374151")
const COL_DANGER := Color("#dc2626")
const COL_GOOD := Color("#16a34a")
const COL_GOLD := Color("#facc15")

enum Phase { PREP, BATTLE, RESULT, REBIRTH }

var game
var phase: int = Phase.PREP
var sim
var wave: Dictionary = {}

var view_size := Vector2(720, 1280)
var center := Vector2.ZERO
var ring_radius := 0.0
var slot_positions: Array = []

var selected := -1
var shop_open := true
var show_recipes := false
var prep_left := 0.0
var speed := 1.0
var toast := ""
var toast_t := 0.0
var result: Dictionary = {}
var rebirth_arm_t := 0.0  # 선택적 환생 확인용 (한 번 더 누르면 실행)

var buttons: Array = []
var styles: Dictionary = {}

func _ready() -> void:
	game = GameState.new()
	get_viewport().size_changed.connect(_layout)
	_layout()
	if game.run["screen"] == "rebirth":
		phase = Phase.REBIRTH
	else:
		_start_prep()
	if "--demo" in OS.get_cmdline_user_args():
		_demo_setup()

func _layout() -> void:
	view_size = get_viewport_rect().size
	center = Vector2(view_size.x / 2, view_size.y * 0.42)
	ring_radius = minf(view_size.x * 0.36, view_size.y * 0.22)
	slot_positions = Rules.slot_positions(center, ring_radius, int(game.cfg["slot_count"]))
	queue_redraw()

# ───────────────────────── 진행 ─────────────────────────

func _start_prep() -> void:
	phase = Phase.PREP
	selected = -1
	shop_open = true
	show_recipes = false
	prep_left = float(game.cfg["prep_time"])
	wave = game.wave_for(int(game.run["stage"]))
	game.run["screen"] = "prep"
	game.save()

func _start_battle() -> void:
	selected = -1
	show_recipes = false
	sim = Sim.new()
	sim.setup({
		"cfg": game.cfg, "enemy_defs": game.enemies, "unit_defs": game.units,
		"slots": game.slots(), "slot_pos": slot_positions, "center": center,
		"village_radius": VILLAGE_RADIUS, "bounds": Rect2(Vector2.ZERO, view_size),
		"wave": wave, "village_hp": game.village_hp(), "atk_mult": game.atk_mult(),
	})
	phase = Phase.BATTLE

func _end_battle() -> void:
	phase = Phase.RESULT
	if sim.won:
		result = game.settle_win()
		result["won"] = true
	else:
		result = {"won": false, "stage": int(game.run["stage"]), "lives": game.settle_fail()}

func _say(msg: String) -> void:
	toast = msg
	toast_t = 2.2

func _process(delta: float) -> void:
	toast_t = maxf(0.0, toast_t - delta)
	rebirth_arm_t = maxf(0.0, rebirth_arm_t - delta)
	if phase == Phase.PREP:
		prep_left -= delta
		if prep_left <= 0.0:
			_start_battle()
	elif phase == Phase.BATTLE:
		var remain := delta * speed
		while remain > 0.0 and not sim.finished:
			var dt := minf(remain, 0.05)
			sim.step(dt)
			remain -= dt
		if sim.finished:
			_end_battle()
	queue_redraw()

# ───────────────────────── 입력 ─────────────────────────

# emulate_mouse_from_touch 가 켜져 있어 터치도 마우스 이벤트로 들어온다.
# 터치 이벤트까지 처리하면 한 번 탭이 두 번 처리되므로 마우스만 다룬다.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_on_tap(event.position)

func _overlay_active() -> bool:
	return phase == Phase.RESULT or phase == Phase.REBIRTH or show_recipes

func _on_tap(pos: Vector2) -> void:
	var overlay := _overlay_active()
	for i in range(buttons.size() - 1, -1, -1):
		var b: Dictionary = buttons[i]
		if overlay and not b["modal"]:
			continue
		if b["rect"].has_point(pos):
			_on_button(b["id"])
			return
	if overlay or phase != Phase.PREP:
		return
	var hit := _slot_at(pos)
	if hit >= 0:
		_on_slot_tap(hit)
	elif pos.distance_to(center) <= VILLAGE_RADIUS:
		shop_open = not shop_open
		selected = -1
	else:
		selected = -1

func _slot_at(pos: Vector2) -> int:
	for i in slot_positions.size():
		if pos.distance_to(slot_positions[i]) <= SLOT_RADIUS + 8.0:
			return i
	return -1

func _on_slot_tap(i: int) -> void:
	var s: Array = game.slots()
	if selected < 0:
		if s[i] != null:
			selected = i
		return
	if selected == i:
		selected = -1
		return
	var r: Dictionary = game.move_or_combine(selected, i)
	if r["kind"] == "combine":
		_say("조합! → %s" % game.units[r["result"]]["name"])
	_report_merges(r["merges"])
	selected = -1 if r["kind"] != "none" else selected

func _report_merges(merges: Array) -> void:
	for m in merges:
		_say("%s ★%d 합치기!" % [game.units[m["id"]]["name"], int(m["star"])])

func _on_button(id: String) -> void:
	if id == "start":
		_start_battle()
	elif id == "reroll":
		if not game.reroll():
			_say("골드가 부족해요")
	elif id.begins_with("buy:"):
		var r: Dictionary = game.buy(int(id.substr(4)))
		if not r["ok"]:
			_say(r["msg"])
		else:
			_report_merges(r["merges"])
	elif id == "sell":
		if selected >= 0:
			game.sell(selected)
			selected = -1
	elif id == "recipes":
		show_recipes = true
	elif id == "recipes_close":
		show_recipes = false
	elif id == "speed":
		speed = 1.0 if speed >= 3.0 else speed + 1.0
	elif id == "rebirth":
		if rebirth_arm_t > 0.0:
			game.do_rebirth(true)
			phase = Phase.REBIRTH
			rebirth_arm_t = 0.0
		else:
			rebirth_arm_t = 3.0
			_say("한 번 더 누르면 환생합니다 (+%d 포인트)" % game.rebirth_points(true))
	elif id == "next" or id == "retry":
		_start_prep()
	elif id == "to_rebirth":
		game.do_rebirth(false)
		phase = Phase.REBIRTH
	elif id.begins_with("upg:"):
		if not game.buy_upgrade(id.substr(4)):
			_say("포인트가 부족해요")
	elif id == "newlife":
		game.new_run()
		_start_prep()

# ───────────────────────── 그리기 도구 ─────────────────────────

func _text(txt: String, pos: Vector2, size: int, col: Color, width: float = -1.0, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(FONT, pos, txt, align, width, size, col)

func _text_c(txt: String, c: Vector2, size: int, col: Color) -> void:
	draw_string(FONT, Vector2(c.x - 400.0, c.y + size * 0.35), txt, HORIZONTAL_ALIGNMENT_CENTER, 800.0, size, col)

func _box(rect: Rect2, col: Color, radius: int = 14, border: Color = Color(0, 0, 0, 0), bw: int = 0) -> void:
	var key := "%s_%d_%s_%d" % [col.to_html(), radius, border.to_html(), bw]
	if not styles.has(key):
		var sb := StyleBoxFlat.new()
		sb.bg_color = col
		sb.set_corner_radius_all(radius)
		sb.border_color = border
		sb.set_border_width_all(bw)
		styles[key] = sb
	draw_style_box(styles[key], rect)

func _btn(id: String, rect: Rect2, label: String, enabled: bool = true, col: Color = COL_BTN, modal: bool = false, size: int = 26) -> void:
	_box(rect, col if enabled else COL_BTN_OFF, 16)
	_text_c(label, rect.get_center(), size, COL_TEXT if enabled else COL_SUB)
	if enabled:
		buttons.append({"id": id, "rect": rect, "modal": modal})

func _el_color(unit_id: String) -> Color:
	return Color(game.cfg["elements"][game.units[unit_id]["element"]]["color"])

# ───────────────────────── 그리기 ─────────────────────────

func _draw() -> void:
	buttons.clear()
	draw_rect(Rect2(Vector2.ZERO, view_size), COL_BG)
	if phase == Phase.REBIRTH:
		_draw_rebirth()
		_draw_toast()
		return
	var buffs: Array = Rules.compute_buffs(game.slots(), game.units, game.cfg)
	_draw_field(buffs)
	_draw_hud()
	if phase == Phase.PREP:
		_draw_prep_ui(buffs)
	elif phase == Phase.BATTLE:
		_draw_battle_ui()
	elif phase == Phase.RESULT:
		_draw_result()
	if show_recipes:
		_draw_recipes()
	_draw_toast()

func _draw_field(buffs: Array) -> void:
	draw_arc(center, ring_radius, 0, TAU, 96, COL_RING, 3.0)
	# 적 진입 방향 예고
	if not wave.is_empty():
		for a in wave["angles"]:
			var p := Rules.edge_point(center, Rect2(Vector2.ZERO, view_size), float(a), -34.0)
			draw_line(p, center + Vector2.from_angle(float(a)) * (ring_radius + 70.0), Color(0.97, 0.44, 0.44, 0.22), 6.0)
			draw_circle(p, 20, COL_DANGER)
			_text_c("!", p, 26, Color.WHITE)
			# 하단 UI에 가려지지 않도록 링 바로 바깥에도 표시
			var rp := center + Vector2.from_angle(float(a)) * (ring_radius + SLOT_RADIUS + 26.0)
			draw_circle(rp, 14, COL_DANGER)
			_text_c("!", rp, 20, Color.WHITE)
	# 마을
	draw_circle(center, VILLAGE_RADIUS, COL_VILLAGE)
	_text_c("마을", center, 24, COL_TEXT)
	# 선택 유닛의 사거리
	if phase == Phase.PREP and selected >= 0 and game.slots()[selected] != null:
		var u: Dictionary = game.slots()[selected]
		var rng := float(game.units[u["id"]]["range"]) * float(buffs[selected]["range"])
		draw_arc(slot_positions[selected], rng, 0, TAU, 96, Color(0.38, 0.65, 0.98, 0.35), 3.0)
	# 칸과 유닛
	var partner_of := ""
	if phase == Phase.PREP and selected >= 0 and game.slots()[selected] != null:
		partner_of = game.slots()[selected]["id"]
	for i in slot_positions.size():
		var p: Vector2 = slot_positions[i]
		var u: Variant = game.slots()[i]
		draw_circle(p, SLOT_RADIUS, COL_SLOT)
		if u == null:
			_text_c(str(i + 1), p, 18, Color(1, 1, 1, 0.25))
		else:
			_draw_unit(p, u)
			if partner_of != "" and i != selected and Rules.find_recipe(partner_of, u["id"], game.recipes) != "":
				draw_arc(p, SLOT_RADIUS + 6, 0, TAU, 32, COL_RECIPE, 4.0)
		if phase == Phase.PREP and i == selected:
			draw_arc(p, SLOT_RADIUS + 5, 0, TAU, 32, COL_SELECT, 5.0)
	# 전투 중: 적, 발사 효과
	if phase == Phase.BATTLE or phase == Phase.RESULT:
		for s in sim.shots:
			var al: float = clampf(float(s["ttl"]) / 0.15, 0.0, 1.0)
			var c: Color = s["col"]
			if float(s["ring"]) > 0.0:
				draw_arc(s["a"], float(s["ring"]), 0, TAU, 32, Color(c.r, c.g, c.b, al * 0.7), 3.0)
			else:
				draw_line(s["a"], s["b"], Color(c.r, c.g, c.b, al), 3.0)
		for e in sim.enemies:
			var col: Color = e["color"]
			if float(e["slow_t"]) > 0.0:
				col = col.lerp(Color("#38bdf8"), 0.5)
			var r := float(e["radius"])
			draw_circle(e["pos"], r, col)
			if float(e["hp"]) < float(e["max"]):
				var w := r * 2.0
				var bp: Vector2 = e["pos"] + Vector2(-r, -r - 8)
				draw_rect(Rect2(bp, Vector2(w, 4)), Color(0, 0, 0, 0.6))
				draw_rect(Rect2(bp, Vector2(w * float(e["hp"]) / float(e["max"]), 4)), Color("#4ade80"))

func _draw_unit(p: Vector2, u: Dictionary) -> void:
	var d: Dictionary = game.units[u["id"]]
	var col := _el_color(u["id"])
	var r := SLOT_RADIUS - 2.0
	draw_circle(p, r, col.darkened(0.35))
	if int(d["tier"]) >= 2:
		draw_arc(p, r, 0, TAU, 32, Color("#f8fafc"), 3.0)
	else:
		draw_arc(p, r, 0, TAU, 32, col, 2.0)
	_text_c(d["glyph"], p + Vector2(0, 2), 28, Color.WHITE)
	_text_c("★".repeat(int(u["star"])), p + Vector2(0, -r + 3), 13, COL_GOLD)

func _draw_hud() -> void:
	var y := 52.0
	_text("스테이지 %d" % int(game.run["stage"]), Vector2(24, y), 30, COL_TEXT)
	_text_c("골드 %d" % int(game.run["gold"]), Vector2(view_size.x / 2, y - 10), 30, COL_GOLD)
	var hearts := ""
	for i in int(game.cfg["max_lives"]):
		hearts += "♥" if i < int(game.run["lives"]) else "♡"
	_text(hearts, Vector2(24, y), 30, Color("#f87171"), view_size.x - 48.0, HORIZONTAL_ALIGNMENT_RIGHT)
	# 속성 시너지 줄
	var parts: Array = Rules.synergy_summary(game.slots(), game.units, game.cfg)
	var x := 24.0
	for ps in parts:
		var txt := "%s %d" % [ps["name"], int(ps["count"])]
		if int(ps["tier"]) > 0:
			txt += " %s+%d%%" % [ps["stat_name"], int(round(float(ps["bonus"]) * 100.0))]
		var col := Color(ps["color"]) if int(ps["count"]) > 0 else Color(1, 1, 1, 0.3)
		_text(txt, Vector2(x, 100), 22, col)
		x += 22.0 * (2.2 + txt.length() * 0.62)

func _draw_toast() -> void:
	if toast_t > 0.0:
		var a := minf(1.0, toast_t)
		var r := Rect2(view_size.x / 2 - 300, 130, 600, 44)
		_box(r, Color(0, 0, 0, 0.65 * a), 12)
		_text_c(toast, r.get_center(), 22, Color(0.98, 0.85, 0.3, a))

# ───────────── 준비 화면 ─────────────

func _draw_prep_ui(buffs: Array) -> void:
	var w := view_size.x
	var h := view_size.y
	_text_c("준비 %d초" % int(ceil(prep_left)), Vector2(w / 2, 200), 24, COL_SUB)
	# 하단 버튼 줄
	var by := h - 100.0
	_btn("recipes", Rect2(24, by, 150, 72), "조합표", true, COL_PANEL)
	var can_sell := selected >= 0 and game.slots()[selected] != null
	_btn("sell", Rect2(186, by, 170, 72), "판매 +%d" % int(game.cfg["sell_refund"]) if can_sell else "판매", can_sell, COL_DANGER)
	_btn("start", Rect2(368, by, w - 392, 72), "전투 시작", true, COL_GOOD, false, 30)
	# 선택적 환생
	if game.can_voluntary_rebirth():
		var armed := rebirth_arm_t > 0.0
		_btn("rebirth", Rect2(w - 150, 132, 130, 44), "정말 환생?" if armed else "환생", true, COL_DANGER if armed else COL_PANEL, false, 20)
	# 선택 유닛 정보
	var info_y := h - 140.0
	if selected >= 0 and game.slots()[selected] != null:
		_text_c(_unit_line(selected, buffs), Vector2(w / 2, info_y), 20, COL_TEXT)
	# 상점
	if shop_open:
		_draw_shop(Rect2(20, h - 410.0, w - 40.0, 245.0))
	else:
		_text_c("마을을 눌러 뽑기", Vector2(w / 2, h - 200.0), 22, COL_SUB)

func _unit_line(slot: int, buffs: Array) -> String:
	var u: Dictionary = game.slots()[slot]
	var d: Dictionary = game.units[u["id"]]
	var b: Dictionary = buffs[slot]
	var dmg: float = float(d["damage"]) * Rules.star_mult(game.cfg, int(u["star"])) * float(b["dmg"]) * float(game.atk_mult())
	var rng := float(d["range"]) * float(b["range"])
	return "%s ★%d  공격 %d  사거리 %d  · %s" % [d["name"], int(u["star"]), int(round(dmg)), int(round(rng)), d["desc"]]

func _draw_shop(rect: Rect2) -> void:
	_box(rect, Color(COL_PANEL, 0.96), 18)
	var offers: Array = game.run["offers"]
	var n := offers.size()
	var pad := 10.0
	var cw := (rect.size.x - pad * (n + 1)) / n
	for i in n:
		var o: Dictionary = offers[i]
		var cr := Rect2(rect.position.x + pad + i * (cw + pad), rect.position.y + pad, cw, 150)
		var d: Dictionary = game.units[o["id"]]
		var col := _el_color(o["id"])
		var cost := int(d["cost"])
		if o["sold"]:
			_box(cr, Color(0, 0, 0, 0.35), 12)
			_text_c("품절", cr.get_center(), 22, COL_SUB)
		else:
			var afford := int(game.run["gold"]) >= cost
			_box(cr, COL_BTN_OFF, 12, col, 3)
			var c := cr.get_center() + Vector2(0, -28)
			draw_circle(c, 30, col.darkened(0.35))
			_text_c(d["glyph"], c + Vector2(0, 2), 30, Color.WHITE)
			_text_c(d["name"], cr.get_center() + Vector2(0, 28), 20, COL_TEXT)
			_text_c("골드 %d" % cost, cr.get_center() + Vector2(0, 56), 20, COL_GOLD if afford else COL_DANGER)
			buttons.append({"id": "buy:%d" % i, "rect": cr, "modal": false})
	var rr := Rect2(rect.position.x + pad, rect.position.y + 170, rect.size.x - pad * 2, 60)
	_btn("reroll", rr, "다시 뽑기 (골드 %d)" % int(game.cfg["reroll_cost"]), int(game.run["gold"]) >= int(game.cfg["reroll_cost"]), COL_BTN)

# ───────────── 전투 화면 ─────────────

func _draw_battle_ui() -> void:
	var w := view_size.x
	var frac: float = sim.village_hp / sim.village_max
	var bar := Rect2(w / 2 - 200, 190, 400, 22)
	draw_rect(bar, Color(0, 0, 0, 0.5))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * frac, bar.size.y)), COL_GOOD if frac > 0.4 else COL_DANGER)
	_text_c("마을 %d / %d" % [int(ceil(sim.village_hp)), int(sim.village_max)], bar.get_center(), 18, Color.WHITE)
	_text_c("처치 %d / %d" % [sim.kills, sim.total], Vector2(w / 2, 232), 20, COL_SUB)
	_btn("speed", Rect2(w - 150, view_size.y - 100, 126, 72), "x%d 배속" % int(speed), true, COL_PANEL, false, 22)

# ───────────── 결과 오버레이 ─────────────

func _draw_result() -> void:
	var w := view_size.x
	var h := view_size.y
	draw_rect(Rect2(Vector2.ZERO, view_size), Color(0, 0, 0, 0.6))
	var r := Rect2(60, h * 0.28, w - 120, 420)
	_box(r, COL_PANEL, 24, Color("#4b5563"), 2)
	var cx := w / 2
	if result["won"]:
		_text_c("스테이지 %d 클리어!" % int(result["stage"]), Vector2(cx, r.position.y + 70), 36, COL_GOOD.lightened(0.3))
		_text_c("골드 +%d" % int(result["income"]), Vector2(cx, r.position.y + 150), 28, COL_GOLD)
		_text_c("이자 +%d" % int(result["interest"]), Vector2(cx, r.position.y + 195), 24, COL_SUB)
		if result["life_up"]:
			_text_c("보스 격파! 기회 +1", Vector2(cx, r.position.y + 245), 26, Color("#f87171"))
		_btn("next", Rect2(r.position.x + 40, r.end.y - 110, r.size.x - 80, 80), "다음 스테이지", true, COL_GOOD, true, 30)
	else:
		_text_c("막지 못했어요", Vector2(cx, r.position.y + 70), 36, Color("#f87171"))
		var lives := int(result["lives"])
		if lives > 0:
			_text_c("남은 기회 %d" % lives, Vector2(cx, r.position.y + 160), 28, COL_TEXT)
			_text_c("같은 스테이지에 다시 도전합니다", Vector2(cx, r.position.y + 210), 22, COL_SUB)
			_btn("retry", Rect2(r.position.x + 40, r.end.y - 110, r.size.x - 80, 80), "재도전", true, COL_BTN, true, 30)
		else:
			_text_c("기회를 모두 사용했어요", Vector2(cx, r.position.y + 160), 28, COL_TEXT)
			_text_c("스테이지 %d까지 클리어 → 환생합니다" % int(game.run["cleared"]), Vector2(cx, r.position.y + 210), 22, COL_SUB)
			_btn("to_rebirth", Rect2(r.position.x + 40, r.end.y - 110, r.size.x - 80, 80), "환생하기", true, COL_DANGER, true, 30)

# ───────────── 조합표 ─────────────

func _draw_recipes() -> void:
	var w := view_size.x
	var h := view_size.y
	draw_rect(Rect2(Vector2.ZERO, view_size), Color(0, 0, 0, 0.65))
	var r := Rect2(40, h * 0.2, w - 80, h * 0.56)
	_box(r, COL_PANEL, 24, Color("#4b5563"), 2)
	_text_c("조합표", Vector2(w / 2, r.position.y + 44), 32, COL_TEXT)
	_text_c("조합할 유닛을 선택하고 짝을 누르세요", Vector2(w / 2, r.position.y + 84), 20, COL_SUB)
	var y := r.position.y + 150
	for rc in game.recipes:
		var ua: Dictionary = game.units[rc["a"]]
		var ub: Dictionary = game.units[rc["b"]]
		var ur: Dictionary = game.units[rc["result"]]
		_text_c("%s + %s" % [ua["name"], ub["name"]], Vector2(w / 2, y), 24, COL_TEXT)
		_text_c("→ %s : %s" % [ur["name"], ur["desc"]], Vector2(w / 2, y + 34), 19, COL_GOLD)
		y += 110
	_text_c("같은 유닛 3개를 모으면 자동으로 ★ 상승", Vector2(w / 2, r.end.y - 100), 20, COL_SUB)
	_btn("recipes_close", Rect2(r.position.x + 40, r.end.y - 80, r.size.x - 80, 60), "닫기", true, COL_BTN, true)

# ───────────── 환생 화면 ─────────────

func _draw_rebirth() -> void:
	var w := view_size.x
	var h := view_size.y
	_text_c("환생", Vector2(w / 2, 110), 48, COL_TEXT)
	_text_c("스테이지 %d까지 클리어" % int(game.run["cleared"]), Vector2(w / 2, 180), 26, COL_SUB)
	_text_c("획득 포인트 +%d" % int(game.run["last_points"]), Vector2(w / 2, 230), 30, COL_GOLD)
	_text_c("보유 포인트 %d  ·  최고 기록 %d  ·  환생 %d회" % [int(game.meta["points"]), int(game.meta["best_stage"]), int(game.meta["rebirths"])], Vector2(w / 2, 285), 22, COL_TEXT)
	var y := 340.0
	for key in ["atk", "gold", "start", "hp"]:
		var u: Dictionary = game.cfg["upgrades"][key]
		var lvl: int = game.upg_level(key)
		var cur := _upg_text(key, lvl)
		var nxt := _upg_text(key, lvl + 1)
		var row := Rect2(30, y, w - 60, 130)
		_box(row, COL_PANEL, 18)
		_text("%s  Lv.%d" % [u["name"], lvl], Vector2(54, y + 46), 28, COL_TEXT)
		_text("%s → %s" % [cur, nxt], Vector2(54, y + 92), 22, COL_SUB)
		var cost: int = game.upg_cost(key)
		_btn("upg:" + key, Rect2(w - 230, y + 25, 180, 80), "강화 %d" % cost, int(game.meta["points"]) >= cost, COL_BTN, true, 26)
		y += 146.0
	_btn("newlife", Rect2(30, h - 130, w - 60, 90), "새 생애 시작", true, COL_GOOD, true, 32)

func _upg_text(key: String, lvl: int) -> String:
	var u: Dictionary = game.cfg["upgrades"][key]
	var v: float = lvl * float(u["per"])
	if u["kind"] == "percent":
		return "+%d%%" % int(round(v * 100.0))
	return "+%d" % int(round(v))

# ───────────────────────── 데모(스크린샷/점검용) ─────────────────────────
# 실행: Godot --path . -- --demo   (자동으로 유닛을 사서 전투를 시작한다)

func _demo_setup() -> void:
	game.use_save = false  # 실제 저장 데이터를 건드리지 않는다
	game.new_run()
	game.run["gold"] = 40
	game.run["stage"] = 6
	var picks := ["fire_knight", "fire_mage", "water_archer", "water_priest", "forest_ranger", "forest_sage", "fire_knight", "water_archer"]
	for i in picks.size():
		game.slots()[i + 1] = {"id": picks[i], "star": 1}
	game.slots()[4]["star"] = 2
	_start_prep()
	if "--demo-rebirth" in OS.get_cmdline_user_args():
		game.run["cleared"] = 12
		game.meta["points"] = 6
		game.do_rebirth(true)
		phase = Phase.REBIRTH
		return
	selected = 2
	speed = 3.0 if "--demo-fast" in OS.get_cmdline_user_args() else 1.0
	var t := get_tree().create_timer(1.0)
	t.timeout.connect(_start_battle)
