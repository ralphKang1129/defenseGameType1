extends Node2D
# 게임 화면: 입력, 단계(시작/준비/전투/결과/환생) 진행, 모든 그리기를 담당한다.
# 규칙은 core/rules.gd, 상태는 core/game_state.gd, 전투 계산은 battle_sim.gd, 그림은 assets/ 의 스프라이트.

const GameState := preload("res://scripts/core/game_state.gd")
const Rules := preload("res://scripts/core/rules.gd")
const Sim := preload("res://scripts/battle/battle_sim.gd")
const Art := preload("res://scripts/ui/art.gd")
const Sfx := preload("res://scripts/ui/sfx.gd")
const FONT := preload("res://fonts/NotoSansKR.ttf")  # 웹에서는 시스템 폰트가 없어 한글 폰트를 직접 넣어야 함

const VILLAGE_RADIUS := 70.0
const SLOT_RADIUS := 36.0

const COL_BG := Color("#111827")
const COL_RING := Color("#1f2937")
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

enum Phase { TITLE, PREP, BATTLE, RESULT, REBIRTH }

const TAB_NAMES := {"upg": "강화", "slots": "자리", "units": "유닛", "enemies": "적", "recipes": "조합"}
const TUTORIAL: Array = [
	["수호의 원에 오신 걸 환영해요!", "마을을 지키는 자동 전투 디펜스예요."],
	["마을을 눌러 유닛을 뽑으세요.", "뽑은 유닛은 둘레의 빈 칸에 자동 배치돼요."],
	["유닛을 누른 뒤 다른 칸을 누르면 이동·교환해요.", "같은 유닛 3개는 자동으로 ★이 올라요."],
	["서로 다른 유닛은 '조합'으로 더 강해져요.", "유닛을 고르면 짝이 되는 칸이 금색으로 빛나요."],
	["같은 속성끼리 모으면 시너지가 생겨요.", "양옆 이웃에 따라 효과가 달라지니 위치도 고민해 보세요."],
	["빨간 ! 방향에서 적이 몰려와요.", "준비를 마치면 '전투 시작'을 누르세요."],
	["기회 3번을 모두 쓰면 환생해요.", "환생 포인트로 영구 강화를 사서 더 멀리 가세요!"],
]

var game
var sfx
var phase: int = Phase.TITLE
var sim
var wave: Dictionary = {}

var view_size := Vector2(720, 1280)
var center := Vector2.ZERO
var ring_radius := 0.0
var slot_positions: Array = []

var selected := -1
var inv_sel := -1
var shop_open := true
var prep_left := 0.0
var speed := 1.0
var toast := ""
var toast_t := 0.0
var result: Dictionary = {}
var reward_sel := -1
var show_codex := false
var show_settings := false
var tut_step := -1
var tab_id := "upg"      # 환생 화면/도감 탭
var grid_sel := ""       # 도감에서 선택한 유닛
var slot_sel := -1       # 환생 화면의 자리 강화 선택
var new_confirm_t := 0.0
var rebirth_arm_t := 0.0
var anim := 0.0
var last_shot_sfx := 0.0

var buttons: Array = []
var styles: Dictionary = {}

func _ready() -> void:
	game = GameState.new(not ("--nosave" in OS.get_cmdline_user_args()))  # --nosave: 저장 데이터를 읽고 쓰지 않음(테스트용)
	sfx = Sfx.new()
	add_child(sfx)
	_apply_settings()
	speed = float(game.meta["settings"]["speed"])
	get_viewport().size_changed.connect(_layout)
	_layout()
	phase = Phase.TITLE
	sfx.play_bgm("bgm_prep")
	if "--demo" in OS.get_cmdline_user_args():
		_demo_setup()

func _exit_tree() -> void:
	Art.clear()  # 종료 시 텍스처 참조를 놓아 리소스 누수 경고를 막는다

func _apply_settings() -> void:
	sfx.apply_settings(bool(game.meta["settings"]["sound"]), bool(game.meta["settings"]["music"]))

func _layout() -> void:
	view_size = get_viewport_rect().size
	center = Vector2(view_size.x / 2, view_size.y * 0.40)
	ring_radius = minf(view_size.x * 0.34, view_size.y * 0.2)
	slot_positions = Rules.slot_positions(center, ring_radius, int(game.cfg["slot_count"]))
	queue_redraw()

# ───────────────────────── 진행 ─────────────────────────

func _continue_game() -> void:
	if game.run["screen"] == "rebirth":
		_enter_rebirth()
	else:
		_start_prep()
		if not bool(game.meta["tutorial_done"]):
			tut_step = 0

func _start_prep() -> void:
	phase = Phase.PREP
	selected = -1
	inv_sel = -1
	reward_sel = -1
	shop_open = true
	prep_left = float(game.cfg["prep_time"])
	wave = game.wave_for(int(game.run["stage"]))
	game.run["screen"] = "prep"
	game.save()
	sfx.play_bgm("bgm_prep")

func _start_battle() -> void:
	selected = -1
	inv_sel = -1
	sim = Sim.new()
	sim.setup({
		"cfg": game.cfg, "enemy_defs": game.enemies, "boss_defs": game.bosses, "unit_defs": game.units,
		"items": game.items, "slots": game.slots(), "slot_items": game.run["slot_items"], "perm": game.perm_mults(),
		"slot_pos": slot_positions, "center": center, "village_radius": VILLAGE_RADIUS,
		"bounds": Rect2(Vector2.ZERO, view_size), "wave": wave,
		"village_hp": game.village_hp(), "atk_mult": game.atk_mult(),
	})
	game.mark_wave_enemies(wave)
	phase = Phase.BATTLE
	sfx.play_bgm("bgm_battle")
	if wave["boss"]:
		sfx.play("boss")
		_say("보스 등장! %s" % game.boss_def(wave["boss_id"])["name"])

func _end_battle() -> void:
	phase = Phase.RESULT
	reward_sel = -1
	game.add_kills(sim.kills)
	if sim.won:
		result = game.settle_win(int(sim.bonus_gold))
		result["won"] = true
		sfx.play("win")
	else:
		result = {"won": false, "stage": int(game.run["stage"]), "lives": game.settle_fail()}
		sfx.play("lose")
	sfx.play_bgm("bgm_prep")

func _enter_rebirth() -> void:
	phase = Phase.REBIRTH
	tab_id = "upg"
	grid_sel = ""
	slot_sel = -1
	sfx.play("rebirth")
	sfx.play_bgm("bgm_prep")

func _say(msg: String) -> void:
	toast = msg
	toast_t = 2.4

func _process(delta: float) -> void:
	anim += delta
	toast_t = maxf(0.0, toast_t - delta)
	rebirth_arm_t = maxf(0.0, rebirth_arm_t - delta)
	new_confirm_t = maxf(0.0, new_confirm_t - delta)
	if phase == Phase.PREP:
		if not _overlay_active():
			prep_left -= delta
			if prep_left <= 0.0:
				_start_battle()
	elif phase == Phase.BATTLE:
		var remain := delta * speed
		while remain > 0.0 and not sim.finished:
			var dt := minf(remain, 0.05)
			sim.step(dt)
			remain -= dt
		_handle_sim_events()
		if sim.finished:
			_end_battle()
	queue_redraw()

func _handle_sim_events() -> void:
	for ev in sim.events:
		match ev:
			"kill":
				sfx.play("kill", -8.0, 0.05)
			"village_hit":
				sfx.play("village_hit")
			"seal":
				sfx.play("seal")
				_say("마녀가 유닛을 봉인했어요!")
			"shield":
				sfx.play("shield", -6.0, 0.3)
			"summon":
				_say("소환사가 부하를 불렀어요!")
			"split":
				_say("분열했어요!")
	sim.events.clear()
	if not sim.shots.is_empty() and anim - last_shot_sfx > 0.11:
		last_shot_sfx = anim
		sfx.play("shoot", -14.0)

# ───────────────────────── 입력 ─────────────────────────

# emulate_mouse_from_touch 가 켜져 있어 터치도 마우스 이벤트로 들어온다.
# 터치 이벤트까지 처리하면 한 번 탭이 두 번 처리되므로 마우스만 다룬다.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_on_tap(event.position)

func _choice_pending() -> bool:
	return phase == Phase.PREP and not game.run["start_choices"].is_empty()

func _overlay_active() -> bool:
	return phase == Phase.TITLE or phase == Phase.RESULT or phase == Phase.REBIRTH or show_codex or show_settings or tut_step >= 0 or _choice_pending()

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
		inv_sel = -1
		sfx.play("click")
	else:
		selected = -1
		inv_sel = -1

func _slot_at(pos: Vector2) -> int:
	for i in slot_positions.size():
		if pos.distance_to(slot_positions[i]) <= SLOT_RADIUS + 8.0:
			return i
	return -1

func _on_slot_tap(i: int) -> void:
	var s: Array = game.slots()
	if inv_sel >= 0:
		var msg: String = game.equip(inv_sel, i)
		if msg != "":
			_say(msg)
		else:
			sfx.play("buy")
		inv_sel = -1
		return
	if selected < 0:
		if s[i] != null or str(game.run["slot_items"][i]) != "":
			selected = i
			sfx.play("click")
		return
	if selected == i:
		selected = -1
		return
	var r: Dictionary = game.move_or_combine(selected, i)
	if r["kind"] == "combine":
		_say("조합! → %s" % game.units[r["result"]]["name"])
		sfx.play("combine")
	elif r["kind"] != "none":
		sfx.play("click")
	_report_merges(r["merges"])
	selected = -1 if r["kind"] != "none" else selected

func _report_merges(merges: Array) -> void:
	for m in merges:
		if m.has("freed"):
			continue
		_say("%s ★%d 합치기!" % [game.units[m["id"]]["name"], int(m["star"])])
		sfx.play("merge")

func _on_button(id: String) -> void:
	if not (id.begins_with("buy:") or id == "reroll"):
		sfx.play("click")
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
			sfx.play("buy")
			_report_merges(r["merges"])
	elif id == "sell":
		if selected >= 0 and game.slots()[selected] != null:
			game.sell(selected)
			selected = -1
	elif id == "unequip":
		if selected >= 0 and game.unequip_all(selected):
			_say("아이템을 인벤토리로 돌려놨어요")
		else:
			_say("해제할 아이템이 없어요")
	elif id.begins_with("inv:"):
		var k := int(id.substr(4))
		inv_sel = -1 if inv_sel == k else k
		selected = -1
	elif id == "speed":
		speed = 1.0 if speed >= 3.0 else speed + 1.0
	elif id == "rebirth":
		if rebirth_arm_t > 0.0:
			game.do_rebirth(true)
			_enter_rebirth()
			rebirth_arm_t = 0.0
		else:
			rebirth_arm_t = 3.0
			_say("한 번 더 누르면 환생합니다 (+%d 포인트)" % game.rebirth_points(true))
	elif id == "next" or id == "retry":
		_start_prep()
	elif id == "to_rebirth":
		game.do_rebirth(false)
		_enter_rebirth()
	elif id.begins_with("reward:"):
		reward_sel = int(id.substr(7))
	elif id == "reward_ok":
		if reward_sel >= 0:
			var rid: String = game.run["reward"][reward_sel]
			game.take_reward(reward_sel)
			result["picked"] = rid
			reward_sel = -1
			sfx.play("reward")
	elif id.begins_with("choice:"):
		game.pick_start_choice(int(id.substr(7)))
		sfx.play("reward")
		game.save()
	elif id == "codex" or id == "recipes":
		show_codex = true
		tab_id = "units" if id == "codex" else "recipes"
		grid_sel = ""
	elif id == "codex_close":
		show_codex = false
	elif id.begins_with("tab:"):
		tab_id = id.substr(4)
		grid_sel = ""
	elif id.begins_with("sel:"):
		grid_sel = id.substr(4)
	elif id == "unlock":
		if game.buy_unlock(grid_sel):
			_say("%s 해금!" % game.units[grid_sel]["name"])
			sfx.play("reward")
		else:
			_say("포인트가 부족해요")
	elif id == "unit_buy":
		if game.buy_unit_lv(grid_sel):
			sfx.play("buy")
		else:
			_say("포인트가 부족하거나 최대 단계예요")
	elif id.begins_with("slot:"):
		slot_sel = int(id.substr(5))
	elif id == "slot_buy":
		if slot_sel >= 0 and game.buy_slot_lv(slot_sel):
			sfx.play("buy")
		else:
			_say("포인트가 부족하거나 최대 단계예요")
	elif id.begins_with("upg:"):
		if game.buy_upgrade(id.substr(4)):
			sfx.play("buy")
		else:
			_say("포인트가 부족하거나 최대 단계예요")
	elif id == "trial_up":
		game.set_trial(int(game.meta["trial"]) + 1)
	elif id == "trial_down":
		game.set_trial(int(game.meta["trial"]) - 1)
	elif id == "newlife":
		game.new_run()
		_start_prep()
	elif id == "continue":
		_continue_game()
	elif id == "newgame":
		if new_confirm_t > 0.0:
			game.wipe_save()
			new_confirm_t = 0.0
			_start_prep()
			tut_step = 0
		else:
			new_confirm_t = 3.0
			_say("저장된 진행이 모두 사라져요. 한 번 더 누르면 시작합니다")
	elif id == "settings":
		show_settings = true
	elif id == "settings_close":
		show_settings = false
		game.save()
	elif id == "tog:sound":
		game.meta["settings"]["sound"] = not bool(game.meta["settings"]["sound"])
		_apply_settings()
	elif id == "tog:music":
		game.meta["settings"]["music"] = not bool(game.meta["settings"]["music"])
		_apply_settings()
	elif id == "tog:speed":
		var sp := int(game.meta["settings"]["speed"]) % 3 + 1
		game.meta["settings"]["speed"] = sp
		speed = float(sp)
	elif id == "tut_next":
		tut_step += 1
		if tut_step >= TUTORIAL.size():
			_finish_tutorial()
	elif id == "tut_skip":
		_finish_tutorial()

func _finish_tutorial() -> void:
	tut_step = -1
	game.meta["tutorial_done"] = true
	game.save()

# ───────────────────────── 그리기 도구 ─────────────────────────

func _text(txt: String, pos: Vector2, size: int, col: Color, width: float = -1.0, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(FONT, pos, txt, align, width, size, col)

func _text_c(txt: String, c: Vector2, size: int, col: Color) -> void:
	draw_string(FONT, Vector2(c.x - 400.0, c.y + size * 0.35), txt, HORIZONTAL_ALIGNMENT_CENTER, 800.0, size, col)

func _lines_c(lines: Array, c: Vector2, size: int, col: Color, gap: float) -> void:
	var y := c.y - (lines.size() - 1) * gap * 0.5
	for ln in lines:
		_text_c(ln, Vector2(c.x, y), size, col)
		y += gap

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

func _dim(alpha: float = 0.65) -> void:
	draw_rect(Rect2(Vector2.ZERO, view_size), Color(0, 0, 0, alpha))

# 스프라이트가 없으면 도형+글자로 대체한다
func _unit_icon(id: String, c: Vector2, size: float, mod: Color = Color.WHITE) -> void:
	var t: Texture2D = Art.unit(id)
	if t != null:
		draw_texture_rect(t, Rect2(c - Vector2(size / 2, size * 0.58), Vector2(size, size)), false, mod)
	else:
		draw_circle(c, size * 0.38, _el_color(id).darkened(0.35))
		_text_c(game.units[id]["glyph"], c, int(size * 0.34), Color.WHITE)

func _item_icon(id: String, c: Vector2, size: float) -> void:
	var t: Texture2D = Art.item(id)
	if t != null:
		draw_texture_rect(t, Rect2(c - Vector2(size, size) / 2, Vector2(size, size)), false)
	else:
		draw_circle(c, size * 0.45, Color("#7c5a2a"))
		_text_c(game.items[id]["name"].substr(0, 1), c, int(size * 0.4), Color.WHITE)

# ───────────────────────── 그리기 ─────────────────────────

func _draw() -> void:
	buttons.clear()
	_draw_backdrop()
	if phase == Phase.TITLE:
		_draw_title()
	elif phase == Phase.REBIRTH:
		_draw_rebirth()
	else:
		var buffs: Array = Rules.compute_buffs(game.slots(), game.units, game.cfg, game.run["slot_items"], game.items)
		_draw_field(buffs)
		_draw_hud()
		if phase == Phase.PREP:
			_draw_prep_ui(buffs)
		elif phase == Phase.BATTLE:
			_draw_battle_ui()
		elif phase == Phase.RESULT:
			_draw_result()
		if _choice_pending():
			_draw_choice()
	if show_codex:
		_draw_codex_modal()
	if show_settings:
		_draw_settings()
	if tut_step >= 0:
		_draw_tutorial()
	_draw_toast()

func _draw_backdrop() -> void:
	var bg: Texture2D = Art.env("bg")
	if bg == null:
		draw_rect(Rect2(Vector2.ZERO, view_size), COL_BG)
		return
	# 화면을 꽉 채우도록(cover) 그린다
	var s := maxf(view_size.x / bg.get_width(), view_size.y / bg.get_height())
	var sz := Vector2(bg.get_width(), bg.get_height()) * s
	draw_texture_rect(bg, Rect2((view_size - sz) / 2, sz), false)

func _draw_ground_and_village(c: Vector2, r: float) -> void:
	var g: Texture2D = Art.env("ground")
	if g != null:
		var sz := r * 2.0 * (320.0 / 250.0)
		draw_texture_rect(g, Rect2(c - Vector2(sz, sz) / 2, Vector2(sz, sz)), false)
	else:
		draw_arc(c, r, 0, TAU, 96, COL_RING, 3.0)
	var v: Texture2D = Art.env("village")
	if v != null:
		var vs := VILLAGE_RADIUS * 3.2
		draw_texture_rect(v, Rect2(c - Vector2(vs / 2, vs * 0.62), Vector2(vs, vs)), false)
	else:
		draw_circle(c, VILLAGE_RADIUS, Color("#b45309"))
		_text_c("마을", c, 24, COL_TEXT)

func _draw_field(buffs: Array) -> void:
	_draw_ground_and_village(center, ring_radius)
	# 적 진입 방향 예고
	if not wave.is_empty():
		for a in wave["angles"]:
			var p := Rules.edge_point(center, Rect2(Vector2.ZERO, view_size), float(a), -34.0)
			draw_line(p, center + Vector2.from_angle(float(a)) * (ring_radius + 70.0), Color(0.97, 0.44, 0.44, 0.22), 6.0)
			draw_circle(p, 20, COL_DANGER)
			_text_c("!", p, 26, Color.WHITE)
			var rp := center + Vector2.from_angle(float(a)) * (ring_radius + SLOT_RADIUS + 26.0)
			draw_circle(rp, 14, COL_DANGER)
			_text_c("!", rp, 20, Color.WHITE)
	# 선택 유닛의 사거리
	if phase == Phase.PREP and selected >= 0 and game.slots()[selected] != null:
		var su: Dictionary = game.slots()[selected]
		var rng := float(game.units[su["id"]]["range"]) * float(buffs[selected]["range"])
		draw_arc(slot_positions[selected], rng, 0, TAU, 96, Color(0.38, 0.65, 0.98, 0.35), 3.0)
	# 칸과 유닛
	var partner_of := ""
	if phase == Phase.PREP and selected >= 0 and game.slots()[selected] != null:
		partner_of = game.slots()[selected]["id"]
	var slot_tex: Texture2D = Art.env("slot")
	var sim_units: Dictionary = {}
	if sim != null and (phase == Phase.BATTLE or phase == Phase.RESULT):
		for su2 in sim.units:
			sim_units[su2["slot"]] = su2
	for i in slot_positions.size():
		var p: Vector2 = slot_positions[i]
		var u: Variant = game.slots()[i]
		if slot_tex != null:
			draw_texture_rect(slot_tex, Rect2(p - Vector2(46, 46), Vector2(92, 92)), false)
		else:
			draw_circle(p, SLOT_RADIUS, COL_SLOT)
		var sitem := str(game.run["slot_items"][i])
		if sitem != "":
			draw_arc(p, SLOT_RADIUS + 3, 0, TAU, 32, Color("#fbbf24"), 3.0)
		if u == null:
			_text_c(str(i + 1), p, 18, Color(1, 1, 1, 0.28))
		else:
			var su3: Variant = sim_units.get(i)
			_draw_unit(p, u, i, su3)
			if partner_of != "" and i != selected and Rules.find_recipe(partner_of, u["id"], game.recipes) != "":
				draw_arc(p, SLOT_RADIUS + 7, 0, TAU, 32, COL_RECIPE, 4.0)
		if sitem != "":
			_item_icon(sitem, p + Vector2(-27, 27), 30.0)
		if u != null and str(u.get("item", "")) != "":
			_item_icon(u["item"], p + Vector2(27, 27), 30.0)
		if inv_sel >= 0 and phase == Phase.PREP:
			draw_arc(p, SLOT_RADIUS + 5, 0, TAU, 32, Color(1, 1, 1, 0.35 + 0.25 * sin(anim * 6.0)), 3.0)
		if phase == Phase.PREP and i == selected:
			draw_arc(p, SLOT_RADIUS + 5, 0, TAU, 32, COL_SELECT, 5.0)
	# 전투 중: 적, 발사 효과
	if sim != null and (phase == Phase.BATTLE or phase == Phase.RESULT):
		_draw_battle_entities()

func _draw_unit(p: Vector2, u: Dictionary, i: int, su: Variant) -> void:
	var col := _el_color(u["id"])
	var d: Dictionary = game.units[u["id"]]
	draw_circle(p + Vector2(0, 14), 30, Color(col.r, col.g, col.b, 0.22))
	var bob := sin(anim * 3.0 + i * 0.9) * 1.8
	var sc := 1.0
	var mod := Color.WHITE
	if su != null:
		sc = 1.0 + 0.16 * float(su["flash"]) / 0.18
		if float(su["sealed"]) > 0.0:
			mod = Color(0.55, 0.6, 0.75)
	var size := 92.0 * sc
	_unit_icon(u["id"], p + Vector2(0, bob + 4), size, mod)
	if su != null and float(su["sealed"]) > 0.0:
		draw_arc(p, SLOT_RADIUS + 2, 0, TAU, 24, Color("#a5f3fc"), 3.0)
		_text_c("봉인", p + Vector2(0, -2), 16, Color("#a5f3fc"))
	if int(d["tier"]) >= 2:
		draw_arc(p, SLOT_RADIUS - 1, 0, TAU, 32, Color(1, 1, 1, 0.55), 2.0)
	_text_c("★".repeat(int(u["star"])), p + Vector2(0, -SLOT_RADIUS - 6), 15, COL_GOLD)

func _draw_battle_entities() -> void:
	for s in sim.shots:
		var al: float = clampf(float(s["ttl"]) / 0.15, 0.0, 1.0)
		var c: Color = s["col"]
		if float(s["ring"]) > 0.0:
			draw_arc(s["a"], float(s["ring"]), 0, TAU, 32, Color(c.r, c.g, c.b, al * 0.7), 3.0)
		else:
			draw_line(s["a"], s["b"], Color(c.r, c.g, c.b, al), 3.0)
	for e in sim.enemies:
		_draw_enemy(e)
	for f in sim.fx:
		var k: float = 1.0 - float(f["ttl"]) / float(f["max"])
		var c2: Color = f["col"]
		draw_circle(f["pos"], float(f["r"]) * (1.0 + k * 1.2), Color(c2.r, c2.g, c2.b, 0.45 * (1.0 - k)))
		draw_arc(f["pos"], float(f["r"]) * (1.0 + k * 1.8), 0, TAU, 24, Color(1, 1, 1, 0.6 * (1.0 - k)), 2.0)

func _draw_enemy(e: Dictionary) -> void:
	var r := float(e["radius"])
	var pos: Vector2 = e["pos"]
	var mod := Color.WHITE
	if float(e["slow_t"]) > 0.0:
		mod = Color(0.65, 0.85, 1.25)
	if float(e["hit"]) > 0.0:
		mod = Color(2.0, 2.0, 2.0)
	var t: Texture2D = Art.enemy(e["type"], e["boss_id"])
	var wob := 1.0 + 0.05 * sin(anim * 9.0 + float(e["uid"]))
	if t != null:
		var sz := r * (4.6 if e["boss"] != null else 4.4)
		var rect := Rect2(pos - Vector2(sz * 0.5, sz * 0.62), Vector2(sz, sz * wob))
		draw_texture_rect(t, rect, false, mod)
	else:
		draw_circle(pos, r, (e["color"] as Color) * mod)
	if float(e["shield_t"]) > 0.0:
		draw_arc(pos, r + 8, 0, TAU, 32, Color(0.5, 0.85, 1.0, 0.8), 4.0)
	if float(e["hp"]) < float(e["max"]):
		var w := maxf(r * 2.0, 30.0)
		var bp: Vector2 = pos + Vector2(-w / 2, -r * 1.7)
		draw_rect(Rect2(bp, Vector2(w, 5)), Color(0, 0, 0, 0.65))
		draw_rect(Rect2(bp, Vector2(w * float(e["hp"]) / float(e["max"]), 5)), Color("#4ade80"))

func _draw_hud() -> void:
	var y := 52.0
	_text("스테이지 %d" % int(game.run["stage"]), Vector2(24, y), 30, COL_TEXT)
	_text_c("골드 %d" % int(game.run["gold"]), Vector2(view_size.x / 2, y - 10), 30, COL_GOLD)
	var hearts := ""
	for i in int(game.cfg["max_lives"]):
		hearts += "♥" if i < int(game.run["lives"]) else "♡"
	_text(hearts, Vector2(24, y), 30, Color("#f87171"), view_size.x - 48.0, HORIZONTAL_ALIGNMENT_RIGHT)
	if int(game.run["trial"]) > 0:
		_text("시련 %d" % int(game.run["trial"]), Vector2(24, y + 26), 18, Color("#fb923c"))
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
		var r := Rect2(view_size.x / 2 - 320, 150, 640, 44)
		_box(r, Color(0, 0, 0, 0.7 * a), 12)
		_text_c(toast, r.get_center(), 21, Color(0.98, 0.85, 0.3, a))

# ───────────── 시작 화면 ─────────────

func _draw_title() -> void:
	var w := view_size.x
	var h := view_size.y
	var c := Vector2(w / 2, h * 0.405)
	_draw_ground_and_village(c, minf(w * 0.34, 250.0))
	# 유닛들이 링 둘레에서 가볍게 움직인다
	var show: Array = ["fire_knight", "water_archer", "forest_ranger", "fire_mage", "water_priest", "forest_sage"]
	for i in show.size():
		var a := -PI / 2 + TAU * i / show.size() + sin(anim * 0.6) * 0.04
		_unit_icon(show[i], c + Vector2.from_angle(a) * minf(w * 0.34, 250.0), 92.0)
	_text_c(str(game.cfg["title"]), Vector2(w / 2, h * 0.11), 64, COL_TEXT)
	_text_c("마을을 지키고, 환생하며 강해지는 디펜스", Vector2(w / 2, h * 0.11 + 56), 22, COL_SUB)
	var by := h * 0.69
	_btn("continue", Rect2(80, by, w - 160, 88), "이어하기" if int(game.run["cleared"]) > 0 or int(game.meta["rebirths"]) > 0 else "시작하기", true, COL_GOOD, true, 32)
	_btn("newgame", Rect2(80, by + 104, w - 160, 72), "정말 처음부터?" if new_confirm_t > 0.0 else "새로 시작", true, COL_DANGER if new_confirm_t > 0.0 else COL_PANEL, true, 26)
	_btn("settings", Rect2(80, by + 192, w - 160, 72), "설정", true, COL_PANEL, true, 26)
	_text_c("최고 기록 스테이지 %d  ·  환생 %d회  ·  총 처치 %d" % [int(game.meta["best_stage"]), int(game.meta["rebirths"]), int(game.meta["stats"]["kills"])], Vector2(w / 2, h - 50), 20, COL_SUB)

func _draw_settings() -> void:
	var w := view_size.x
	_dim(0.75)
	var r := Rect2(50, view_size.y * 0.25, w - 100, 520)
	_box(r, COL_PANEL, 24, Color("#4b5563"), 2)
	_text_c("설정", Vector2(w / 2, r.position.y + 54), 36, COL_TEXT)
	var s: Dictionary = game.meta["settings"]
	_btn("tog:sound", Rect2(r.position.x + 40, r.position.y + 110, r.size.x - 80, 72), "효과음  %s" % ("켜짐" if bool(s["sound"]) else "꺼짐"), true, COL_BTN if bool(s["sound"]) else COL_BTN_OFF, true)
	_btn("tog:music", Rect2(r.position.x + 40, r.position.y + 200, r.size.x - 80, 72), "배경음  %s" % ("켜짐" if bool(s["music"]) else "꺼짐"), true, COL_BTN if bool(s["music"]) else COL_BTN_OFF, true)
	_btn("tog:speed", Rect2(r.position.x + 40, r.position.y + 290, r.size.x - 80, 72), "전투 기본 배속  x%d" % int(s["speed"]), true, COL_BTN, true)
	_btn("settings_close", Rect2(r.position.x + 40, r.end.y - 100, r.size.x - 80, 72), "닫기", true, COL_GOOD, true)

# ───────────── 튜토리얼 / 시작 보너스 ─────────────

func _draw_tutorial() -> void:
	var w := view_size.x
	_dim(0.7)
	var r := Rect2(40, view_size.y * 0.3, w - 80, 380)
	_box(r, COL_PANEL, 24, Color("#4b5563"), 2)
	_text_c("안내 %d / %d" % [tut_step + 1, TUTORIAL.size()], Vector2(w / 2, r.position.y + 44), 22, COL_SUB)
	_lines_c(TUTORIAL[tut_step], Vector2(w / 2, r.position.y + 170), 26, COL_TEXT, 54.0)
	var last: bool = tut_step >= TUTORIAL.size() - 1
	_btn("tut_next", Rect2(r.position.x + 40, r.end.y - 160, r.size.x - 80, 72), "시작하기" if last else "다음", true, COL_GOOD, true, 28)
	if not last:
		_btn("tut_skip", Rect2(r.position.x + 40, r.end.y - 78, r.size.x - 80, 56), "건너뛰기", true, COL_PANEL, true, 22)

func _draw_choice() -> void:
	var w := view_size.x
	_dim(0.75)
	var r := Rect2(40, view_size.y * 0.2, w - 80, 640)
	_box(r, COL_PANEL, 24, Color("#4b5563"), 2)
	_text_c("새 생애의 시작 보너스", Vector2(w / 2, r.position.y + 50), 32, COL_TEXT)
	_text_c("하나를 골라 주세요", Vector2(w / 2, r.position.y + 92), 20, COL_SUB)
	var y := r.position.y + 130.0
	var i := 0
	for c in game.run["start_choices"]:
		var cr := Rect2(r.position.x + 24, y, r.size.x - 48, 138)
		_box(cr, COL_BTN_OFF, 16, COL_GOLD, 2)
		var txt: Array = game.choice_text(c)
		if c["kind"] == "item":
			_item_icon(c["id"], cr.position + Vector2(66, 69), 80.0)
		elif c["kind"] == "star2" or c["kind"] == "legacy":
			_unit_icon(c["id"], cr.position + Vector2(66, 82), 96.0)
		else:
			draw_circle(cr.position + Vector2(66, 69), 34, COL_GOLD.darkened(0.2))
			_text_c("+", cr.position + Vector2(66, 69), 40, Color.WHITE)
		_text(txt[0], Vector2(cr.position.x + 130, cr.position.y + 58), 26, COL_TEXT)
		_text(txt[1], Vector2(cr.position.x + 130, cr.position.y + 98), 18, COL_SUB)
		buttons.append({"id": "choice:%d" % i, "rect": cr, "modal": true})
		y += 154.0
		i += 1

# ───────────── 준비 화면 ─────────────

func _draw_prep_ui(buffs: Array) -> void:
	var w := view_size.x
	var h := view_size.y
	_text_c("준비 %d초" % int(ceil(maxf(prep_left, 0.0))), Vector2(w / 2, 214), 22, COL_SUB)
	if wave["boss"]:
		var bd: Dictionary = game.boss_def(wave["boss_id"])
		_text_c("보스 · %s" % bd["name"], Vector2(w / 2, 122), 24, Color("#f472b6"))
		_text_c(bd["desc"], Vector2(w / 2, 142), 16, COL_SUB)
	# 상단 보조 버튼
	_btn("settings", Rect2(24, 128, 110, 40), "설정", true, COL_PANEL, false, 18)
	var rx := w - 150.0
	if game.can_voluntary_rebirth():
		var armed := rebirth_arm_t > 0.0
		_btn("rebirth", Rect2(rx, 128, 130, 40), "정말 환생?" if armed else "환생", true, COL_DANGER if armed else COL_PANEL, false, 18)
		rx -= 140.0
	_btn("codex", Rect2(rx, 128, 130, 40), "도감", true, COL_PANEL, false, 18)
	# 인벤토리
	_draw_inventory(Rect2(20, h - 482.0, w - 40.0, 62.0))
	# 하단 버튼 줄
	var by := h - 100.0
	var can_sell: bool = selected >= 0 and game.slots()[selected] != null
	var can_unequip: bool = selected >= 0 and (str(game.run["slot_items"][selected]) != "" or (game.slots()[selected] != null and str(game.slots()[selected].get("item", "")) != ""))
	_btn("recipes", Rect2(24, by, 124, 72), "조합표", true, COL_PANEL, false, 22)
	_btn("sell", Rect2(160, by, 130, 72), "판매 +%d" % int(game.cfg["sell_refund"]) if can_sell else "판매", can_sell, COL_DANGER, false, 22)
	_btn("unequip", Rect2(302, by, 110, 72), "해제", can_unequip, COL_PANEL, false, 22)
	_btn("start", Rect2(424, by, w - 448, 72), "전투 시작", true, COL_GOOD, false, 30)
	# 선택 정보
	var info_y := h - 132.0
	if inv_sel >= 0 and inv_sel < game.run["items"].size():
		var it: Dictionary = game.items[game.run["items"][inv_sel]]
		_text_c("%s · %s  (장착할 칸을 누르세요)" % [it["name"], it["desc"]], Vector2(w / 2, info_y), 18, COL_GOLD)
	elif selected >= 0:
		_text_c(_slot_line(selected, buffs), Vector2(w / 2, info_y), 18, COL_TEXT)
	# 상점
	if shop_open:
		_draw_shop(Rect2(20, h - 412.0, w - 40.0, 245.0))
	else:
		_text_c("마을을 눌러 뽑기", Vector2(w / 2, h - 230.0), 22, COL_SUB)

func _draw_inventory(rect: Rect2) -> void:
	var items: Array = game.run["items"]
	_text("아이템", Vector2(rect.position.x + 4, rect.position.y + 38), 18, COL_SUB)
	if items.is_empty():
		_text("보스와 5스테이지마다 얻어요", Vector2(rect.position.x + 90, rect.position.y + 38), 16, Color(1, 1, 1, 0.35))
		return
	var n := items.size()
	var sz := minf(56.0, (rect.size.x - 100.0) / maxf(1.0, n) - 6.0)
	for i in n:
		var c := Vector2(rect.position.x + 110 + i * (sz + 6) + sz / 2, rect.position.y + rect.size.y / 2)
		if i == inv_sel:
			draw_circle(c, sz * 0.62, Color(0.38, 0.65, 0.98, 0.45))
		_item_icon(items[i], c, sz)
		buttons.append({"id": "inv:%d" % i, "rect": Rect2(c - Vector2(sz, sz) / 2, Vector2(sz, sz)), "modal": false})

func _slot_line(slot: int, buffs: Array) -> String:
	var u: Variant = game.slots()[slot]
	var si := str(game.run["slot_items"][slot])
	var tail := ""
	if si != "":
		tail = "  [자리] %s" % game.items[si]["name"]
	if u == null:
		return "%d번 칸%s" % [slot + 1, tail if tail != "" else " (비어 있음)"]
	var d: Dictionary = game.units[u["id"]]
	var b: Dictionary = buffs[slot]
	var pm: Array = game.perm_mults()
	var dmg: float = float(d["damage"]) * Rules.star_mult(game.cfg, int(u["star"])) * float(b["dmg"]) * float(game.atk_mult()) * float(pm[slot])
	var rng := float(d["range"]) * float(b["range"])
	var ui := ""
	if str(u.get("item", "")) != "":
		ui = "  [장비] %s" % game.items[u["item"]]["name"]
	return "%s ★%d  공격 %d  사거리 %d%s%s" % [d["name"], int(u["star"]), int(round(dmg)), int(round(rng)), ui, tail]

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
			_unit_icon(o["id"], cr.get_center() + Vector2(0, -26), 84.0)
			_text_c(d["name"], cr.get_center() + Vector2(0, 32), 19, COL_TEXT)
			_text_c("골드 %d" % cost, cr.get_center() + Vector2(0, 58), 19, COL_GOLD if afford else COL_DANGER)
			buttons.append({"id": "buy:%d" % i, "rect": cr, "modal": false})
	var cost_now: int = game.reroll_cost_now()
	var rr := Rect2(rect.position.x + pad, rect.position.y + 170, rect.size.x - pad * 2, 60)
	var label := "다시 뽑기 (무료 %d회)" % int(game.run["free_rerolls"]) if cost_now == 0 else "다시 뽑기 (골드 %d)" % cost_now
	_btn("reroll", rr, label, int(game.run["gold"]) >= cost_now, COL_BTN)

# ───────────── 전투 화면 ─────────────

func _draw_battle_ui() -> void:
	var w := view_size.x
	var frac: float = sim.village_hp / sim.village_max
	var bar := Rect2(24, 182, w - 48, 20)
	draw_rect(bar, Color(0, 0, 0, 0.55))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * frac, bar.size.y)), COL_GOOD if frac > 0.4 else COL_DANGER)
	_text_c("마을 %d / %d" % [int(ceil(sim.village_hp)), int(sim.village_max)], bar.get_center(), 16, Color.WHITE)
	_text("처치 %d / %d" % [sim.kills, sim.total], Vector2(24, 226), 18, COL_SUB)
	_btn("speed", Rect2(w - 150, view_size.y - 100, 126, 72), "x%d 배속" % int(speed), true, COL_PANEL, false, 22)

# ───────────── 결과 오버레이 ─────────────

func _draw_result() -> void:
	var w := view_size.x
	var h := view_size.y
	_dim(0.6)
	var cx := w / 2
	var rewards: Array = game.run["reward"]
	var pending_reward: bool = result["won"] and not rewards.is_empty()
	var rows := int(ceil(rewards.size() / 3.0))
	var ph: float = 440.0 + (rows * 168.0 + 130.0 if pending_reward else 0.0)
	var r := Rect2(50, maxf(60.0, h * 0.5 - ph / 2), w - 100, ph)
	_box(r, COL_PANEL, 24, Color("#4b5563"), 2)
	if result["won"]:
		_text_c("스테이지 %d 클리어!" % int(result["stage"]), Vector2(cx, r.position.y + 62), 36, COL_GOOD.lightened(0.3))
		var gtxt := "골드 +%d" % int(result["income"])
		if int(result["bonus"]) > 0:
			gtxt += "  (항아리 +%d)" % int(result["bonus"])
		_text_c(gtxt, Vector2(cx, r.position.y + 124), 26, COL_GOLD)
		_text_c("이자 +%d" % int(result["interest"]), Vector2(cx, r.position.y + 164), 22, COL_SUB)
		var yy := r.position.y + 204.0
		if result["life_up"]:
			_text_c("보스 격파! 기회 +1", Vector2(cx, yy), 24, Color("#f87171"))
			yy += 38.0
		if str(result["drop"]) != "":
			_text_c("아이템 획득: %s" % game.items[result["drop"]]["name"], Vector2(cx, yy), 22, COL_GOLD)
			yy += 38.0
		if result.has("picked"):
			_text_c("선택: %s" % game.items[result["picked"]]["name"], Vector2(cx, yy), 22, COL_GOLD)
		if pending_reward:
			_draw_reward_cards(r, rewards)
		else:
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

func _draw_reward_cards(r: Rect2, rewards: Array) -> void:
	_text_c("보상 아이템을 하나 고르세요", Vector2(r.get_center().x, r.position.y + 300), 22, COL_TEXT)
	var cols := 3
	var gap := 10.0
	var cw := (r.size.x - 48.0 - gap * (cols - 1)) / cols
	var top := r.position.y + 330.0
	for i in rewards.size():
		var id: String = rewards[i]
		var it: Dictionary = game.items[id]
		var cr := Rect2(r.position.x + 24 + (i % cols) * (cw + gap), top + (i / cols) * 168.0, cw, 158)
		_box(cr, COL_BTN_OFF, 14, COL_GOLD if i == reward_sel else Color("#4b5563"), 4 if i == reward_sel else 2)
		_item_icon(id, cr.position + Vector2(cw / 2, 52), 72.0)
		_text_c(it["name"], cr.position + Vector2(cw / 2, 108), 18, COL_TEXT)
		_text_c("자리 아이템" if it["kind"] == "slot" else "유닛 장비", cr.position + Vector2(cw / 2, 134), 15, COL_SUB)
		buttons.append({"id": "reward:%d" % i, "rect": cr, "modal": true})
	var ry: float = top + ceil(rewards.size() / float(cols)) * 168.0
	if reward_sel >= 0:
		_text_c(game.items[rewards[reward_sel]]["desc"], Vector2(r.get_center().x, ry + 8), 18, COL_GOLD)
	_btn("reward_ok", Rect2(r.position.x + 40, r.end.y - 84, r.size.x - 80, 66), "이 아이템 선택", reward_sel >= 0, COL_GOOD, true, 26)

# ───────────── 환생 화면 ─────────────

func _draw_rebirth() -> void:
	var w := view_size.x
	var h := view_size.y
	_text_c("환생", Vector2(w / 2, 58), 44, COL_TEXT)
	_text_c("스테이지 %d 클리어  ·  포인트 +%d" % [int(game.run["cleared"]), int(game.run["last_points"])], Vector2(w / 2, 112), 26, COL_GOLD)
	_text_c("보유 %d  ·  최고 %d  ·  환생 %d회  ·  총 처치 %d" % [int(game.meta["points"]), int(game.meta["best_stage"]), int(game.meta["rebirths"]), int(game.meta["stats"]["kills"])], Vector2(w / 2, 152), 20, COL_TEXT)
	_draw_tabs(Rect2(24, 182, w - 48, 54), ["upg", "slots", "units", "enemies", "recipes"])
	var content := Rect2(24, 250, w - 48, h - 250 - 126)
	if tab_id == "upg":
		_draw_upgrades(content)
	elif tab_id == "slots":
		_draw_slot_levels(content)
	else:
		_draw_codex(content, true)
	_btn("newlife", Rect2(30, h - 108, w - 60, 84), "새 생애 시작", true, COL_GOOD, true, 32)

func _draw_tabs(rect: Rect2, ids: Array) -> void:
	var n := ids.size()
	var gap := 8.0
	var bw := (rect.size.x - gap * (n - 1)) / n
	for i in n:
		var id: String = ids[i]
		_btn("tab:" + id, Rect2(rect.position.x + i * (bw + gap), rect.position.y, bw, rect.size.y), TAB_NAMES[id], true, COL_BTN if tab_id == id else COL_PANEL, true, 22)

func _upg_text(key: String, lvl: int) -> String:
	var u: Dictionary = game.cfg["upgrades"][key]
	var v: float = lvl * float(u["per"])
	if u["kind"] == "percent":
		return "+%d%%" % int(round(v * 100.0))
	return "+%d" % int(round(v))

func _draw_upgrades(content: Rect2) -> void:
	var y := content.position.y
	# 시련(난이도)
	var tr := Rect2(content.position.x, y, content.size.x, 92)
	_box(tr, COL_PANEL, 18, Color("#fb923c") if int(game.meta["trial"]) > 0 else Color(0, 0, 0, 0), 2)
	var t := int(game.meta["trial"])
	_text("시련 단계 %d" % t, Vector2(tr.position.x + 22, y + 38), 26, COL_TEXT)
	var tp: Dictionary = game.cfg["trial"]
	_text("적 체력 +%d%%  ·  포인트 +%d%%" % [int(round(float(tp["hp_per"]) * t * 100.0)), int(round(float(tp["points_per"]) * t * 100.0))], Vector2(tr.position.x + 22, y + 72), 18, COL_SUB)
	_btn("trial_down", Rect2(tr.end.x - 178, y + 16, 76, 60), "-", t > 0, COL_PANEL, true, 32)
	_btn("trial_up", Rect2(tr.end.x - 94, y + 16, 76, 60), "+", t < int(game.meta["trial_max"]), COL_PANEL, true, 32)
	y += 102.0
	for key in game.cfg["upgrades"]:
		var u: Dictionary = game.cfg["upgrades"][key]
		var lvl: int = game.upg_level(key)
		var row := Rect2(content.position.x, y, content.size.x, 88)
		_box(row, COL_PANEL, 16)
		var maxed: bool = lvl >= game.upg_max(key)
		_text("%s  Lv.%d" % [u["name"], lvl], Vector2(row.position.x + 22, y + 36), 24, COL_TEXT)
		_text("최대 단계" if maxed else "%s → %s" % [_upg_text(key, lvl), _upg_text(key, lvl + 1)], Vector2(row.position.x + 22, y + 68), 18, COL_SUB)
		var cost: int = game.upg_cost(key)
		_btn("upg:" + key, Rect2(row.end.x - 170, y + 12, 150, 64), "강화 %d" % cost, (int(game.meta["points"]) >= cost) and not maxed, COL_BTN, true, 22)
		y += 96.0

func _draw_slot_levels(content: Rect2) -> void:
	var cx := content.get_center().x
	var cy := content.position.y + 322.0
	var R := minf(content.size.x * 0.36, 250.0)
	var per := float(game.cfg["perm"]["slot_dmg_per"])
	draw_arc(Vector2(cx, cy), R, 0, TAU, 96, Color(1, 1, 1, 0.12), 3.0)
	var v: Texture2D = Art.env("village")
	if v != null:
		draw_texture_rect(v, Rect2(Vector2(cx, cy) - Vector2(80, 100), Vector2(160, 160)), false)
	_text_c("자리를 눌러 영구 강화", Vector2(cx, content.position.y + 14), 20, COL_SUB)
	for i in slot_positions.size():
		var p := Vector2(cx, cy) + Vector2.from_angle(Rules.slot_angle(i, slot_positions.size())) * R
		var lvl: int = game.slot_lv(i)
		_box(Rect2(p - Vector2(38, 38), Vector2(76, 76)), COL_PANEL if slot_sel != i else COL_BTN, 38, Color("#fbbf24") if lvl > 0 else Color("#4b5563"), 3)
		_text_c("%d번" % (i + 1), p + Vector2(0, -12), 17, COL_SUB)
		_text_c("Lv.%d" % lvl, p + Vector2(0, 12), 22, COL_GOLD if lvl > 0 else COL_TEXT)
		buttons.append({"id": "slot:%d" % i, "rect": Rect2(p - Vector2(40, 40), Vector2(80, 80)), "modal": true})
	var dr := Rect2(content.position.x, cy + R + 56.0, content.size.x, content.end.y - (cy + R + 56.0))
	_box(dr, COL_PANEL, 16)
	if slot_sel < 0:
		_text_c("그 칸에 서 있는 유닛의 공격력이 영구적으로 올라요", dr.get_center(), 19, COL_SUB)
		return
	var lv: int = game.slot_lv(slot_sel)
	var maxed: bool = lv >= int(game.cfg["perm"]["slot_max"])
	_text("%d번 칸  Lv.%d" % [slot_sel + 1, lv], Vector2(dr.position.x + 22, dr.position.y + 40), 26, COL_TEXT)
	_text("공격력 +%d%% → %s" % [int(round(lv * per * 100.0)), "최대" if maxed else "+%d%%" % int(round((lv + 1) * per * 100.0))], Vector2(dr.position.x + 22, dr.position.y + 76), 19, COL_GOLD)
	var cost: int = game.slot_cost(slot_sel)
	_btn("slot_buy", Rect2(dr.end.x - 190, dr.position.y + 16, 170, 64), "강화 %d" % cost, (int(game.meta["points"]) >= cost) and not maxed, COL_BTN, true, 22)

# ───────────── 도감 (유닛/적/조합) ─────────────

func _draw_codex_modal() -> void:
	var w := view_size.x
	var h := view_size.y
	_dim(0.78)
	var r := Rect2(20, 60, w - 40, h - 120)
	_box(r, COL_BG, 24, Color("#4b5563"), 2)
	_draw_tabs(Rect2(r.position.x + 14, r.position.y + 14, r.size.x - 28, 56), ["units", "enemies", "recipes"])
	_draw_codex(Rect2(r.position.x + 14, r.position.y + 86, r.size.x - 28, r.size.y - 86 - 90), false)
	_btn("codex_close", Rect2(r.position.x + 30, r.end.y - 76, r.size.x - 60, 60), "닫기", true, COL_BTN, true)

func _draw_codex(content: Rect2, can_buy: bool) -> void:
	if tab_id == "units":
		_draw_unit_grid(content, can_buy)
	elif tab_id == "enemies":
		_draw_enemy_list(content)
	else:
		_draw_recipe_list(content)

func _draw_unit_grid(content: Rect2, can_buy: bool) -> void:
	var ids: Array = game.units.keys()
	var seen_n := 0
	for id in ids:
		if game.is_unlocked(id) and game.unit_known(id):
			seen_n += 1
	_text("수집 %d / %d" % [seen_n, ids.size()], Vector2(content.position.x + 6, content.position.y + 20), 20, COL_SUB)
	var cols := 6
	var gap := 6.0
	var cw := (content.size.x - gap * (cols - 1)) / cols
	var ch := 112.0
	var top := content.position.y + 34.0
	for i in ids.size():
		var id: String = ids[i]
		var d: Dictionary = game.units[id]
		var cr := Rect2(content.position.x + (i % cols) * (cw + gap), top + (i / cols) * (ch + gap), cw, ch)
		var known: bool = game.unit_known(id)
		var open: bool = game.is_unlocked(id)
		var col := _el_color(id)
		_box(cr, COL_PANEL if open else Color(0, 0, 0, 0.35), 12, col if grid_sel == id else (col.darkened(0.4) if known else Color("#374151")), 4 if grid_sel == id else 2)
		var c := cr.get_center() + Vector2(0, -12)
		if known:
			_unit_icon(id, c + Vector2(0, 16), 76.0, Color.WHITE if open else Color(0.35, 0.35, 0.4))
			_text_c(d["name"], cr.get_center() + Vector2(0, 30), 14, COL_TEXT if open else COL_SUB)
			if not open:
				_text_c("해금 %d" % game.unlock_cost(id), cr.get_center() + Vector2(0, 46), 14, COL_GOLD)
			elif game.unit_lv(id) > 0:
				_text_c("Lv.%d" % game.unit_lv(id), cr.position + Vector2(cw - 22, 14), 13, COL_GOLD)
		else:
			draw_circle(c + Vector2(0, 4), 24, Color("#374151"))
			_text_c("?", c + Vector2(0, 4), 26, COL_SUB)
			_text_c("???", cr.get_center() + Vector2(0, 30), 15, COL_SUB)
		buttons.append({"id": "sel:" + id, "rect": cr, "modal": true})
	var rows := int(ceil(ids.size() / float(cols)))
	var dy := top + rows * (ch + gap) + 4.0
	var dr := Rect2(content.position.x, dy, content.size.x, content.end.y - dy)
	_box(dr, COL_PANEL, 16)
	if grid_sel == "":
		_text_c("유닛을 눌러 보세요", dr.get_center(), 22, COL_SUB)
		return
	var d: Dictionary = game.units[grid_sel]
	if not game.unit_known(grid_sel):
		_text_c("아직 만들어 본 적 없는 유닛이에요", dr.get_center(), 22, COL_SUB)
		return
	var el: Dictionary = game.cfg["elements"][d["element"]]
	_unit_icon(grid_sel, dr.position + Vector2(64, 92), 100.0)
	var tx := dr.position.x + 128.0
	_text("%s  ·  %s  ·  %s" % [d["name"], el["name"], "상위 유닛" if int(d["tier"]) >= 2 else "기본 유닛"], Vector2(tx, dr.position.y + 38), 24, COL_TEXT)
	_text("공격 %d  사거리 %d  주기 %.1f초" % [int(d["damage"]), int(d["range"]), float(d["cooldown"])], Vector2(tx, dr.position.y + 72), 18, COL_SUB)
	_text(d["desc"], Vector2(tx, dr.position.y + 102), 18, COL_GOLD)
	if can_buy:
		if not game.is_unlocked(grid_sel):
			var cost: int = game.unlock_cost(grid_sel)
			_btn("unlock", Rect2(dr.end.x - 190, dr.end.y - 76, 170, 60), "해금 %d" % cost, int(game.meta["points"]) >= cost, COL_GOOD, true, 22)
		else:
			var lv: int = game.unit_lv(grid_sel)
			var per := float(game.cfg["perm"]["unit_dmg_per"])
			var maxed: bool = lv >= int(game.cfg["perm"]["unit_max"])
			_text("영구 강화 Lv.%d  (공격 +%d%%)" % [lv, int(round(lv * per * 100.0))], Vector2(tx, dr.position.y + 136), 18, COL_TEXT)
			var cost2: int = game.unit_cost(grid_sel)
			_btn("unit_buy", Rect2(dr.end.x - 190, dr.end.y - 76, 170, 60), "강화 %d" % cost2, (int(game.meta["points"]) >= cost2) and not maxed, COL_BTN, true, 22)

func _draw_enemy_list(content: Rect2) -> void:
	var y := content.position.y
	var keys: Array = []
	for key in game.enemies:
		if key != "boss":
			keys.append(key)
	for key in keys:
		var d: Dictionary = game.enemies[key]
		var known: bool = game.is_seen("enemies", key)
		var row := Rect2(content.position.x, y, content.size.x, 84)
		_box(row, COL_PANEL, 14)
		var c := row.position + Vector2(52, 42)
		if known:
			var t: Texture2D = Art.enemy(key)
			if t != null:
				draw_texture_rect(t, Rect2(c - Vector2(46, 52), Vector2(92, 92)), false)
			_text(d["name"], Vector2(row.position.x + 116, y + 36), 24, COL_TEXT)
			_text("마을 피해 %d  ·  속도 x%.1f  ·  체력 x%.1f" % [int(d["village_damage"]), float(d["speed_mult"]), float(d["hp_mult"])], Vector2(row.position.x + 116, y + 66), 17, COL_SUB)
		else:
			draw_circle(c, 26, Color("#374151"))
			_text_c("?", c, 26, COL_SUB)
			_text("???", Vector2(row.position.x + 116, y + 52), 24, COL_SUB)
		y += 92.0
	for bid in game.bosses:
		var bd: Dictionary = game.bosses[bid]
		var row2 := Rect2(content.position.x, y, content.size.x, 84)
		_box(row2, COL_PANEL, 14, Color("#f472b6"), 1)
		var c2 := row2.position + Vector2(52, 42)
		var known2: bool = game.is_seen("enemies", "boss")
		if known2:
			var t2: Texture2D = Art.enemy("boss", bid)
			if t2 != null:
				draw_texture_rect(t2, Rect2(c2 - Vector2(48, 54), Vector2(96, 96)), false)
			_text("보스 · %s" % bd["name"], Vector2(row2.position.x + 116, y + 36), 22, COL_TEXT)
			_text(bd["desc"], Vector2(row2.position.x + 116, y + 66), 15, COL_SUB)
		else:
			draw_circle(c2, 26, Color("#374151"))
			_text_c("?", c2, 26, COL_SUB)
			_text("???", Vector2(row2.position.x + 116, y + 52), 24, COL_SUB)
		y += 92.0

func _draw_recipe_list(content: Rect2) -> void:
	var y := content.position.y
	for rc in game.recipes:
		var made: bool = game.is_seen("recipes", rc["result"])
		var hint: bool = game.unit_known(rc["a"]) and game.unit_known(rc["b"])
		var row := Rect2(content.position.x, y, content.size.x, 100)
		_box(row, COL_PANEL, 14)
		var ua := Vector2(row.position.x + 44, y + 50)
		if hint or made:
			_unit_icon(rc["a"], ua, 64.0)
			_unit_icon(rc["b"], ua + Vector2(76, 0), 64.0)
			_text_c("→", ua + Vector2(130, 0), 26, COL_SUB)
		if made:
			_unit_icon(rc["result"], ua + Vector2(184, 0), 72.0)
			_text("%s : %s" % [game.units[rc["result"]]["name"], game.units[rc["result"]]["desc"]], Vector2(row.position.x + 270, y + 56), 16, COL_GOLD)
		elif hint:
			_text_c("?", ua + Vector2(184, 0), 36, COL_SUB)
			_text("%s + %s" % [game.units[rc["a"]]["name"], game.units[rc["b"]]["name"]], Vector2(row.position.x + 270, y + 56), 17, COL_SUB)
		else:
			_text("??? + ???  → ???", Vector2(row.position.x + 24, y + 58), 22, COL_SUB)
		y += 108.0

# ───────────────────────── 데모(스크린샷/점검용) ─────────────────────────
# 실행: Godot --path . -- --demo [--demo-fast|--demo-rebirth|--demo-codex|--demo-title|--demo-boss|--demo-reward|--demo-choice]
# 데모는 저장 데이터를 건드리지 않는다.

func _demo_setup() -> void:
	game.use_save = false
	game.new_run()
	game.meta["tutorial_done"] = true
	var a: PackedStringArray = OS.get_cmdline_user_args()
	game.run["gold"] = 40
	game.run["stage"] = 6
	var picks := ["fire_knight", "fire_mage", "water_archer", "water_priest", "forest_ranger", "forest_sage", "fire_knight", "water_archer"]
	for i in picks.size():
		game.slots()[i + 1] = {"id": picks[i], "star": 1, "item": ""}
	game.slots()[4]["star"] = 2
	game.slots()[1]["item"] = "sharp_blade"
	game.run["slot_items"][3] = "altar_power"
	game.run["items"] = ["seal_haste", "eagle_eye", "gold_jar"]
	if "--demo-title" in a:
		phase = Phase.TITLE
		return
	if "--demo-rebirth" in a:
		game.meta["rebirths"] = 1
		game.run["cleared"] = 12
		game.meta["points"] = 6
		game.do_rebirth(true)
		_enter_rebirth()
		for x in a:
			if x.begins_with("--tab="):
				tab_id = x.substr(6)
			if x.begins_with("--sel="):
				grid_sel = x.substr(6)
				slot_sel = int(grid_sel) if grid_sel.is_valid_int() else -1
		return
	if "--demo-boss" in a:
		game.run["stage"] = 20
	_start_prep()
	if "--demo-codex" in a:
		show_codex = true
		tab_id = "units"
		grid_sel = "fire_knight"
		return
	if "--demo-choice" in a:
		game.meta["rebirths"] = 1
		game.meta["legacy"] = "fire_mage"
		game.roll_start_choices()
		return
	if "--demo-reward" in a:
		game.run["stage"] = 10
		wave = game.wave_for(10)
		_start_battle()
		sim.village_hp = sim.village_max
		sim.queue.clear()
		sim.enemies.clear()
		sim.step(0.1)
		_end_battle()
		reward_sel = 1
		return
	selected = 2
	if "--demo-boss" in a:
		var t0 := get_tree().create_timer(1.0)
		t0.timeout.connect(_start_battle)
		speed = 2.0
		return
	speed = 3.0 if "--demo-fast" in a else 1.0
	var t := get_tree().create_timer(1.0)
	t.timeout.connect(_start_battle)
