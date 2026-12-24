extends Node2D
# 화면과 입력. 모든 UI를 _draw 로 그리고 버튼/영역을 직접 판정한다. (논리 해상도 720x1280)
# 캐릭터 이미지는 assets/<monsters|heroes|overlords|items>/<id>.png 가 있으면 사용하고, 없으면 코드로 그린 임시 모습을 쓴다.

const FONT := preload("res://fonts/NotoSansKR.ttf")
const Rules := preload("res://scripts/core/rules.gd")
const GameState := preload("res://scripts/core/game_state.gd")
const Sim := preload("res://scripts/core/sim.gd")
const MonsterArt := preload("res://scripts/monster_art.gd")
const BattleStage := preload("res://scripts/battle_stage.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Music := preload("res://scripts/music.gd")
var sfx := Sfx.new()
var music := Music.new()
var _music_t := 0.0
var _stage := BattleStage.new()
var _art := MonsterArt.new()

enum Ph { TITLE, STARTER, PREP, BATTLE, LOOT, OVER, CLEAR, DEX, CASTLE, BOOT }

const W := 720.0
const H := 1280.0
const ROOM_Y := 150.0
const ROOM_H := 158.0
const BENCH_Y := 842.0
const INFO := Rect2(20, 940, 680, 232)

const C_BG := Color("14121f")
const C_PANEL := Color("231f35")
const C_TEXT := Color("f3f0ff")
const C_DIM := Color("9a93b8")
const C_GOLD := Color("ffcf4a")
const C_BTN := Color("6a4fd8")
const C_RED := Color("ef5a6a")
const C_GREEN := Color("56d08a")
const C_INK := Color("1a1424")

var game
var sim
var ph: int = Ph.TITLE
var buttons: Array = []
var _modal := false
var drag := {}
var sel := {}
var toast := ""
var toast_t := 0.0
var floats: Array = []
var lines: Array = []
var flash := {}
var hero_disp := {}
var bags: Array = []
var speed := 1
var end_t := -1.0
var starter_opts: Array = []
var starter_sel := -1
var ov_pick := 0
var show_help := false
var show_ach := false
var help_short := false
var coach_txt := ""
var coach_t := 0.0
var dex_sel := ""
var dex_tab := 0
var castle_tab := 0
var dex_scroll := 0.0
var boot_t := 0.0
var _shake_off := Vector2.ZERO
var dex_max := 0.0
var dex_pd := {}
var show_curses := false
var nosave := false
var shake := 0.0
var t_anim := 0.0
var t_loot := 0.0
var _styles := {}
var _tex := {}
var _ghost_fx := false

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	nosave = "--nosave" in args
	game = GameState.new(not nosave)
	sfx.attach(self)
	sfx.enabled = bool(game.meta.get("sound", true))
	music.enabled = sfx.enabled
	if not nosave:
		music.attach(self)
	get_viewport().size_changed.connect(_fit)
	_fit()
	var demo := false
	for a in args:
		if a.begins_with("--demo="):
			demo = true
			_demo(a.substr(7))
			nosave_demo = a.substr(7) != "coach"
	# 앱을 처음 켰을 때만 로딩 화면 (테스트/데모에서는 건너뜀)
	if not nosave and not demo:
		ph = Ph.BOOT

func _fit() -> void:
	var vh := get_viewport_rect().size.y
	position = Vector2(0, maxf(0.0, (vh - H) * 0.5))
	queue_redraw()

# ---------- 데모/테스트용 ----------
func _demo(kind: String) -> void:
	game.meta["owned"] = ["mon_slime", "mon_bat", "mon_flame", "mon_frog", "mon_golem", "mon_magmaslime", "mon_inferno", "mon_mimic"]
	game.meta["recipes"] = ["mon_magmaslime"]
	game.meta["seen"] = ["hero_warrior", "hero_mage", "hero_rogue", "hero_cleric"]
	game.meta["history"] = [{"ov": "overlord_pip", "wave": 8, "clear": false, "cycle": 1}, {"ov": "overlord_madam", "wave": 10, "clear": true, "cycle": 1}]
	game.meta["ghosts"] = [{"id": "mon_slime", "hb": 6.0, "ab": 1.0, "lvl": 1}, {"id": "mon_ghoul", "hb": 3.0, "ab": 2.0, "lvl": 0}]
	game.meta["tutorial"] = true
	game.meta["cycle"] = 3
	game.meta["sel_cycle"] = 3
	game.meta["regret"] = 85
	game.meta["castle"] = {"core": 2, "train": 1, "lord_start": 1}
	game.meta["relics"] = ["relic_key", "relic_crown"]
	game.meta["relic_eq"] = "relic_crown"
	if kind == "title":
		return
	if kind == "ach":
		show_ach = true
		return
	if kind == "help":
		show_help = true
		return
	if kind == "boot":
		ph = Ph.BOOT
		boot_t = 1.0
		return
	if kind == "castle" or kind == "relic":
		ph = Ph.CASTLE
		castle_tab = 0 if kind == "castle" else 1
		return
	if kind == "dex" or kind == "dex2" or kind == "dex3":
		ph = Ph.DEX
		dex_sel = "mon_magmaslime"
		dex_tab = 0 if kind == "dex" else (1 if kind == "dex2" else 2)
		return
	if kind == "starter":
		_open_starter()
		starter_sel = 1
		return
	if kind == "cycle" or kind == "ending" or kind == "battle5" or kind == "prep5" or kind == "cast":
		game.meta["sel_cycle"] = 5
		game.meta["cycle"] = 5
	game.new_run("overlord_pip", {"kind": "egg", "id": "mon_slime"})
	var r: Dictionary = game.run
	r["wave"] = 6
	r["mana"] = 7
	r["core"] = 31.0
	var R := Rules
	var layout := [[0, 0, "mon_golem"], [0, 1, "mon_slime"], [0, 2, "mon_slime"], [1, 0, "mon_frog"], [1, 1, "mon_slime"],
		[2, 0, "mon_flame"], [2, 2, "mon_bat"], [3, 1, "mon_yeti"]]
	var uid := 100
	var lord_inst: Dictionary = r["rooms"][0]["slots"][1]
	r["rooms"][0]["slots"][0] = null
	for e in layout:
		uid += 1
		r["rooms"][e[0]]["slots"][e[1]] = R.new_inst(e[2], uid)
	r["rooms"][0]["slots"][1]["gear"]["weapon"] = "gear_sword"
	r["rooms"][0]["slots"][1]["gear"]["armor"] = "gear_shield"
	r["rooms"][0]["slots"][1]["gear"]["acc"] = "gear_boots+1"
	r["rooms"][2]["slots"][0]["gear"]["weapon"] = "gear_book"
	r["rooms"][0]["slot_lv"][1] = 2
	r["rooms"][1]["slot_lv"][0] = 1
	r["rooms"][1]["trap"] = "trap_spike"
	r["rooms"][3]["slots"].append(null)
	r["rooms"][3]["slot_lv"].append(0)
	r["rooms"][3]["slots"][3] = lord_inst
	r["bench"][0] = R.new_inst("mon_ghoul", 150)
	r["bench"][1] = R.new_inst("mon_mimic", 151)
	r["inv"][0] = "gear_helm"
	r["inv"][1] = "trap_poison"
	r["inv"][2] = "gear_helm"
	r["inv"][3] = "gear_fang"
	ph = Ph.PREP
	if kind == "frog":
		sel = {"k": "mon", "loc": game.loc_room(1, 0)}
	elif kind == "room":
		sel = {"k": "room", "r": 1}
	elif kind == "mon":
		sel = {"k": "mon", "loc": game.loc_room(0, 1)}
	elif kind == "merge":
		r["rooms"][3]["slots"][0] = R.new_inst("mon_slime", 160)
		r["rooms"][3]["slots"][2] = R.new_inst("mon_flame", 161)
		r["bench"][2] = R.new_inst("mon_slime", 162)
		r["rooms"][3]["slots"][1] = R.new_inst("mon_slime", 163)
		r["rooms"][3]["slots"][1]["star"] = 2
		sel = {"k": "mon", "loc": game.loc_room(0, 2)}
	elif kind == "lord":
		sel = {"k": "mon", "loc": game.loc_room(3, 3)}
	elif kind == "slot":
		sel = {"k": "slot", "loc": game.loc_room(3, 0)}
	elif kind == "inv":
		sel = {"k": "inv", "i": 3}
	elif kind == "battle" or kind == "battle5" or kind == "cast":
		if kind != "battle":
			r["wave"] = 10
		_start_battle()
		for i in 30:
			_tick(0.05)
		if kind == "cast":
			for h in sim.heroes:
				if h["cs"].has("period"):
					h["cs_t"] = 0.02
		else:
			for i in 40:
				_tick(0.05)
	elif kind == "prep5":
		r["wave"] = 10
	elif kind == "loot":
		r["loot"] = game.roll_loot(["hero_warrior", "hero_mage", "hero_cleric"], 5)
		r["picks"] = 2
		ph = Ph.LOOT
		t_loot = 2.0
	elif kind == "over":
		r["reward"] = {"regret": 27, "cycle": 3, "cycle_up": false, "ending": false}
		r["over"] = true
		r["result"] = {"why": ["가장 아팠던 용사: 기사 (피해 412, 처치 3)", "2방에는 수하가 1마리뿐이라 쉽게 뚫렸어요", "용사 기술이 2번 터졌어요. 준비 중인 용사를 눌러 끊을 수 있어요"]}
		ph = Ph.OVER
	elif kind == "clear" or kind == "ending":
		r["cleared"] = true
		r["reward"] = {"regret": 105, "cycle": 5, "cycle_up": true, "ending": kind == "ending"}
		ph = Ph.CLEAR
	elif kind == "cycle":
		show_curses = true

# ---------- 그리기 보조 ----------
func _style(fill: Color, border: Color, r: int, bw: int) -> StyleBoxFlat:
	var key := "%s%s%d%d" % [fill.to_html(), border.to_html(), r, bw]
	if not _styles.has(key):
		var s := StyleBoxFlat.new()
		s.bg_color = fill
		s.border_color = border
		s.set_border_width_all(bw)
		s.set_corner_radius_all(r)
		s.anti_aliasing = true
		_styles[key] = s
	return _styles[key]

func _panel(rc: Rect2, fill: Color, border: Color = Color(0, 0, 0, 0), r: int = 14, bw: int = 0) -> void:
	draw_style_box(_style(fill, border, r, bw), rc)

func _text(s: String, pos: Vector2, size: int, col: Color = C_TEXT, width: float = -1.0, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(FONT, pos, s, align, width, size, col)

func _text_c(s: String, c: Vector2, size: int, col: Color = C_TEXT) -> void:
	draw_string(FONT, Vector2(c.x - 300, c.y + size * 0.35), s, HORIZONTAL_ALIGNMENT_CENTER, 600, size, col)

func _para(s: String, pos: Vector2, size: int, col: Color, width: float, line_h: float) -> float:
	var line := ""
	var y := pos.y
	for ch in s:
		var test := line + ch
		if FONT.get_string_size(test, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width and line != "":
			draw_string(FONT, Vector2(pos.x, y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
			y += line_h
			line = ch
		else:
			line = test
	if line != "":
		draw_string(FONT, Vector2(pos.x, y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
		y += line_h
	return y

func _btn(id: String, rc: Rect2, label: String, enabled: bool = true, col: Color = C_BTN, size: int = 28, arg: Variant = null) -> void:
	_panel(rc, col if enabled else Color("37334d"), Color(1, 1, 1, 0.2), 16, 2)
	_text_c(label, rc.get_center(), size, C_TEXT if enabled else C_DIM)
	buttons.append({"id": id, "rect": rc, "enabled": enabled, "m": _modal, "arg": arg})

func _area(id: String, rc: Rect2, arg: Variant = null) -> void:
	buttons.append({"id": id, "rect": rc, "enabled": true, "m": _modal, "arg": arg})

func _chip(s: String, rc: Rect2, col: Color, size: int = 16) -> void:
	_panel(rc, col, Color(0, 0, 0, 0.35), 8, 1)
	_text_c(s, rc.get_center(), size, Color(1, 1, 1, 0.95))

func _img(kind: String, id: String) -> Texture2D:
	var key := kind + "/" + id
	if not _tex.has(key):
		var p := "res://assets/%s/%s.png" % [kind, id]
		_tex[key] = load(p) if ResourceLoader.exists(p) else null
	return _tex[key]

func _ec(el: String) -> Color:
	return Color(game.cfg["elements"][el]["color"])

func _ename(el: String) -> String:
	return game.cfg["elements"][el]["name"]

func _bar(rc: Rect2, frac: float, col: Color) -> void:
	_panel(rc, Color(0, 0, 0, 0.55), Color(0, 0, 0, 0), 4, 0)
	if frac > 0:
		_panel(Rect2(rc.position, Vector2(rc.size.x * clampf(frac, 0.0, 1.0), rc.size.y)), col, Color(0, 0, 0, 0), 4, 0)

# ---------- 임시 캐릭터 (이미지가 없을 때) ----------
func _tc(c: Color) -> Color:
	if _ghost_fx:
		var g := c.lerp(Color("bfe9ff"), 0.55)
		g.a = 0.72
		return g
	return c

func _ellipse(c: Vector2, rx: float, ry: float, col: Color, outline: bool = true) -> void:
	var pts := PackedVector2Array()
	for i in 32:
		var a := TAU * i / 32.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, _tc(col))
	if outline:
		pts.append(pts[0])
		draw_polyline(pts, _tc(C_INK), 3.0, true)

func _poly(pts: PackedVector2Array, col: Color, outline: bool = true) -> void:
	draw_colored_polygon(pts, _tc(col))
	if outline:
		var o := pts.duplicate()
		o.append(pts[0])
		draw_polyline(o, _tc(C_INK), 3.0, true)

func _eyes(c: Vector2, spread: float, r: float, col: Color = Color.WHITE, look: float = 0.0) -> void:
	for sx in [-1, 1]:
		var p: Vector2 = c + Vector2(sx * spread, 0)
		draw_circle(p, r, _tc(col))
		draw_circle(p + Vector2(look * r * 0.3, r * 0.1), r * 0.55, _tc(C_INK))
		draw_circle(p + Vector2(-r * 0.2 + look * r * 0.3, -r * 0.25), r * 0.2, _tc(Color.WHITE))

# 몬스터 한 장. pose: "" 이면 대기 모션(시간으로 반복), "attack"/"hurt"/"die" 면 pt(0~1)로 프레임 선택
func _draw_monster(id: String, c: Vector2, sz: float, fl: float = 0.0, ghost: bool = false, pose: String = "", pt: float = 0.0) -> void:
	var md: Dictionary = game.d["monsters"][id]
	if md.get("lord", false):
		_draw_overlord(id, c + Vector2(0, 4), sz * 1.0, "cast" if pose == "cast" else "", pt)
		return
	var m0 := Color.WHITE
	if ghost:
		m0 = Color(0.75, 0.9, 1.0, 0.7)
	var sheet := _img("monsters", "anim/%s_%s_sheet" % [id, pose if pose != "" else "idle"])
	if sheet != null:
		var n := maxi(1, int(sheet.get_width() / 32))
		var fi := int(t_anim * 5.0 + c.x * 0.013) % n if pose == "" else clampi(int(pt * n), 0, n - 1)
		draw_texture_rect_region(sheet, Rect2(c - Vector2(sz, sz) * 0.6, Vector2(sz, sz) * 1.2), Rect2(fi * 32, 0, 32, 32), m0.lightened(fl))
		return
	var tex := _img("monsters", id)
	if tex != null:
		var m := m0
		draw_texture_rect(tex, Rect2(c - Vector2(sz, sz) * 0.6, Vector2(sz, sz) * 1.2), false, m.lightened(fl))
		return
	var col := Color(md["color"]).lightened(fl)
	var rar := Rules.rarity_idx(md.get("rarity", "normal"), game.cfg)
	_art.draw(self, md.get("look", {"body": "round"}), col, c, sz, rar, _rar_col(md.get("rarity", "normal")), ghost, t_anim)

func _draw_hero(id: String, c: Vector2, sz: float, fl: float = 0.0, pose: String = "", pt: float = 0.0) -> void:
	var hd: Dictionary = game.d["heroes"][id]
	var sheet := _img("heroes", "anim/%s_%s_sheet" % [id, pose if pose != "" else "idle"])
	if sheet != null:
		var n := maxi(1, int(sheet.get_width() / 32))
		var fi := int(t_anim * 4.0 + c.x * 0.011) % n if pose == "" else clampi(int(pt * n), 0, n - 1)
		draw_texture_rect_region(sheet, Rect2(c - Vector2(sz, sz) * 0.6, Vector2(sz, sz) * 1.2), Rect2(fi * 32, 0, 32, 32), Color.WHITE.lightened(fl))
		return
	var tex := _img("heroes", id)
	if tex != null:
		draw_texture_rect(tex, Rect2(c - Vector2(sz, sz) * 0.6, Vector2(sz, sz) * 1.2), false, Color.WHITE.lightened(fl))
		return
	var col := Color(hd["color"]).lightened(fl)
	var k := sz * 0.5
	var bob := sin(t_anim * 4.0 + c.x * 0.03) * sz * 0.025
	c += Vector2(0, bob)
	# 몸보다 큰 가방 (약탈의 상징)
	_panel(Rect2(c + Vector2(-k * 0.8, -k * 0.85), Vector2(k * 1.6, k * 1.75)), Color("8a5a2b"), C_INK, 10, 3)
	_panel(Rect2(c + Vector2(-k * 1.15, -k * 0.5), Vector2(k * 0.6, k * 1.1)), Color("a56f36"), C_INK, 8, 2)
	_panel(Rect2(c + Vector2(k * 0.55, -k * 0.4), Vector2(k * 0.55, k * 0.9)), Color("a56f36"), C_INK, 8, 2)
	draw_circle(c + Vector2(-k * 0.5, -k * 0.95), k * 0.16, Color("ffcf4a"))
	draw_circle(c + Vector2(k * 0.55, -k * 0.95), k * 0.14, Color("56d08a"))
	draw_circle(c + Vector2(k * 0.1, -k * 1.0), k * 0.12, Color("5aa9ff"))
	# 몸
	_panel(Rect2(c + Vector2(-k * 0.45, -k * 0.2), Vector2(k * 0.9, k * 1.0)), col, C_INK, 10, 3)
	# 머리
	_ellipse(c + Vector2(0, -k * 0.55), k * 0.4, k * 0.38, Color("f6d3b0"))
	draw_circle(c + Vector2(-k * 0.14, -k * 0.55), k * 0.06, C_INK)
	draw_circle(c + Vector2(k * 0.14, -k * 0.55), k * 0.06, C_INK)
	draw_arc(c + Vector2(0, -k * 0.42), k * 0.14, 0.3, PI - 0.3, 8, C_INK, 2.0)
	var hat := col.darkened(0.25)
	match id:
		"hero_warrior", "hero_knight":
			_panel(Rect2(c + Vector2(-k * 0.42, -k * 0.95), Vector2(k * 0.84, k * 0.45)), Color("b0b8c8"), C_INK, 8, 3)
			draw_line(c + Vector2(0, -k * 0.95), c + Vector2(0, -k * 1.25), Color("e5484d"), 5.0)
		"hero_mage":
			_poly(PackedVector2Array([c + Vector2(-k * 0.5, -k * 0.85), c + Vector2(0, -k * 1.55), c + Vector2(k * 0.5, -k * 0.85)]), Color("5a6fd8"))
		"hero_rogue":
			_poly(PackedVector2Array([c + Vector2(-k * 0.5, -k * 0.5), c + Vector2(-k * 0.38, -k * 0.9), c + Vector2(0, -k * 1.05), c + Vector2(k * 0.38, -k * 0.9), c + Vector2(k * 0.5, -k * 0.5)]), Color("3f7d5a"))
		"hero_cleric":
			draw_arc(c + Vector2(0, -k * 1.05), k * 0.32, 0, TAU, 20, C_GOLD, 3.5)
		"hero_archer":
			_poly(PackedVector2Array([c + Vector2(-k * 0.5, -k * 0.85), c + Vector2(k * 0.15, -k * 1.2), c + Vector2(k * 0.5, -k * 0.85)]), Color("5aa04a"))
		"boss_hero_king":
			_poly(PackedVector2Array([c + Vector2(-k * 0.4, -k * 0.85), c + Vector2(-k * 0.4, -k * 1.25), c + Vector2(-k * 0.2, -k * 1.05), c + Vector2(0, -k * 1.3), c + Vector2(k * 0.2, -k * 1.05), c + Vector2(k * 0.4, -k * 1.25), c + Vector2(k * 0.4, -k * 0.85)]), C_GOLD)
		"boss_hero_saint":
			draw_arc(c + Vector2(0, -k * 1.1), k * 0.4, 0, TAU, 24, Color("fff3a0"), 4.0)
		"hero_berserker":
			_panel(Rect2(c + Vector2(-k * 0.42, -k * 0.95), Vector2(k * 0.84, k * 0.42)), Color("a8402e"), C_INK, 8, 3)
			_poly(PackedVector2Array([c + Vector2(-k * 0.42, -k * 0.9), c + Vector2(-k * 0.75, -k * 1.3), c + Vector2(-k * 0.2, -k * 0.95)]), Color("efe3c0"))
			_poly(PackedVector2Array([c + Vector2(k * 0.42, -k * 0.9), c + Vector2(k * 0.75, -k * 1.3), c + Vector2(k * 0.2, -k * 0.95)]), Color("efe3c0"))
		"hero_paladin":
			_panel(Rect2(c + Vector2(-k * 0.42, -k * 0.95), Vector2(k * 0.84, k * 0.45)), Color("dfe9f5"), C_INK, 8, 3)
			draw_line(c + Vector2(0, -k * 0.95), c + Vector2(0, -k * 1.3), Color("ffd84a"), 5.0)
			draw_line(c + Vector2(-k * 0.15, -k * 1.15), c + Vector2(k * 0.15, -k * 1.15), Color("ffd84a"), 5.0)
		"hero_assassin":
			_poly(PackedVector2Array([c + Vector2(-k * 0.5, -k * 0.45), c + Vector2(-k * 0.45, -k * 0.95), c + Vector2(0, -k * 1.2), c + Vector2(k * 0.45, -k * 0.95), c + Vector2(k * 0.5, -k * 0.45)]), Color("3a2e52"))
			draw_rect(Rect2(c + Vector2(-k * 0.3, -k * 0.62), Vector2(k * 0.6, k * 0.12)), Color("1a1424"))
		"hero_archmage":
			_poly(PackedVector2Array([c + Vector2(-k * 0.5, -k * 0.85), c + Vector2(0, -k * 1.75), c + Vector2(k * 0.5, -k * 0.85)]), Color("c8402e"))
			draw_circle(c + Vector2(0, -k * 1.1), k * 0.1, Color("ffd84a"))
		"hero_priest":
			_poly(PackedVector2Array([c + Vector2(-k * 0.45, -k * 0.85), c + Vector2(0, -k * 1.3), c + Vector2(k * 0.45, -k * 0.85)]), Color("f0f4e0"))
			draw_arc(c + Vector2(0, -k * 1.45), k * 0.3, 0, TAU, 20, C_GOLD, 3.5)
		"hero_ranger":
			_poly(PackedVector2Array([c + Vector2(-k * 0.5, -k * 0.8), c + Vector2(-k * 0.1, -k * 1.25), c + Vector2(k * 0.5, -k * 0.8)]), Color("3f7a52"))
			draw_line(c + Vector2(k * 0.3, -k * 1.0), c + Vector2(k * 0.6, -k * 1.4), Color("e5484d"), 4.0)
		"boss_hero_slayer":
			_panel(Rect2(c + Vector2(-k * 0.45, -k * 1.0), Vector2(k * 0.9, k * 0.5)), Color("9ab0c8"), C_INK, 8, 3)
			_poly(PackedVector2Array([c + Vector2(-k * 0.45, -k * 0.95), c + Vector2(-k * 0.6, -k * 1.5), c + Vector2(-k * 0.15, -k * 1.0)]), Color("e8e8f0"))
			_poly(PackedVector2Array([c + Vector2(k * 0.45, -k * 0.95), c + Vector2(k * 0.6, -k * 1.5), c + Vector2(k * 0.15, -k * 1.0)]), Color("e8e8f0"))
		"boss_hero_sage":
			_poly(PackedVector2Array([c + Vector2(-k * 0.6, -k * 0.8), c + Vector2(0, -k * 1.7), c + Vector2(k * 0.6, -k * 0.8)]), Color("5a3aa0"))
			draw_arc(c + Vector2(0, -k * 1.05), k * 0.45, 0, TAU, 24, Color("c8a8ff"), 4.0)
	# 직업 무기 + 가슴의 속성 보석 (글자 대신)
	_hero_weapon(id, c, k)
	var ecol := _ec(hd["element"])
	_poly(PackedVector2Array([c + Vector2(0, k * 0.05), c + Vector2(k * 0.18, k * 0.3), c + Vector2(0, k * 0.55), c + Vector2(-k * 0.18, k * 0.3)]), ecol.lightened(0.15))
	draw_line(c + Vector2(-k * 0.18, k * 0.3), c + Vector2(k * 0.18, k * 0.3), Color(1, 1, 1, 0.5), 2.0)

func _hero_weapon(id: String, c: Vector2, k: float) -> void:
	var hand := c + Vector2(k * 0.82, k * 0.3)
	var steel := Color("dfe6f2")
	match id:
		"hero_mage", "hero_archmage", "boss_hero_sage", "hero_priest", "hero_cleric", "boss_hero_saint":
			var top := hand + Vector2(k * 0.1, -k * 1.15)
			draw_line(hand + Vector2(-k * 0.05, k * 0.35), top, Color("7a4a22"), maxf(3.0, k * 0.1))
			var orb := Color("ffd84a") if id in ["hero_cleric", "hero_priest", "boss_hero_saint"] else Color("7ad0ff")
			draw_circle(top, k * 0.2, orb)
			draw_circle(top + Vector2(-k * 0.05, -k * 0.05), k * 0.07, Color(1, 1, 1, 0.8))
		"hero_archer", "hero_ranger":
			var bx := hand + Vector2(k * 0.15, -k * 0.2)
			draw_arc(bx, k * 0.7, -PI * 0.42, PI * 0.42, 14, Color("8a5a2b"), maxf(3.0, k * 0.1))
			draw_line(bx + Vector2(cos(-PI * 0.42), sin(-PI * 0.42)) * k * 0.7, bx + Vector2(cos(PI * 0.42), sin(PI * 0.42)) * k * 0.7, Color(1, 1, 1, 0.7), 1.5)
		"hero_rogue", "hero_assassin":
			_poly(PackedVector2Array([hand + Vector2(-k * 0.08, 0), hand + Vector2(k * 0.08, 0), hand + Vector2(0, -k * 0.7)]), steel)
			draw_line(hand + Vector2(-k * 0.16, 0), hand + Vector2(k * 0.16, 0), Color("5a3a1a"), 4.0)
			_poly(PackedVector2Array([c + Vector2(-k * 0.82, k * 0.3), c + Vector2(-k * 0.7, k * 0.3), c + Vector2(-k * 0.76, -k * 0.35)]), steel)
		"hero_berserker":
			draw_line(hand + Vector2(0, k * 0.35), hand + Vector2(k * 0.05, -k * 0.95), Color("6a4220"), maxf(3.0, k * 0.1))
			_poly(PackedVector2Array([hand + Vector2(k * 0.05, -k * 0.95), hand + Vector2(k * 0.55, -k * 0.85), hand + Vector2(k * 0.45, -k * 0.4), hand + Vector2(k * 0.05, -k * 0.5)]), steel)
		_:
			# 검 (전사/기사/성기사/용살자/왕)
			var gold: bool = id == "boss_hero_king"
			var bl: float = 1.0 if id != "boss_hero_slayer" else 1.25
			_poly(PackedVector2Array([hand + Vector2(-k * 0.1, 0), hand + Vector2(k * 0.1, 0), hand + Vector2(k * 0.07, -k * 0.95 * bl), hand + Vector2(0, -k * 1.1 * bl), hand + Vector2(-k * 0.07, -k * 0.95 * bl)]), Color("ffd84a") if gold else steel)
			draw_line(hand + Vector2(-k * 0.25, 0), hand + Vector2(k * 0.25, 0), Color("c8902a"), maxf(3.0, k * 0.1))
			draw_line(hand, hand + Vector2(0, k * 0.3), Color("5a3a1a"), maxf(3.0, k * 0.1))
			if id in ["hero_warrior", "hero_knight", "hero_paladin"]:
				var sh := c + Vector2(-k * 0.85, k * 0.25)
				_poly(PackedVector2Array([sh + Vector2(-k * 0.3, -k * 0.35), sh + Vector2(k * 0.3, -k * 0.35), sh + Vector2(k * 0.3, k * 0.1), sh + Vector2(0, k * 0.5), sh + Vector2(-k * 0.3, k * 0.1)]), Color("8aa0c0") if id != "hero_paladin" else Color("f0f4ff"))
				draw_line(sh + Vector2(0, -k * 0.35), sh + Vector2(0, k * 0.45), Color(0, 0, 0, 0.35), 2.0)

func _draw_overlord(id: String, c: Vector2, sz: float, pose: String = "", pt: float = 0.0) -> void:
	var od: Dictionary = game.d["overlords"][id]
	var sheet := _img("overlords", "anim/%s_%s_sheet" % [id, pose if pose != "" else "idle"])
	if sheet != null:
		var n := maxi(1, int(sheet.get_width() / 32))
		var fi := int(t_anim * 4.0) % n if pose == "" else clampi(int(pt * n), 0, n - 1)
		draw_texture_rect_region(sheet, Rect2(c - Vector2(sz, sz) * 0.6, Vector2(sz, sz) * 1.2), Rect2(fi * 32, 0, 32, 32))
		return
	var tex := _img("overlords", id)
	if tex != null:
		draw_texture_rect(tex, Rect2(c - Vector2(sz, sz) * 0.6, Vector2(sz, sz) * 1.2), false)
		return
	var col := Color(od["color"])
	var k := sz * 0.5
	var bob := sin(t_anim * 2.5) * sz * 0.02
	c += Vector2(0, bob)
	_poly(PackedVector2Array([c + Vector2(-k * 0.9, k * 0.9), c + Vector2(-k * 0.55, -k * 0.2), c + Vector2(k * 0.55, -k * 0.2), c + Vector2(k * 0.9, k * 0.9)]), col.darkened(0.45))
	_ellipse(c + Vector2(0, k * 0.4), k * 0.55, k * 0.55, col)
	_ellipse(c + Vector2(0, -k * 0.2), k * 0.6, k * 0.55, Color("f1d6c4"))
	# 헐렁한 투구와 뿔
	_poly(PackedVector2Array([c + Vector2(-k * 0.75, -k * 0.15), c + Vector2(-k * 0.65, -k * 0.85), c + Vector2(0, -k * 1.05), c + Vector2(k * 0.65, -k * 0.85), c + Vector2(k * 0.75, -k * 0.15), c + Vector2(k * 0.5, -k * 0.35), c + Vector2(-k * 0.5, -k * 0.35)]), Color("4a4660"))
	_poly(PackedVector2Array([c + Vector2(-k * 0.6, -k * 0.8), c + Vector2(-k * 0.95, -k * 1.35), c + Vector2(-k * 0.3, -k * 0.95)]), Color("e8d9a8"))
	_poly(PackedVector2Array([c + Vector2(k * 0.6, -k * 0.8), c + Vector2(k * 0.95, -k * 1.35), c + Vector2(k * 0.3, -k * 0.95)]), Color("e8d9a8"))
	_eyes(c + Vector2(0, -k * 0.2), k * 0.25, k * 0.15, Color.WHITE)
	draw_arc(c + Vector2(0, -k * 0.02), k * 0.16, 0.3, PI - 0.3, 8, C_INK, 2.5)
	draw_circle(c + Vector2(-k * 0.38, -k * 0.05), k * 0.08, Color(1, 0.5, 0.55, 0.6))
	draw_circle(c + Vector2(k * 0.38, -k * 0.05), k * 0.08, Color(1, 0.5, 0.55, 0.6))

func _rar_col(rid: String) -> Color:
	return Rules.rarity_color(rid, game.cfg)

func _draw_item_tile(id: String, rc: Rect2) -> void:
	var base := Rules.gear_base(id)
	var tex := _img("items", base)
	var col := Color("3f6aa0")
	var glyph := "?"
	var border := Color(1, 1, 1, 0.35)
	var bw := 2
	if game.d["gear"].has(base):
		var gd: Dictionary = game.d["gear"][base]
		glyph = gd["glyph"]
		if Rules.rarity_idx(gd["rarity"], game.cfg) > 0:
			border = _rar_col(gd["rarity"])
			bw = 3
	elif game.d["traps"].has(base):
		glyph = game.d["traps"][base]["glyph"]
		col = Color("a8473f")
	_panel(rc, col, border, 10, bw)
	if tex != null:
		var isz := minf(rc.size.x - 8.0, rc.size.y - 20.0)
		draw_texture_rect(tex, Rect2(rc.position + Vector2((rc.size.x - isz) * 0.5, 3), Vector2(isz, isz)), false)
		if rc.size.y >= 60.0:
			_text_c(game.item_name(id), Vector2(rc.get_center().x, rc.end.y - 10), 12, Color(1, 1, 1, 0.9))
	else:
		_text_c(glyph, rc.get_center() + Vector2(0, -2), int(rc.size.y * 0.5))
		_text_c(game.item_name(id), Vector2(rc.get_center().x, rc.end.y - 10), 12, Color(1, 1, 1, 0.85))
	var pl := Rules.gear_plus(id)
	if pl > 0:
		_text("+%d" % pl, rc.position + Vector2(rc.size.x - 26, 17), 16, C_GOLD)

# ---------- 좌표 ----------
func room_rect(r: int) -> Rect2:
	return Rect2(20, ROOM_Y + (3 - r) * (ROOM_H + 2), 680, ROOM_H)

func slot_rect(r: int, s: int) -> Rect2:
	return Rect2(112 + s * 92, room_rect(r).position.y + 12, 86, 134)

func bench_rect(i: int) -> Rect2:
	return Rect2(20 + i * 96, BENCH_Y, 88, 88)

func inv_rect(i: int) -> Rect2:
	return Rect2(352 + i * 88, BENCH_Y, 82, 88)

func entrance_rect() -> Rect2:
	return Rect2(20, ROOM_Y + 4 * (ROOM_H + 2), 680, 40)

func hit_loc(p: Vector2) -> Dictionary:
	for r in game.run["rooms"].size():
		for s in game.run["rooms"][r]["slots"].size():
			if slot_rect(r, s).has_point(p):
				return game.loc_room(r, s)
	for i in game.run["bench"].size():
		if bench_rect(i).has_point(p):
			return game.loc_bench(i)
	return {}

func hit_inv(p: Vector2) -> int:
	for i in game.run["inv"].size():
		if inv_rect(i).has_point(p):
			return i
	return -1

func hit_room(p: Vector2) -> int:
	for r in game.run["rooms"].size():
		if room_rect(r).has_point(p):
			return r
	return -1

func loc_center(loc: Dictionary) -> Vector2:
	var rc: Rect2 = bench_rect(loc["s"]) if loc["k"] == "bench" else slot_rect(loc["r"], loc["s"])
	return rc.position + Vector2(rc.size.x * 0.5, 54 if loc["k"] == "room" else 40)

func hero_target(idx: int, r: int, boss: bool) -> Vector2:
	var rc := room_rect(r)
	return Vector2(676 - (idx % 4) * 56, rc.position.y + 44 + (idx / 4) * 64)

func _can_merge(loc: Dictionary) -> bool:
	return game.can_star_merge(loc) or not game.recipe_options(loc).is_empty()

var nosave_demo := false

const COACH := {
	"battle": "전투 중에도 도울 수 있어요!\n용사를 누르면 견제(준비 중인 기술 끊기), 수하를 누르면 보호막. 아래 기세 막대가 차면 마왕 스킬 버튼도 써 보세요.",
	"merge": "같은 수하 3마리를 모으면 ★업! 서로 다른 두 수하는 조합해서 더 높은 등급이 돼요. 수하를 눌러 확인해 보세요.",
	"match": "속성 상성이 있어요. 용암→늪→어둠→얼음→용암 순서로 이겨요. 아래 '다음 용사'의 속성 점을 보고 이기는 속성 수하를 두세요.",
	"loot": "전리품을 하나 골라요. 장비는 수하에게, 함정은 방의 빈 칸에 끌어다 놓으면 돼요.",
	"boss": "보스 웨이브예요! 마왕과 강한 수하를 앞쪽 방에 모아 두세요. 마왕이 쓰러지면 곳간이 흔들려요.",
}

func _coach_id() -> String:
	if show_help or show_curses or coach_t > 0.0 or toast_t > 0.0:
		return ""
	if ph == Ph.BATTLE and sim != null and _stage.intro_done():
		return "battle"
	if ph == Ph.LOOT:
		return "loot"
	if ph == Ph.PREP:
		var w: int = int(game.run["wave"])
		if Rules.is_boss_wave(w, game.d, int(game.run.get("cycle", 1))):
			return "boss"
		if w >= 3:
			return "match"
		if w >= 2:
			return "merge"
	return ""

func _coach_check() -> void:
	var id := _coach_id()
	if id == "" or game.meta["coach"].has(id):
		return
	game.meta["coach"].append(id)
	game.save()
	coach_txt = COACH[id].replace("\\n", "\n")
	coach_t = 9.0

func _say(s: String) -> void:
	toast = s
	toast_t = 2.2

# ---------- 진행 ----------
func _open_starter() -> void:
	starter_opts = game.roll_starters().map(func(id): return {"kind": "egg", "id": id})
	starter_sel = -1
	ph = Ph.STARTER

func _start_battle() -> void:
	sim = game.start_battle()
	floats.clear()
	lines.clear()
	flash.clear()
	bags.clear()
	hero_disp.clear()
	sim.manual = true
	_stage.start(self, sim)
	for i in sim.heroes.size():
		hero_disp[sim.heroes[i]["uid"]] = Vector2(360 + (i - sim.heroes.size() * 0.5) * 50, entrance_rect().get_center().y)
	ph = Ph.BATTLE
	sfx.play("horn")
	sel = {}
	speed = 1
	end_t = -1.0

func _mon_pos(uid: int) -> Vector2:
	if ph == Ph.BATTLE:
		return _stage.mon_pos(uid)
	for r in sim.rooms.size():
		for m in sim.rooms[r]["mons"]:
			if m["uid"] == uid:
				return slot_rect(r, m["slot"]).position + Vector2(43, 54)
	return Vector2(360, 400)

func _hero_pos(uid: int) -> Vector2:
	if ph == Ph.BATTLE:
		return _stage.hero_pos(uid)
	return hero_disp.get(uid, Vector2(560, 400))

func _event_sound(e: Dictionary) -> void:
	if speed >= 8:
		return
	match e["k"]:
		"mon_hit": sfx.play("hit_big" if float(e.get("mu", 1.0)) > 1.0 else "hit", 0.06)
		"hero_hit": sfx.play("hurt", 0.06)
		"guard_hit": sfx.play("guard_hit", 0.06)
		"hero_die": sfx.play("die", 0.1)
		"mon_die": sfx.play("mdie", 0.1)
		"hero_warn": sfx.play("warn", 0.3)
		"hero_cs": sfx.play("boom", 0.2)
		"stagger": sfx.play("cancel" if e["cancel"] else "stagger", 0.1)
		"guard": sfx.play("guard", 0.1)
		"lord_skill": sfx.play("roar", 0.3)
		"trap": sfx.play("trap", 0.2)
		"core_hit": sfx.play("alarm", 0.3)
		"heal": sfx.play("heal", 0.3)
		"revive_hero", "mon_revive": sfx.play("heal", 0.3)

func _consume_events() -> void:
	for e in sim.events:
		_stage.on_event(e)
		_event_sound(e)
		match e["k"]:
			"mon_hit":
				var p := _mon_pos(e["uid"])
				flash[e["uid"]] = 0.15
				var mu_a: float = float(e.get("mu", 1.0))
				floats.append({"pos": p + Vector2(randf_range(-14, 14), -46), "txt": str(e["v"]) + ("!" if mu_a > 1.0 else ""), "col": C_GOLD if mu_a > 1.0 else (C_DIM if mu_a < 1.0 else C_TEXT), "t": 0.7})
				lines.append({"a": _hero_pos(e["src"]), "b": p, "col": Color(1, 1, 1, 0.7), "t": 0.1})
			"hero_hit":
				var hp := _hero_pos(e["uid"])
				flash[e["uid"]] = 0.15
				floats.append({"pos": hp + Vector2(randf_range(-10, 10), -40), "txt": "-" + str(e["v"]) + ("!" if float(e.get("mu", 1.0)) > 1.0 else ""), "col": C_RED if float(e.get("mu", 1.0)) >= 1.0 else Color("b88a90"), "t": 0.7})
				if e["src"] >= 0:
					lines.append({"a": _mon_pos(e["src"]), "b": hp, "col": Color(1, 0.55, 0.45, 0.8), "t": 0.1})
			"stagger":
				var sp := _hero_pos(e["uid"])
				floats.append({"pos": sp + Vector2(0, -80), "txt": "끊었다!" if e["cancel"] else "견제!", "col": C_GOLD if e["cancel"] else C_TEXT, "t": 0.9})
			"guard":
				floats.append({"pos": _mon_pos(e["uid"]) + Vector2(0, -80), "txt": "보호막", "col": Color("8fd8ff"), "t": 0.8})
			"guard_hit":
				floats.append({"pos": _mon_pos(e["uid"]) + Vector2(randf_range(-14, 14), -46), "txt": "막음 " + str(e["v"]), "col": Color("8fd8ff"), "t": 0.6})
			"hero_die":
				var dp := _hero_pos(e["uid"])
				for i in 6:
					bags.append({"pos": dp, "vel": Vector2(randf_range(-90, 90), randf_range(-260, -140)), "t": 1.1, "coin": i > 0})
				floats.append({"pos": dp + Vector2(0, -60), "txt": "가방 털기!", "col": C_GOLD, "t": 1.0})
			"heal":
				floats.append({"pos": _hero_pos(e["uid"]) + Vector2(0, -40), "txt": "+" + str(e["v"]), "col": C_GREEN, "t": 0.7})
			"trap":
				floats.append({"pos": room_rect(e["room"]).get_center(), "txt": "함정 발동!", "col": C_GOLD, "t": 1.0})
			"disarm":
				floats.append({"pos": room_rect(e["room"]).get_center(), "txt": "함정 해제됨", "col": C_DIM, "t": 1.0})
			"revive_hero", "mon_revive":
				var uid2: int = e["uid"]
				var rp := _hero_pos(uid2) if e["k"] == "revive_hero" else _mon_pos(uid2)
				floats.append({"pos": rp + Vector2(0, -50), "txt": "부활!", "col": Color("fff3a0"), "t": 1.0})
			"hero_warn":
				flash[e["uid"]] = 0.6
				floats.append({"pos": _hero_pos(e["uid"]) + Vector2(0, -78), "txt": e["name"] + " 준비!", "col": Color("ffa24a"), "t": 1.2})
			"hero_cs":
				floats.append({"pos": _hero_pos(e["uid"]) + Vector2(0, -78), "txt": e["name"] + "!", "col": C_RED, "t": 1.2})
				shake = maxf(shake, 0.25)
			"mon_stun":
				floats.append({"pos": _mon_pos(e["uid"]) + Vector2(0, -60), "txt": "기절!", "col": C_GOLD, "t": 1.1})
			"lord_skill":
				floats.append({"pos": room_rect(e["room"]).get_center() + Vector2(0, -30), "txt": e["name"] + "!", "col": Color("ffd96a"), "t": 1.3})
			"core_hit":
				shake = 0.5
				floats.append({"pos": Vector2(360, 110), "txt": "핵 -%d" % e["v"], "col": C_RED, "t": 1.4})
	sim.events.clear()

func _tick(dt: float) -> void:
	if not _stage.intro_done():
		if speed >= 16:
			_stage.skip_intro()
		_stage.update(dt)
		return
	_stage.update(dt * minf(float(speed), 3.0))
	var left := dt * speed
	if sim.manual and speed <= 2:
		for hh in sim.heroes:
			if hh["alive"] and hh["cast"] > 0.0:
				left *= 0.6
				break
	while left > 0 and not sim.done:
		var s := minf(0.05, left)
		sim.step(s)
		left -= s
		_consume_events()
	if floats.size() > 50:
		floats = floats.slice(-50)
	if lines.size() > 30:
		lines = lines.slice(-30)
	if bags.size() > 30:
		bags = bags.slice(-30)
	# 용사 이동 (방을 따라 올라간다)
	var alive: Array = sim.alive_heroes()
	var cur_r: int = mini(sim.cur, 3)
	for i in alive.size():
		var tp := hero_target(i, cur_r, false) if sim.phase != "core" else Vector2(560, 112)
		var cur: Vector2 = hero_disp.get(alive[i]["uid"], tp)
		hero_disp[alive[i]["uid"]] = cur.lerp(tp, minf(1.0, dt * 7.0 * speed))
	if sim.done and end_t < 0:
		end_t = 1.3
		var res: Dictionary = game.finish_battle(sim)
		sfx.play("lose" if res.get("over", false) or res["leaked"] else "win")
		if res.get("over", false):
			_say("던전이 무너졌다...")
		elif res["leaked"]:
			_say("핵을 공격당했다! -%d" % res["core_dmg"])
		else:
			_say("방어 성공!")

func _process(dt: float) -> void:
	t_anim += dt
	if ph == Ph.BOOT:
		boot_t += dt
		if boot_t >= 2.4:
			ph = Ph.TITLE
	toast_t = maxf(0.0, toast_t - dt)
	coach_t = maxf(0.0, coach_t - dt)
	if not nosave:
		music.work()
		_music_t -= dt
		if _music_t <= 0.0:
			_music_t = 0.5
			music.play("battle" if ph == Ph.BATTLE else "calm")
	if not game.ach_pending.is_empty() and ph != Ph.BATTLE and ph != Ph.BOOT:
		_say("도전과제 달성! " + ", ".join(game.ach_pending))
		game.ach_pending.clear()
		sfx.play("win")
	if ph != Ph.BOOT and not nosave_demo:
		_coach_check()
	shake = maxf(0.0, shake - dt)
	for k in flash.keys():
		flash[k] -= dt
		if flash[k] <= 0:
			flash.erase(k)
	for f in floats:
		f["t"] -= dt
	floats = floats.filter(func(f): return f["t"] > 0)
	for l in lines:
		l["t"] -= dt
	lines = lines.filter(func(l): return l["t"] > 0)
	for b in bags:
		b["t"] -= dt
		b["vel"].y += 520.0 * dt
		b["pos"] += b["vel"] * dt
	bags = bags.filter(func(b): return b["t"] > 0)
	if ph == Ph.LOOT:
		t_loot += dt
	if ph == Ph.BATTLE and sim != null:
		_tick(dt)
		if end_t >= 0:
			end_t -= dt
			if end_t < 0:
				if game.run["over"]:
					ph = Ph.OVER
				elif game.run["cleared"]:
					ph = Ph.CLEAR
				else:
					ph = Ph.LOOT
					t_loot = 0.0
	queue_redraw()

# ---------- 입력 (마우스 이벤트만: 터치는 마우스로 변환됨) ----------
func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		_go_back()
		return
	if ph == Ph.DEX and event is InputEventMouseButton and event.pressed and (event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN):
		dex_scroll = clampf(dex_scroll + (-70.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 70.0), 0.0, dex_max)
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var p: Vector2 = make_input_local(event).position
		if event.pressed:
			_press(p)
		else:
			_release(p)
			# 손을 뗄 때마다 판을 저장 (앱을 꺼도 이어하기 가능). 전투 중에는 직전 준비 상태가 남는다.
			if ph == Ph.PREP or ph == Ph.LOOT:
				game.save_run()
	elif event is InputEventMouseMotion and not dex_pd.is_empty():
		var my: float = make_input_local(event).position.y
		if absf(my - dex_pd["y"]) > 12.0:
			dex_pd["moved"] = true
		if dex_pd["moved"]:
			dex_scroll = clampf(dex_pd["s"] - (my - dex_pd["y"]), 0.0, dex_max)
	elif event is InputEventMouseMotion and not drag.is_empty():
		drag["pos"] = make_input_local(event).position

func _go_back() -> void:
	if show_ach:
		show_ach = false
	elif show_help:
		show_help = false
	elif show_curses:
		show_curses = false
	elif ph == Ph.DEX or ph == Ph.CASTLE or ph == Ph.STARTER:
		ph = Ph.TITLE
	elif ph == Ph.PREP:
		ph = Ph.TITLE
		sel = {}
		_say("저장됐어요. 이어하기로 돌아올 수 있어요")

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_go_back()
	elif what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_WM_CLOSE_REQUEST:
		# 탭을 숨기거나 앱을 내릴 때 저장
		if game != null and not nosave:
			game.save()
			if ph == Ph.PREP or ph == Ph.LOOT:
				game.save_run()

var _press_pos := Vector2.ZERO

func _export_code() -> void:
	var code: String = game.export_code()
	DisplayServer.clipboard_set(code)
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.prompt('아래 저장 코드를 전부 복사해서 다른 기기에서 붙여 넣으세요', %s)" % JSON.stringify(code))
	_say("저장 코드를 복사했어요 (%d자)" % code.length())

func _import_code() -> void:
	var code := ""
	if OS.has_feature("web"):
		var res: Variant = JavaScriptBridge.eval("window.prompt('보내기로 받은 저장 코드를 붙여 넣으세요. 지금 진행 상황은 덮어써져요.')")
		code = res if res is String else ""
	else:
		code = DisplayServer.clipboard_get()
	if code.strip_edges() == "":
		_say("가져올 코드가 없어요")
		return
	if game.import_code(code):
		ov_pick = clampi(game.d["overlord_order"].find(game.meta["overlord"]), 0, game.d["overlord_order"].size() - 1)
		_say("저장을 불러왔어요!")
	else:
		_say("올바른 저장 코드가 아니에요")

# 전투 중 화면을 눌러 개입: 용사 = 견제(기술 끊기), 수하 = 보호막
func _stage_tap(p: Vector2) -> void:
	if sim == null or sim.done or not _stage.intro_done():
		return
	var best_d := 64.0
	var best_hero := -1
	var best_mon := -1
	for h in sim.alive_heroes():
		var dd: float = (_stage.hero_pos(h["uid"]) + Vector2(0, 10)).distance_to(p)
		if dd < best_d:
			best_d = dd
			best_hero = h["uid"]
			best_mon = -1
	if sim.cur < sim.rooms.size():
		for m in sim.alive_mons(sim.cur):
			var dm: float = (_stage.mon_pos(m["uid"]) + Vector2(0, 10)).distance_to(p)
			if dm < best_d:
				best_d = dm
				best_mon = m["uid"]
				best_hero = -1
	if best_hero >= 0:
		if not sim.do_stagger(best_hero):
			_say("기세가 부족해요" if sim.cmd < float(sim.cfg["cmd_stagger_cost"]) else "지금은 쓸 수 없어요")
	elif best_mon >= 0:
		if not sim.do_guard(best_mon):
			_say("기세가 부족해요" if sim.cmd < float(sim.cfg["cmd_guard_cost"]) else "지금은 쓸 수 없어요")

func _press(p: Vector2) -> void:
	_press_pos = p
	coach_t = 0.0
	if ph != Ph.BATTLE:
		sfx.play("click", 0.08)
	if ph == Ph.BOOT:
		if boot_t > 0.5:
			ph = Ph.TITLE
		return
	drag = {}
	dex_pd = {}
	# 도감 목록: 눌러서 끌면 스크롤, 그냥 떼면 선택
	if ph == Ph.DEX and not _modal and _dex_region().has_point(p):
		dex_pd = {"y": p.y, "s": dex_scroll, "moved": false, "p": p}
		return
	for i in range(buttons.size() - 1, -1, -1):
		var b: Dictionary = buttons[i]
		if _modal and not b["m"]:
			continue
		if b["rect"].has_point(p):
			if b["enabled"]:
				_on_button(b["id"], b["arg"])
			return
	if ph != Ph.PREP or _modal:
		return
	var loc := hit_loc(p)
	if not loc.is_empty() and game.get_mon(loc) != null:
		drag = {"k": "mon", "loc": loc, "pos": p, "start": p}
		return
	if not loc.is_empty() and loc["k"] == "room":
		sel = {"k": "slot", "loc": loc}
		return
	var ii := hit_inv(p)
	if ii >= 0 and game.run["inv"][ii] != "":
		drag = {"k": "inv", "i": ii, "pos": p, "start": p}

func _release(p: Vector2) -> void:
	if not dex_pd.is_empty():
		var pd: Dictionary = dex_pd
		dex_pd = {}
		if not pd["moved"]:
			for i in range(buttons.size() - 1, -1, -1):
				var b: Dictionary = buttons[i]
				if b["id"] == "dexsel" and b["rect"].has_point(p) and b["enabled"]:
					_on_button(b["id"], b["arg"])
					break
		return
	if drag.is_empty():
		return
	var d := drag
	drag = {}
	var moved: bool = (p - d["start"]).length() > 14.0
	if not moved:
		_tap(d, p)
		return
	if d["k"] == "mon":
		if p.y >= BENCH_Y - 4 and p.y < INFO.position.y:
			var v: int = game.sell(d["loc"])
			if v > 0:
				_say("수하를 놓아주었다 (마석 +%d)" % v)
			else:
				_say("마왕은 놓아줄 수 없어요")
			sel = {}
			return
		var loc := hit_loc(p)
		if not loc.is_empty():
			game.move(d["loc"], loc)
			sel = {"k": "mon", "loc": loc}
	else:
		var j := hit_inv(p)
		if j >= 0 and j != d["i"] and game.run["inv"][j] != "" and game.d["gear"].has(Rules.gear_base(game.run["inv"][d["i"]])):
			_say(game.merge_gear(d["i"], j))
			sel = {}
			return
		var err := _apply_inv(d["i"], p)
		if err != "":
			_say(err)

func _apply_inv(i: int, p: Vector2) -> String:
	var id: String = game.run["inv"][i]
	var loc := hit_loc(p)
	if game.d["gear"].has(Rules.gear_base(id)):
		if not loc.is_empty() and game.get_mon(loc) != null:
			var e: String = game.equip(i, loc)
			if e == "":
				_say("%s 착용" % game.item_name(id))
			return e
		return "장비는 몬스터에게 놓아주세요"
	var r := hit_room(p)
	if r >= 0 and loc.is_empty():
		var e2: String = game.set_trap(i, r)
		if e2 == "":
			_say("%d방에 %s 설치" % [r + 1, game.item_name(id)])
		return e2
	return "함정은 방 빈 곳에 놓아주세요"

func _tap(d: Dictionary, p: Vector2) -> void:
	if d["k"] == "mon":
		var cur: Dictionary = sel
		# 선택된 보관함 아이템이 있으면 이 몬스터에게 적용
		if cur.get("k", "") == "inv" and game.d["gear"].has(Rules.gear_base(game.run["inv"][cur["i"]])):
			var e: String = game.equip(cur["i"], d["loc"])
			if e != "":
				_say(e)
			sel = {"k": "mon", "loc": d["loc"]}
			return
		sel = {"k": "mon", "loc": d["loc"]}
	else:
		sel = {"k": "inv", "i": d["i"]}

func _on_button(id: String, arg: Variant) -> void:
	match id:
		"ov":
			ov_pick = int(arg)
		"start":
			if game.overlord_unlocked(game.d["overlord_order"][ov_pick]):
				_open_starter()
				if not game.meta["tutorial"]:
					show_help = true
					help_short = true
		"cyc-":
			game.change_cycle(-1)
		"cyc+":
			game.change_cycle(1)
		"castle":
			ph = Ph.CASTLE
			castle_tab = 0
		"ctab":
			castle_tab = int(arg)
		"cbuy":
			_say(game.buy_castle(String(arg)))
		"cbuyrelic":
			_say(game.buy_relic(String(arg)))
		"crelic":
			game.equip_relic(String(arg))
		"curses":
			show_curses = true
		"exit":
			_go_back()
		"curse_ok":
			show_curses = false
		"continue":
			if game.resume_run():
				ov_pick = maxi(0, game.d["overlord_order"].find(game.run["overlord"]))
				sel = {}
				if not game.run.get("loot", []).is_empty() and int(game.run.get("picks", 0)) > 0:
					ph = Ph.LOOT
					t_loot = 0.0
				else:
					ph = Ph.PREP
				_say("이어서 시작해요")
		"dex":
			ph = Ph.DEX
			dex_sel = ""
			dex_tab = 0
			dex_scroll = 0.0
		"ach":
			show_ach = true
		"ach_ok":
			show_ach = false
		"help":
			show_help = true
			help_short = false
		"help_ok":
			show_help = false
			if not game.meta["tutorial"]:
				game.meta["tutorial"] = true
				game.save()
		"back":
			ph = Ph.TITLE
		"starter":
			starter_sel = int(arg)
		"go":
			if starter_sel >= 0:
				var sel_o: Dictionary = starter_opts[starter_sel] if starter_sel < 3 else {"kind": "ghost", "idx": starter_sel - 3}
				game.new_run(game.d["overlord_order"][ov_pick], sel_o)
				ph = Ph.PREP
				sel = {}
		"battle":
			if not game.has_monsters():
				_say("몬스터를 한 마리 이상 배치하세요")
			else:
				_start_battle()
		"speed":
			speed = 1 if speed >= 4 else speed * 2
		"skip":
			speed = 16
			if sim != null:
				sim.manual = false
		"lord":
			if sim != null and not sim.do_lord():
				_say("마왕 스킬을 쓸 수 없어요")
		"stage":
			_stage_tap(_press_pos)
		"code_out":
			_export_code()
		"code_in":
			_import_code()
		"sound":
			sfx.enabled = not sfx.enabled
			music.enabled = sfx.enabled
			game.meta["sound"] = sfx.enabled
			game.save()
			sfx.play("click")
		"loot":
			sfx.play("coin")
			var msg: String = game.take_loot(int(arg))
			_say(msg)
			if game.run["loot"].is_empty():
				ph = Ph.PREP
		"title":
			ph = Ph.TITLE
		"slot+":
			var e: String = game.expand_slot(int(arg))
			if e != "":
				_say(e)
		"elem":
			var e2: String = game.change_element(int(arg))
			if e2 != "":
				_say(e2)
		"untrap":
			game.remove_trap(int(arg))
		"ungear":
			if not game.unequip(sel["loc"], str(arg)):
				_say("보관함이 가득 찼어요")
		"starup":
			_say(game.star_merge(sel["loc"]))
			sel = {}
		"combine":
			var cmsg: String = game.combine(sel["loc"], arg)
			_say(cmsg)
			sel = {"k": "mon", "loc": sel["loc"]}
		"lordup":
			_say(game.upgrade_lord())
		"slotup":
			var sl: Dictionary = arg
			_say(game.upgrade_slot(sl["r"], sl["s"]))
		"dextab":
			dex_tab = int(arg)
			dex_scroll = 0.0
			dex_sel = ""
		"devour":
			var pair: Array = arg
			_say(game.devour(pair[0], pair[1]))
			sel = {}
		"dexsel":
			dex_sel = str(arg)
		"room":
			sel = {"k": "room", "r": int(arg)}

# ---------- 그리기 ----------
func _draw() -> void:
	buttons.clear()
	_modal = false
	draw_rect(Rect2(-300, -400, W + 600, H + 800), C_BG)
	if game == null:
		return
	var off := Vector2.ZERO
	_shake_off = Vector2.ZERO
	if shake > 0:
		off = Vector2(randf_range(-4, 4), randf_range(-4, 4)) * shake * 2.0
		_shake_off = off
		draw_set_transform(off, 0, Vector2.ONE)
	match ph:
		Ph.TITLE: _draw_title()
		Ph.STARTER: _draw_starter()
		Ph.DEX: _draw_dex()
		Ph.CASTLE: _draw_castle()
		Ph.BOOT: _draw_boot()
		_: _draw_dungeon()
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	if show_help:
		_draw_help()
	if show_ach:
		_draw_ach()
	if show_curses:
		_draw_curses()
	if coach_t > 0.0 and not show_help:
		var ca := minf(1.0, coach_t * 2.0)
		_panel(Rect2(40, 470, 640, 190), Color(0.1, 0.09, 0.16, 0.94 * ca), Color(C_GOLD.r, C_GOLD.g, C_GOLD.b, ca), 18, 3)
		_text_c("TIP", Vector2(360, 504), 20, Color(C_GOLD.r, C_GOLD.g, C_GOLD.b, ca))
		_para(coach_txt, Vector2(70, 536), 23, Color(1, 1, 1, ca), 580, 32)
		_text_c("화면을 누르면 닫혀요", Vector2(360, 640), 15, Color(1, 1, 1, 0.4 * ca))
	if toast_t > 0:
		var a := minf(1.0, toast_t * 2.0)
		_panel(Rect2(60, 600, 600, 60), Color(0, 0, 0, 0.82 * a), Color(0, 0, 0, 0), 14, 0)
		_text_c(toast, Vector2(360, 630), 24, Color(1, 1, 1, a))

func _draw_ach() -> void:
	_modal = true
	draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, 0.78))
	_panel(Rect2(30, 60, 660, 1160), C_PANEL, C_GOLD, 22, 3)
	var list: Array = game.d["achievements"]
	var done := 0
	for a in list:
		if game.meta["ach"].has(a["id"]):
			done += 1
	_text_c("도전과제  %d/%d" % [done, list.size()], Vector2(360, 110), 36, C_GOLD)
	var y := 150.0
	for a in list:
		var ok: bool = game.meta["ach"].has(a["id"])
		var cur: int = mini(game.ach_value(a["key"]), int(a["goal"]))
		_panel(Rect2(48, y, 624, 62), Color("2a2640") if not ok else Color("2c3a2c"), Color(1, 1, 1, 0.12), 10, 2)
		_text(a["name"], Vector2(66, y + 26), 22, C_GOLD if ok else C_TEXT)
		_text(a["desc"], Vector2(66, y + 51), 16, C_DIM)
		if ok:
			_text("완료", Vector2(0, y + 40), 22, C_GREEN, 650, HORIZONTAL_ALIGNMENT_RIGHT)
		else:
			_text("%d / %d" % [cur, int(a["goal"])], Vector2(0, y + 30), 20, C_TEXT, 650, HORIZONTAL_ALIGNMENT_RIGHT)
			_text("%s +%d" % [game.currency_name(), int(a["reward"])], Vector2(0, y + 54), 15, Color("9fd8ff"), 650, HORIZONTAL_ALIGNMENT_RIGHT)
		y += 68.0
	_btn("ach_ok", Rect2(210, 1140, 300, 56), "닫기", true, C_BTN, 28)

func _draw_help() -> void:
	_modal = true
	draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, 0.75))
	_panel(Rect2(40, 150, 640, 1000), C_PANEL, C_GOLD, 22, 3)
	_text_c("마왕의 곳간 이용법", Vector2(360, 205), 36, C_GOLD)
	var tips := ["용사 파티가 아래 입구에서 위쪽 핵(곳간)을 노리고 쳐들어와요. 입구에서 가까운 1방부터 차례로 돌파해요.",
		"방마다 몬스터를 배치하세요. 끌어서 옮길 수 있고, 방 속성이 같으면 강해지고 상극이면 약해져요.",
		"쓰러뜨린 용사의 가방에서 전리품을 골라 던전을 키워요. 직업마다 가방 속 물건이 달라요.",
		"장비는 몬스터에게, 함정은 방 빈 곳에 끌어 놓으세요. 몬스터를 탭하면 정보가 보여요.",
		"마왕도 던전에서 함께 싸워요! 마왕을 탭해 마석으로 강화하고, 위험하면 뒤쪽 방으로 옮기세요. 쓰러지면 곳간이 흔들려요.",
		"같은 몬스터 3마리는 ★업, 서로 다른 둘은 조합해서 더 높은 등급이 돼요. 몬스터를 탭하면 버튼이 나와요.",
		"속성 상성이 있어요. 용암→늪→어둠→얼음→용암 순서로 이겨요. 다음 용사의 속성을 보고 이기는 속성 수하를 배치하세요.",
		"10웨이브를 막으면 다음 차수가 열려요. 용사가 더 강해지고 새 기술을 쓰며, 던전엔 저주가 걸려요. 판이 끝나면 곳간의 미련을 받아 마왕의 성에서 영구 강화하세요.",
		"던전이 무너져도 가장 활약한 수하 2마리가 유령이 되어 다음 판에 돌아와요.",
		"전투 중에도 도울 수 있어요! 기세가 쌓이면 용사를 눌러 견제(준비 중인 기술을 끊기), 수하를 눌러 보호막, 아래 버튼으로 마왕 스킬을 써요."]
	if help_short:
		tips = [tips[0], tips[1], tips[2], tips[9]]
		_text_c("나머지는 하다 보면 그때그때 알려드려요", Vector2(360, 1020), 20, C_DIM)
	var y := 262.0
	for i in tips.size():
		_text("%d." % (i + 1), Vector2(70, y), 24, C_GOLD)
		y = _para(tips[i], Vector2(110, y), 22, C_TEXT, 540, 32) + 14
	_btn("help_ok", Rect2(210, 1060, 300, 70), "알겠어요", true, C_BTN, 30)

func _draw_title() -> void:
	_text_c(game.cfg["title"], Vector2(360, 120), 66, C_GOLD)
	_text_c("용사의 가방을 털어 던전을 키우는 마왕 이야기", Vector2(360, 186), 22, C_DIM)
	var ids: Array = game.d["overlord_order"]
	for i in ids.size():
		var od: Dictionary = game.d["overlords"][ids[i]]
		var rc := Rect2(30 + i * 225, 240, 210, 380)
		var on := i == ov_pick
		var unlocked: bool = game.overlord_unlocked(ids[i])
		_panel(rc, C_PANEL, C_GOLD if on else Color(1, 1, 1, 0.12), 18, 4 if on else 2)
		var cen := Vector2(rc.get_center().x, rc.position.y + 110)
		if unlocked:
			_draw_overlord(ids[i], cen, 130)
		else:
			_ellipse(cen, 50, 60, Color("2e2a42"))
			_text_c("?", cen, 60, C_DIM)
		_text_c(od["name"] if unlocked else "???", Vector2(cen.x, rc.position.y + 225), 32)
		if unlocked:
			_para(od["desc"], Vector2(rc.position.x + 18, rc.position.y + 262), 17, C_GOLD, 176, 22)
			_text_c("체력 %d 공격 %d" % [od["hp"] * game.cfg["mon_mult"], od["atk"] * game.cfg["mon_mult"]], Vector2(cen.x, rc.position.y + 326), 16, C_TEXT)
			_text_c(od["skill_name"], Vector2(cen.x, rc.position.y + 350), 16, C_GREEN)
		else:
			_text_c("해금 조건", Vector2(cen.x, rc.position.y + 280), 18, C_DIM)
			_text_c(od["unlock"], Vector2(cen.x, rc.position.y + 310), 20, C_DIM)
		_area("ov", rc, i)
	var cyc_t: int = game.sel_cycle()
	_text_c("최고 기록 %d웨이브   클리어 %d회   도감 %d/%d" % [game.meta["best"], game.meta["clears"], game.meta["owned"].size(), game.d["monster_order"].size()], Vector2(360, 652), 20, C_DIM)
	_btn("cyc-", Rect2(110, 676, 110, 56), "이전", cyc_t > 1, Color("4a4468"), 22)
	_btn("cyc+", Rect2(500, 676, 110, 56), "다음", cyc_t < int(game.meta["cycle"]), Color("4a4468"), 22)
	_text_c("원정 %d차%s" % [cyc_t, " (무한)" if cyc_t > int(game.d["cycle"]["ending_cycle"]) else ""], Vector2(360, 698), 30, C_GOLD)
	var cn: Array = Rules.curses_for(cyc_t, game.d).map(func(id): return _curse_name(id))
	_text_c("용사 +%d%%  저주: %s" % [int(round((Rules.cycle_hero_mult(cyc_t, game.d) - 1.0) * 100)), " · ".join(cn) if not cn.is_empty() else "없음"], Vector2(360, 750), 17, C_RED if not cn.is_empty() else C_DIM)
	var sv: Dictionary = game.saved_run()
	var unlocked_ov: bool = game.overlord_unlocked(ids[ov_pick])
	var y := 780.0
	if not sv.is_empty():
		_btn("continue", Rect2(150, y, 420, 90), "이어하기  %d웨이브 (%d차)" % [int(sv["wave"]), int(sv.get("cycle", 1))], true, Color("3f8f5a"), 32)
		_text_c("%s · 핵 %d · 마석 %d" % [game.d["overlords"][sv["overlord"]]["name"], int(sv["core"]), int(sv["mana"])], Vector2(360, y + 108), 18, C_DIM)
		y += 128.0
		_btn("start", Rect2(150, y, 420, 70), "새로 시작 (저장 삭제)", unlocked_ov, C_BTN, 28)
		y += 90.0
	else:
		_btn("start", Rect2(150, y, 420, 96), "던전 열기", unlocked_ov, C_BTN, 40)
		y += 118.0
	_btn("dex", Rect2(30, y, 150, 70), "도감", true, Color("4a4468"), 24)
	_btn("sound", Rect2(600, 24, 100, 46), "소리 켬" if sfx.enabled else "소리 끔", true, Color("3a3550"), 20)
	_btn("code_out", Rect2(20, 24, 110, 46), "저장 내보내기", true, Color("3a3550"), 16)
	_btn("code_in", Rect2(138, 24, 110, 46), "저장 가져오기", true, Color("3a3550"), 16)
	_btn("castle", Rect2(200, y, 160, 70), "마왕의 성", true, Color("8a5a2a"), 22)
	_btn("ach", Rect2(380, y, 150, 70), "도전과제", true, Color("4a4468"), 22)
	_btn("help", Rect2(550, y, 140, 70), "이용법", true, Color("4a4468"), 22)
	var hist: Array = game.meta.get("history", [])
	if not hist.is_empty():
		_text_c("최근 원정", Vector2(360, y + 160), 18, C_DIM)
		for k in mini(hist.size(), 3):
			var hh: Dictionary = hist[hist.size() - 1 - k]
			var oname: String = game.d["overlords"].get(hh["ov"], {}).get("name", "?")
			var res_s := "클리어" if hh["clear"] else "%d웨이브에서 패배" % int(hh["wave"])
			_text_c("%d차 · %s · %s" % [int(hh["cycle"]), oname, res_s], Vector2(360, y + 192 + k * 30), 18, C_GOLD if hh["clear"] else C_TEXT)
	_text_c("%s %d   ·   유령 %d마리 대기 중" % [game.currency_name(), int(game.meta["regret"]), game.meta["ghosts"].size()], Vector2(360, y + 104), 22, Color("9fd8ff") if not game.meta["ghosts"].is_empty() else C_DIM)

func _curse_name(id: String) -> String:
	for c in game.d["cycle"]["curses"]:
		if c["id"] == id:
			return c["name"]
	return id

# ---------- 마왕의 성 (영구 강화) ----------
func _draw_castle() -> void:
	_text_c("마왕의 성", Vector2(360, 56), 44, C_GOLD)
	_text_c("%s  %d" % [game.currency_name(), int(game.meta["regret"])], Vector2(360, 108), 26, Color("9fd8ff"))
	var tabs := ["곳간 강화", "유물 (1개 장착)"]
	for i in 2:
		_btn("ctab", Rect2(24 + i * 340, 136, 332, 56), tabs[i], true, C_BTN if castle_tab == i else Color("3a3550"), 24, i)
	var y := 214.0
	if castle_tab == 0:
		for e in game.d["cycle"]["castle"]:
			var lv: int = game.castle_lv(e["id"])
			var cost: int = game.castle_cost(e["id"])
			_panel(Rect2(24, y, 672, 90), C_PANEL, Color(1, 1, 1, 0.12), 14, 2)
			_text(e["name"], Vector2(44, y + 36), 26)
			_text("Lv %d/%d" % [lv, int(e["max"])], Vector2(260, y + 36), 20, C_GOLD)
			_text(e["desc"], Vector2(44, y + 68), 18, C_DIM)
			_btn("cbuy", Rect2(550, y + 12, 130, 66), "최대" if cost < 0 else "강화 %d" % cost, cost >= 0 and int(game.meta["regret"]) >= cost, Color("8a5a2a"), 24, e["id"])
			y += 100.0
	else:
		for e in game.d["cycle"]["relics"]:
			var own: bool = game.meta["relics"].has(e["id"])
			var eq: bool = game.meta["relic_eq"] == e["id"]
			_panel(Rect2(24, y, 672, 90), C_PANEL, C_GOLD if eq else Color(1, 1, 1, 0.12), 14, 3 if eq else 2)
			_text(e["name"], Vector2(44, y + 36), 26)
			_text(e["desc"], Vector2(44, y + 68), 18, C_DIM)
			if own:
				_btn("crelic", Rect2(550, y + 12, 130, 66), "해제" if eq else "장착", true, Color("3f8f5a") if not eq else Color("6a4fd8"), 24, e["id"])
			else:
				_btn("cbuyrelic", Rect2(550, y + 12, 130, 66), "구매 %d" % int(e["cost"]), int(game.meta["regret"]) >= int(e["cost"]), Color("8a5a2a"), 22, e["id"])
			y += 100.0
	_btn("back", Rect2(210, 1170, 300, 80), "돌아가기", true, C_BTN, 30)

func _draw_curses() -> void:
	_modal = true
	draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, 0.75))
	_panel(Rect2(40, 260, 640, 620), C_PANEL, C_RED, 22, 3)
	var cyc: int = int(game.run.get("cycle", 1))
	_text_c("원정 %d차" % cyc, Vector2(360, 320), 40, C_GOLD)
	_text_c("용사 능력 +%d%%" % int(round((Rules.cycle_hero_mult(cyc, game.d) - 1.0) * 100)), Vector2(360, 372), 24)
	var y := 430.0
	var active: Array = game.mods().get("curses", [])
	if active.is_empty():
		_text_c("걸린 저주가 없어요", Vector2(360, y + 20), 24, C_DIM)
	for c in game.d["cycle"]["curses"]:
		if not active.has(c["id"]):
			continue
		var extra := ""
		if c["id"] == "el":
			extra = " (%s)" % _ename(game.mods()["curse_el"])
		_text(c["name"] + extra, Vector2(80, y), 24, C_RED)
		_text(c["desc"], Vector2(80, y + 28), 18, C_DIM)
		y += 62.0
	var rel: String = game.mods().get("relic", "")
	if rel != "":
		_text("유물: " + game.relic_def(rel)["name"], Vector2(80, 820), 22, C_GOLD)
	_btn("curse_ok", Rect2(210, 840, 300, 64), "닫기", true, C_BTN, 26)

func _draw_starter() -> void:
	_text_c("함께 시작할 수하를 고르세요", Vector2(360, 80), 36, C_GOLD)
	var cs_ids: Array = Rules.curses_for(game.sel_cycle(), game.d)
	if cs_ids.is_empty():
		_text_c("알에서 갓 깨어난 수하들이에요", Vector2(360, 124), 20, C_DIM)
	else:
		_text_c("%d차 원정  저주: %s" % [game.sel_cycle(), " · ".join(cs_ids.map(func(id): return _curse_name(id)))], Vector2(360, 124), 18, C_RED)
	for i in starter_opts.size():
		var id: String = starter_opts[i]["id"]
		var md: Dictionary = game.d["monsters"][id]
		var rc := Rect2(24 + i * 228, 170, 216, 360)
		var on := starter_sel == i
		_panel(rc, C_PANEL, C_GOLD if on else Color(1, 1, 1, 0.12), 18, 4 if on else 2)
		_draw_monster(id, rc.position + Vector2(108, 100), 110)
		_text_c(md["name"], Vector2(rc.get_center().x, rc.position.y + 190), 28)
		_chip(_ename(md["element"]), Rect2(rc.position.x + 68, rc.position.y + 214, 80, 26), _ec(md["element"]).darkened(0.3))
		_text_c("체력 %d  공격 %d" % [md["hp"] * game.cfg["mon_mult"], md["atk"] * game.cfg["mon_mult"]], Vector2(rc.get_center().x, rc.position.y + 262), 18, C_DIM)
		_para(md["desc"], Vector2(rc.position.x + 14, rc.position.y + 296), 17, C_TEXT, 190, 24)
		_area("starter", rc, i)
	var gy := 560.0
	var ghosts: Array = game.meta["ghosts"]
	if not ghosts.is_empty():
		_text_c("유령으로 돌아온 수하 (약하지만 처음 한 번 부활해요)", Vector2(360, gy), 22, Color("9fd8ff"))
		var start := maxi(0, ghosts.size() - 3)
		for k in range(start, ghosts.size()):
			var gi := k - start
			var g: Dictionary = ghosts[k]
			var md2: Dictionary = game.d["monsters"][g["id"]]
			var rc2 := Rect2(24 + gi * 228, gy + 34, 216, 230)
			var idx := 3 + k
			var on2 := starter_sel == idx
			_panel(rc2, Color("1d2a3d"), C_GOLD if on2 else Color(0.6, 0.85, 1.0, 0.35), 18, 4 if on2 else 2)
			_draw_monster(g["id"], rc2.position + Vector2(108, 72), 84, 0.0, true)
			_text_c("유령 " + md2["name"], Vector2(rc2.get_center().x, rc2.position.y + 140), 22)
			_text_c("등급 %d  (성장 보너스 있음)" % int(g["lvl"] + 1), Vector2(rc2.get_center().x, rc2.position.y + 174), 16, Color("9fd8ff"))
			_text_c("체력 +%d  공격 +%d" % [int(g["hb"]), int(g["ab"])], Vector2(rc2.get_center().x, rc2.position.y + 202), 16, C_DIM)
			_area("starter", rc2, idx)
	_btn("go", Rect2(150, 1170, 420, 84), "이 수하와 시작", starter_sel >= 0, C_BTN, 32)
	_btn("back", Rect2(20, 1170, 112, 84), "뒤로", true, Color("4a4468"), 26)

func _recipe_of(to: String) -> Dictionary:
	for rc in game.d["recipes"]:
		if rc["to"] == to:
			return rc
	return {}

func _mname(id: String, known: bool) -> String:
	return game.d["monsters"][id]["name"] if known else "???"

func _dex_region() -> Rect2:
	if dex_tab == 2:
		return Rect2(0, 190, W, 986 - 8)
	return Rect2(0, 146, W, 576)

# 목록이 영역 밖으로 나온 부분을 배경색으로 덮는다
func _dex_mask(rg: Rect2, content_h: float) -> void:
	dex_max = maxf(0.0, content_h - rg.size.y)
	dex_scroll = clampf(dex_scroll, 0.0, dex_max)
	draw_rect(Rect2(-300, -400, W + 600, rg.position.y + 400), C_BG)
	draw_rect(Rect2(-300, rg.end.y, W + 600, H + 400), C_BG)
	if dex_max > 0.0:
		var th := rg.size.y * rg.size.y / content_h
		var ty := rg.position.y + (rg.size.y - th) * dex_scroll / dex_max
		_panel(Rect2(W - 9, ty, 5, th), Color(1, 1, 1, 0.3), Color(0, 0, 0, 0), 3, 0)

func _dex_area(id: String, rc: Rect2, arg: Variant) -> void:
	var vis := rc.intersection(_dex_region())
	if vis.has_area():
		_area(id, vis, arg)

func _draw_dex() -> void:
	var mi: Array = game.d["monster_order"]
	if dex_tab == 0:
		_draw_dex_monsters(mi)
	elif dex_tab == 1:
		_draw_dex_heroes()
	else:
		_draw_dex_recipes()
	_text_c("도감", Vector2(360, 50), 38, C_GOLD)
	var tabs := ["몬스터 %d/%d" % [game.meta["owned"].size(), mi.size()], "용사 %d/%d" % [game.meta["seen"].size(), game.d["hero_order"].size()],
		"조합 %d/%d" % [game.meta["recipes"].size(), game.d["recipes"].size()]]
	for i in 3:
		_btn("dextab", Rect2(24 + i * 228, 84, 216, 52), tabs[i], true, C_BTN if dex_tab == i else Color("4a4468"), 22, i)
	_btn("back", Rect2(210, 1190, 300, 70), "돌아가기", true, Color("4a4468"), 30)

func _draw_dex_monsters(mi: Array) -> void:
	for i in mi.size():
		var id: String = mi[i]
		var md: Dictionary = game.d["monsters"][id]
		var rc := Rect2(24 + (i % 4) * 172, 150 + (i / 4) * 114 - dex_scroll, 164, 106)
		var owned: bool = game.meta["owned"].has(id)
		var rcol := _rar_col(md["rarity"]) if owned else Color(1, 1, 1, 0.1)
		_panel(rc, C_PANEL, C_GOLD if dex_sel == id else rcol, 14, 4 if dex_sel == id else 2)
		if owned:
			_draw_monster(id, rc.position + Vector2(82, 40), 54)
			_text_c(md["name"], Vector2(rc.get_center().x, rc.end.y - 28), 17)
			_text_c(Rules.rarity_name(md["rarity"], game.cfg), Vector2(rc.get_center().x, rc.end.y - 11), 13, _rar_col(md["rarity"]))
		else:
			_ellipse(rc.position + Vector2(82, 40), 24, 24, Color("2a2640"))
			_text_c("?", rc.position + Vector2(82, 40), 28, C_DIM)
			_text_c(Rules.rarity_name(md["rarity"], game.cfg), Vector2(rc.get_center().x, rc.end.y - 14), 14, C_DIM)
		_dex_area("dexsel", rc, id)
	_dex_mask(_dex_region(), 150.0 - 146.0 + ceil(mi.size() / 4.0) * 114.0 + 6.0)
	var py := 740.0
	_panel(Rect2(24, py, 672, 430), C_PANEL, Color(1, 1, 1, 0.1), 14, 2)
	if dex_sel != "" and game.d["monsters"].has(dex_sel) and game.meta["owned"].has(dex_sel):
		var md2: Dictionary = game.d["monsters"][dex_sel]
		_text(md2["name"], Vector2(44, py + 44), 30)
		_chip(Rules.rarity_name(md2["rarity"], game.cfg), Rect2(220, py + 20, 70, 28), _rar_col(md2["rarity"]).darkened(0.35), 17)
		_chip(_ename(md2["element"]), Rect2(298, py + 20, 70, 28), _ec(md2["element"]).darkened(0.3), 17)
		_text("체력 %d  공격 %d  간격 %.1f초" % [md2["hp"] * game.cfg["mon_mult"], md2["atk"] * game.cfg["mon_mult"], md2["cd"]], Vector2(44, py + 84), 20, C_DIM)
		var yy := _para(md2["desc"], Vector2(44, py + 122), 21, C_TEXT, 620, 28)
		var beat_el: String = game.cfg["beats"][md2["element"]]
		var weak_el: String = Rules.counter_of(md2["element"], game.cfg)
		_text("상성: %s 용사에 강하고, %s 용사에 약해요" % [_ename(beat_el), _ename(weak_el)], Vector2(44, yy + 8), 18, C_GREEN)
		yy += 30.0
		# 만드는 법
		var made := _recipe_of(dex_sel)
		if not made.is_empty():
			var known: bool = game.meta["recipes"].has(dex_sel)
			_text("조합법: %s + %s" % [_mname(made["a"], known or game.meta["owned"].has(made["a"])), _mname(made["b"], known or game.meta["owned"].has(made["b"]))], Vector2(44, yy + 14), 20, C_GOLD)
			yy += 38.0
		elif Rules.rarity_idx(md2["rarity"], game.cfg) <= 2:
			_text("얻는 법: 용사의 가방에서 알로 나와요", Vector2(44, yy + 14), 20, C_GOLD)
			yy += 38.0
		# 재료로 쓰이는 조합
		var uses: Array = []
		for rc2 in game.d["recipes"]:
			if rc2["a"] == dex_sel or rc2["b"] == dex_sel:
				var k2: bool = game.meta["recipes"].has(rc2["to"])
				var partner: String = rc2["b"] if rc2["a"] == dex_sel else rc2["a"]
				uses.append("%s → %s" % [_mname(partner, game.meta["owned"].has(partner)), _mname(rc2["to"], k2)])
		if not uses.is_empty():
			_text("재료로 쓰임", Vector2(44, yy + 14), 18, C_DIM)
			yy += 40.0
			for u in uses:
				_text("+ " + u, Vector2(64, yy), 19, C_TEXT)
				yy += 28.0
	else:
		_text("항목을 눌러 보세요", Vector2(44, py + 60), 24, C_DIM)
		_text("등급: 일반 → 레어 → 희귀 → 에픽 → 전설 → 신화  (특별은 조합으로만)", Vector2(44, py + 110), 17, C_DIM)
		var gl: Array = game.meta["ghosts"]
		if not gl.is_empty():
			var names: Array = gl.map(func(g): return game.d["monsters"][g["id"]]["name"])
			_para("유령 보관소: " + ", ".join(names), Vector2(44, py + 160), 20, Color("9fd8ff"), 620, 28)

func _draw_dex_heroes() -> void:
	var hi: Array = game.d["hero_order"]
	for i in hi.size():
		var id2: String = hi[i]
		var rc2 := Rect2(24 + (i % 4) * 172, 154 + (i / 4) * 138 - dex_scroll, 164, 126)
		var seen: bool = game.meta["seen"].has(id2)
		_panel(rc2, C_PANEL, C_GOLD if dex_sel == id2 else Color(1, 1, 1, 0.1), 14, 3 if dex_sel == id2 else 2)
		if seen:
			_draw_hero(id2, rc2.position + Vector2(82, 54), 62)
			_text_c(game.d["heroes"][id2]["name"], Vector2(rc2.get_center().x, rc2.end.y - 16), 18)
		else:
			_ellipse(rc2.position + Vector2(82, 50), 24, 30, Color("2a2640"))
			_text_c("?", rc2.position + Vector2(82, 50), 30, C_DIM)
		_dex_area("dexsel", rc2, id2)
	_dex_mask(_dex_region(), 8.0 + ceil(hi.size() / 4.0) * 138.0 + 6.0)
	var py := 740.0
	_panel(Rect2(24, py, 672, 430), C_PANEL, Color(1, 1, 1, 0.1), 14, 2)
	if dex_sel != "" and game.d["heroes"].has(dex_sel) and game.meta["seen"].has(dex_sel):
		var hd: Dictionary = game.d["heroes"][dex_sel]
		_text(hd["name"], Vector2(44, py + 44), 30)
		_chip(_ename(hd["element"]), Rect2(240, py + 20, 70, 28), _ec(hd["element"]).darkened(0.3), 17)
		_text("체력 %d  공격 %d  물리 저항 %d%%  마법 저항 %d%%" % [hd["hp"], hd["atk"], hd["phys_res"] * 100, hd["mag_res"] * 100], Vector2(44, py + 84), 20, C_DIM)
		_para(hd["desc"], Vector2(44, py + 124), 22, C_TEXT, 620, 30)
		var cs_def: Dictionary = game.d["cycle"]["hero_skills"].get(dex_sel, {})
		if not cs_def.is_empty():
			_text("%d차부터 기술: %s" % [int(cs_def["cycle"]), cs_def["name"]], Vector2(44, py + 190), 19, C_RED)
		_text("추천 수하 속성: %s (이 용사에게 %d%% 더 센 피해)" % [_ename(Rules.counter_of(hd["element"], game.cfg)), int(round((game.cfg["match_up"] - 1.0) * 100))], Vector2(44, py + 226), 18, C_GREEN)
	else:
		_text("항목을 눌러 보세요 (아직 만나지 못한 용사는 ?)", Vector2(44, py + 60), 22, C_DIM)

func _draw_dex_recipes() -> void:
	var rs: Array = game.d["recipes"]
	for i in rs.size():
		var rc: Dictionary = rs[i]
		var row := Rect2(24, 196 + i * 74 - dex_scroll, 672, 68)
		var done: bool = game.meta["recipes"].has(rc["to"])
		_panel(row, C_PANEL, _rar_col(game.d["monsters"][rc["to"]]["rarity"]) if done else Color(1, 1, 1, 0.1), 12, 2)
		var oa: bool = done or game.meta["owned"].has(rc["a"])
		var ob: bool = done or game.meta["owned"].has(rc["b"])
		var xs := [44.0, 226.0, 460.0]
		var ids := [rc["a"], rc["b"], rc["to"]]
		var shown := [oa, ob, done]
		for j in 3:
			if shown[j]:
				_draw_monster(ids[j], Vector2(xs[j], row.position.y + 34), 44)
				_text(game.d["monsters"][ids[j]]["name"], Vector2(xs[j] + 30, row.position.y + 40), 17, C_TEXT)
			else:
				_ellipse(Vector2(xs[j], row.position.y + 34), 18, 18, Color("2a2640"))
				_text_c("?", Vector2(xs[j], row.position.y + 34), 22, C_DIM)
		_text_c("+", Vector2(196, row.position.y + 34), 28, C_GOLD)
		_text_c("→", Vector2(405, row.position.y + 34), 28, C_GOLD)
		if done:
			_text_c(Rules.rarity_name(game.d["monsters"][rc["to"]]["rarity"], game.cfg), Vector2(650, row.position.y + 34), 15, _rar_col(game.d["monsters"][rc["to"]]["rarity"]))
	_dex_mask(_dex_region(), 10.0 + rs.size() * 74.0)
	_text("두 수하를 합치면 더 높은 등급이 돼요. 한 번 만들면 기록돼요.", Vector2(28, 168), 18, C_DIM)

func _wheel_text() -> String:
	var parts: Array = []
	for k in game.cfg["beats"]:
		parts.append("%s→%s" % [_ename(k), _ename(game.cfg["beats"][k])])
	return " ".join(parts)

func _draw_hud() -> void:
	_text("웨이브 %d / %d" % [game.run["wave"], game.cfg["final_wave"]], Vector2(24, 46), 30)
	var cyc: int = int(game.run.get("cycle", 1))
	var ncurse: int = game.mods().get("curses", []).size()
	var ctxt := "%d차" % cyc + (" · 저주 %d" % ncurse if ncurse > 0 else "")
	var cw := 76.0 + (84.0 if ncurse > 0 else 0.0)
	_chip(ctxt, Rect2(214, 18, cw, 34), Color("7a3a8a") if ncurse > 0 else Color("4a4468"), 18)
	_area("curses", Rect2(214, 18, cw, 34))
	if ph == Ph.PREP:
		_btn("exit", Rect2(500, 12, 96, 44), "나가기", true, Color("4a4468"), 20)
	if Rules.is_boss_wave(game.run["wave"], game.d, int(game.run.get("cycle", 1))):
		_chip("보스", Rect2(214 + cw + 8, 20, 64, 32), Color("b03a48"), 18)
	_text("마석 %d" % game.run["mana"], Vector2(0, 46), 28, Color("c9a6ff"), 696, HORIZONTAL_ALIGNMENT_RIGHT)
	var core_rc := Rect2(20, 74, 680, 70)
	_panel(core_rc, Color("3a2e1a"), C_GOLD, 14, 3)
	_text("곳간(핵)", Vector2(36, 118), 22, C_GOLD)
	var cmax: float = game.mods().get("core_max", game.cfg["core_hp"])
	_bar(Rect2(150, 94, 420, 26), game.run["core"] / cmax, C_GOLD)
	_text("%d/%d" % [ceil(game.run["core"]), int(cmax)], Vector2(150, 114), 20, C_INK, 420, HORIZONTAL_ALIGNMENT_CENTER)
	var lord: Variant = game.lord_inst()
	if lord != null:
		_text("마왕 Lv%d" % lord["lv"], Vector2(580, 106), 20, C_GOLD)
		_text("함께 싸워요", Vector2(580, 128), 14, C_DIM)

func _draw_room(r: int) -> void:
	var rc := room_rect(r)
	var room: Dictionary = game.run["rooms"][r]
	var ec := _ec(room["el"])
	var cur_here: bool = ph == Ph.BATTLE and sim != null and sim.cur == r and not sim.done
	_panel(rc, ec.darkened(0.78), C_GOLD if cur_here else ec.darkened(0.35), 14, 4 if cur_here else 2)
	var tex := _img("rooms", "room_" + room["el"])
	if tex != null:
		draw_texture_rect(tex, rc, false, Color(1, 1, 1, 0.8))
	_chip(_ename(room["el"]), Rect2(28, rc.position.y + 10, 76, 28), ec.darkened(0.2), 18)
	_text("%d방" % (r + 1), Vector2(30, rc.position.y + 70), 26)
	if room["trap"] != "":
		_draw_item_tile(room["trap"], Rect2(34, rc.position.y + 88, 56, 56))
	if ph == Ph.PREP:
		_area("room", Rect2(rc.position, Vector2(104, rc.size.y)), r)
		if sel.get("k", "") == "room" and sel["r"] == r:
			_panel(rc, Color(0, 0, 0, 0), C_GOLD, 14, 4)
	for s in room["slots"].size():
		_draw_slot(r, s, room)

func _draw_slot(r: int, s: int, room: Dictionary) -> void:
	var rc := slot_rect(r, s)
	var inst: Variant = room["slots"][s]
	var rar_border := Color(1, 1, 1, 0.12)
	if inst != null and inst.get("lord", false):
		rar_border = C_GOLD
	elif inst != null:
		var ridx: int = Rules.rarity_idx(game.d["monsters"][inst["id"]]["rarity"], game.cfg)
		if ridx > 0:
			rar_border = _rar_col(game.d["monsters"][inst["id"]]["rarity"])
			rar_border.a = 0.85
	_panel(rc, Color(0, 0, 0, 0.3), rar_border, 12, 2)
	var lv: int = room["slot_lv"][s]
	for i in int(game.cfg["slot_lv_max"]):
		draw_circle(rc.position + Vector2(10, 32 + i * 11), 3.5, C_GOLD if i < lv else Color(1, 1, 1, 0.15))
	var is_drag_src: bool = not drag.is_empty() and drag["k"] == "mon" and drag["loc"] == game.loc_room(r, s) and (drag["pos"] - drag["start"]).length() > 14.0
	if not drag.is_empty() and (drag["pos"] - drag["start"]).length() > 14.0:
		if rc.has_point(drag["pos"]):
			_panel(rc, Color(1, 1, 1, 0.12), C_GOLD, 12, 3)
	if inst == null:
		return
	if ph == Ph.BATTLE and sim != null:
		var u: Variant = null
		for m in sim.rooms[r]["mons"]:
			if m["slot"] == s:
				u = m
		if u != null:
			var fl: float = 0.5 if flash.has(u["uid"]) else 0.0
			if u["alive"]:
				_draw_monster(inst["id"], rc.position + Vector2(43, 52), 66, fl, inst["ghost"])
				_bar(Rect2(rc.position.x + 6, rc.end.y - 22, rc.size.x - 12, 9), u["hp"] / u["maxhp"], C_GREEN)
			else:
				_text_c("쓰러짐", rc.position + Vector2(43, 70), 16, C_DIM)
		return
	if is_drag_src:
		return
	_draw_monster(inst["id"], rc.position + Vector2(43, 50), 66, 0.0, inst["ghost"])
	_mon_labels(inst, room, rc)
	if ph == Ph.PREP and _can_merge(game.loc_room(r, s)):
		_panel(Rect2(rc.end.x - 26, rc.end.y - 44, 22, 20), C_GREEN, Color(0, 0, 0, 0.4), 6, 1)
		_text_c("합", Vector2(rc.end.x - 15, rc.end.y - 34), 14, C_INK)
	if sel.get("k", "") == "mon" and sel["loc"] == game.loc_room(r, s):
		_panel(rc, Color(0, 0, 0, 0), C_GOLD, 12, 4)
	elif sel.get("k", "") == "slot" and sel["loc"] == game.loc_room(r, s):
		_panel(rc, Color(0, 0, 0, 0), C_GOLD, 12, 4)

func _mon_labels(inst: Dictionary, room: Dictionary, rc: Rect2) -> void:
	var st: Dictionary = Rules.stats(inst, room, game.d, game.mods())
	_text_c("공%d 체%d" % [round(st["atk"]), st["hp"]], Vector2(rc.position.x + 43, rc.end.y - 14), 16, C_TEXT)
	var md: Dictionary = game.d["monsters"][inst["id"]]
	var m := Rules.element_mult(md["element"], room["el"], game.cfg)
	if m > 1.0:
		_poly(PackedVector2Array([rc.position + Vector2(8, 18), rc.position + Vector2(18, 4), rc.position + Vector2(28, 18)]), C_GREEN, false)
	elif m < 1.0:
		_poly(PackedVector2Array([rc.position + Vector2(8, 4), rc.position + Vector2(18, 18), rc.position + Vector2(28, 4)]), C_RED, false)
	for i in Rules.GEAR_SLOTS.size():
		var gid: String = inst["gear"][Rules.GEAR_SLOTS[i]]
		if gid != "":
			_panel(Rect2(rc.end.x - 16, rc.position.y + 4 + i * 14, 11, 11), _rar_col(game.d["gear"][Rules.gear_base(gid)]["rarity"]).darkened(0.1), Color(0, 0, 0, 0.5), 3, 1)
	if inst.get("lord", false):
		_text("마왕 Lv%d" % inst["lv"], rc.position + Vector2(18, 15), 13, C_GOLD)
	elif inst["star"] > 1:
		_text("★".repeat(inst["star"]), rc.position + Vector2(30, 15), 13, C_GOLD)
	if inst["ghost"]:
		_text("유령", rc.position + Vector2(30, 29), 13, Color("9fd8ff"))

func _draw_dungeon() -> void:
	if ph == Ph.BATTLE and sim != null:
		# 전투 전용 화면: 싸우는 방 하나를 크게 보여준다
		_stage.draw()
		draw_rect(Rect2(-300, -400, W + 600, 150.0 + 400.0), C_BG)
		draw_rect(Rect2(-300, 940, W + 600, H + 400), C_BG)
		_draw_hud()
		_area("stage", Rect2(0, 200, 720, 740))
	else:
		_draw_hud()
		for r in game.run["rooms"].size():
			_draw_room(r)
		_draw_entrance()
		_draw_battle_actors()
	if ph == Ph.PREP:
		_draw_bench_inv()
		_draw_info()
		_btn("battle", Rect2(20, 1190, 680, 76), "습격 맞이하기", true, Color("3f9a62"), 34)
	elif ph == Ph.BATTLE:
		if sim != null:
			_draw_party_panel()
		if sim != null:
			_draw_cmd_bar()
		_btn("speed", Rect2(340, 1190, 160, 76), "속도 x%d" % mini(speed, 4), true, Color("4a4468"), 26)
		_btn("skip", Rect2(510, 1190, 190, 76), "건너뛰기", true, Color("4a4468"), 24)
	else:
		_draw_bench_inv()
	match ph:
		Ph.LOOT: _draw_loot()
		Ph.OVER: _draw_over()
		Ph.CLEAR: _draw_clear()
	if not drag.is_empty() and (drag["pos"] - drag["start"]).length() > 14.0:
		if drag["k"] == "mon":
			var inst: Dictionary = game.get_mon(drag["loc"])
			_draw_monster(inst["id"], drag["pos"] + Vector2(0, -40), 70, 0.1, inst["ghost"])
		else:
			_draw_item_tile(game.run["inv"][drag["i"]], Rect2(drag["pos"] - Vector2(36, 76), Vector2(72, 72)))

func _draw_party_panel() -> void:
	_panel(Rect2(20, 944, 680, 198), C_PANEL, Color(1, 1, 1, 0.1), 14, 2)
	_text("용사 파티", Vector2(38, 970), 20, C_GOLD)
	_text("경과 %.0f초" % sim.time, Vector2(0, 970), 17, C_DIM, 664, HORIZONTAL_ALIGNMENT_RIGHT)
	if sim.heroes.size() > 5:
		_draw_party_compact()
		return
	var y := 980.0
	for h in sim.heroes:
		var hd: Dictionary = game.d["heroes"][h["id"]]
		var alive: bool = h["alive"]
		_draw_hero(h["id"], Vector2(60, y + 14), 26)
		_text(hd["name"], Vector2(92, y + 20), 18, C_TEXT if alive else C_DIM)
		_bar(Rect2(190, y + 6, 330, 14), h["hp"] / h["maxhp"] if alive else 0.0, C_RED)
		_text("%d" % ceil(h["hp"]) if alive else "쓰러짐", Vector2(530, y + 20), 16, C_DIM)
		if alive and h["poison_t"] > 0:
			_chip("중독", Rect2(590, y + 3, 56, 22), Color("5a8a3a"), 14)
		elif alive and h["slow_t"] > 0:
			_chip("둔화", Rect2(590, y + 3, 56, 22), Color("4a8ab8"), 14)
		y += 30.0

func _draw_party_compact() -> void:
	for i in sim.heroes.size():
		var h: Dictionary = sim.heroes[i]
		var hd: Dictionary = game.d["heroes"][h["id"]]
		var alive: bool = h["alive"]
		var x0: float = 34.0 + float(i / 5) * 336.0
		var y: float = 980.0 + float(i % 5) * 30.0
		_draw_hero(h["id"], Vector2(x0 + 14, y + 14), 24)
		_text(hd["name"], Vector2(x0 + 36, y + 20), 16, C_TEXT if alive else C_DIM)
		_bar(Rect2(x0 + 118, y + 6, 140, 13), h["hp"] / h["maxhp"] if alive else 0.0, C_RED)
		var tag := "쓰러짐"
		if alive:
			tag = "중독" if h["poison_t"] > 0 else ("둔화" if h["slow_t"] > 0 else "%d" % ceil(h["hp"]))
		_text(tag, Vector2(x0 + 266, y + 20), 14, C_DIM)

# 지휘: 기세 막대 + 마왕 스킬 버튼
func _draw_cmd_bar() -> void:
	var rc := Rect2(20, 1150, 680, 30)
	_panel(rc, Color("1d1a2c"), Color(1, 1, 1, 0.15), 10, 2)
	var frac := clampf(sim.cmd / sim.cmd_max, 0.0, 1.0)
	if frac > 0.0:
		_panel(Rect2(24, 1154, 672.0 * frac, 22), Color("e0a93a") if sim.cmd >= float(sim.cfg["cmd_stagger_cost"]) else Color("a37a2a"), Color(0, 0, 0, 0), 8, 0)
	for cost_key in ["cmd_guard_cost", "cmd_stagger_cost"]:
		var cx: float = 24.0 + 672.0 * float(sim.cfg[cost_key]) / sim.cmd_max
		draw_line(Vector2(cx, 1152), Vector2(cx, 1178), Color(1, 1, 1, 0.45), 2.0)
	_text("기세 %d" % int(sim.cmd), Vector2(34, 1172), 17, Color("fff3c8"))
	_text("용사 터치=견제 %d · 수하 터치=보호막 %d" % [int(sim.cfg["cmd_stagger_cost"]), int(sim.cfg["cmd_guard_cost"])], Vector2(0, 1172), 15, C_DIM, 686, HORIZONTAL_ALIGNMENT_RIGHT)
	var lu: Dictionary = sim.lord_unit()
	var label := "마왕 스킬"
	var en := false
	if sim.manual and not lu.is_empty():
		var nm: String = game.d["overlords"][lu["id"]]["skill_name"]
		if sim.lord_ready():
			label = nm
			en = true
		else:
			label = "%s (%.0f)" % [nm, sim.lord_cd_left()] if sim.lord_cd_left() > 0.0 else nm
	elif not sim.manual:
		label = "자동 진행"
	else:
		label = "마왕은 다른 방에 있어요"
	_btn("lord", Rect2(20, 1190, 310, 76), label, en, Color("b8862a"), 24)

func _draw_boot() -> void:
	var a := clampf(boot_t * 2.0, 0.0, 1.0)
	_text_c(game.cfg["title"], Vector2(360, 500), 76, Color(C_GOLD.r, C_GOLD.g, C_GOLD.b, a))
	_text_c("용사의 가방을 털어 던전을 키우는 마왕 이야기", Vector2(360, 576), 22, Color(C_DIM.r, C_DIM.g, C_DIM.b, a))
	var tips := ["곳간을 정리하는 중...", "마왕이 잠에서 깨는 중...", "수하들이 알에서 나오는 중...", "용사들이 몰려오는 중..."]
	var frac := clampf(boot_t / 2.4, 0.0, 1.0)
	_bar(Rect2(160, 760, 400, 18), frac, C_GOLD)
	_text_c(tips[mini(int(frac * tips.size()), tips.size() - 1)], Vector2(360, 806), 22, C_DIM)
	_text_c("화면을 누르면 건너뛰어요", Vector2(360, 1180), 18, Color(1, 1, 1, 0.3 * a))

func _draw_entrance() -> void:
	var rc := entrance_rect()
	_panel(rc, Color("1d1a2c"), Color(1, 1, 1, 0.12), 10, 2)
	_text("입구", Vector2(32, rc.position.y + 28), 20, C_DIM)
	if ph == Ph.PREP or ph == Ph.LOOT:
		var x := 120.0
		_text("다음 용사:", Vector2(x - 4, rc.position.y + 28), 18, C_DIM)
		x += 96
		for e in Rules.wave_heroes(game.run["wave"], int(game.run.get("cycle", 1)), game.d):
			_draw_hero(e[0], Vector2(x + 14, rc.position.y + 22), 30)
			draw_circle(Vector2(x + 2, rc.position.y + 36), 5, _ec(game.d["heroes"][e[0]]["element"]))
			_text("×%d" % int(e[1]), Vector2(x + 32, rc.position.y + 28), 17, C_TEXT)
			x += 66

func _draw_battle_actors() -> void:
	if ph != Ph.BATTLE and not (ph == Ph.LOOT or ph == Ph.OVER or ph == Ph.CLEAR) or sim == null:
		return
	var alive: Array = sim.alive_heroes()
	for h in alive:
		var p: Vector2 = _hero_pos(h["uid"])
		var boss: bool = game.d["heroes"][h["id"]].get("boss", false)
		var sz := 62.0 if boss else 46.0
		_draw_hero(h["id"], p, sz, 0.5 if flash.has(h["uid"]) else 0.0)
		_bar(Rect2(p.x - 22, p.y + sz * 0.55, 44, 6), h["hp"] / h["maxhp"], C_RED)
	for l in lines:
		draw_line(l["a"], l["b"], l["col"], 3.0)
	for b in bags:
		var a := clampf(b["t"] * 2.0, 0.0, 1.0)
		if b["coin"]:
			draw_circle(b["pos"], 6, Color(1, 0.82, 0.25, a))
			draw_arc(b["pos"], 6, 0, TAU, 12, Color(0.6, 0.4, 0.05, a), 2.0)
		else:
			_ellipse(b["pos"], 16, 14, Color("a56f36"))
			draw_circle(b["pos"] + Vector2(0, -14), 5, Color("a56f36"))
	for f in floats:
		var a2 := clampf(f["t"] * 2.0, 0.0, 1.0)
		var c: Color = f["col"]
		c.a = a2
		_text_c(f["txt"], f["pos"] + Vector2(0, -(0.9 - f["t"]) * 30), 24, c)

func _draw_bench_inv() -> void:
	var dragging_mon: bool = not drag.is_empty() and drag["k"] == "mon" and (drag["pos"] - drag["start"]).length() > 14.0
	if dragging_mon:
		_panel(Rect2(20, BENCH_Y, 680, 88), Color(0.8, 0.2, 0.3, 0.3), C_RED, 14, 3)
		_text_c("여기에 놓으면 수하를 놓아줘요 (마석 +%d)" % game.cfg["sell_mana"], Vector2(360, BENCH_Y + 44), 24)
		return
	for i in game.run["bench"].size():
		var rc := bench_rect(i)
		var inst: Variant = game.run["bench"][i]
		var bb := Color(1, 1, 1, 0.12)
		if inst != null and Rules.rarity_idx(game.d["monsters"][inst["id"]]["rarity"], game.cfg) > 0:
			bb = _rar_col(game.d["monsters"][inst["id"]]["rarity"])
			bb.a = 0.85
		_panel(rc, Color(0, 0, 0, 0.3), bb, 12, 2)
		if inst == null:
			_text_c("대기석", rc.get_center(), 18, C_DIM)
			continue
		var skip: bool = not drag.is_empty() and drag["k"] == "mon" and drag["loc"] == game.loc_bench(i)
		if not skip:
			_draw_monster(inst["id"], rc.position + Vector2(44, 40), 56, 0.0, inst["ghost"])
			for gi in Rules.GEAR_SLOTS.size():
				var bg: String = inst["gear"][Rules.GEAR_SLOTS[gi]]
				if bg != "":
					_panel(Rect2(rc.end.x - 15, rc.position.y + 4 + gi * 13, 10, 10), _rar_col(game.d["gear"][Rules.gear_base(bg)]["rarity"]).darkened(0.1), Color(0, 0, 0, 0.5), 3, 1)
			if inst.get("lord", false):
				_text("마왕 Lv%d" % inst["lv"], rc.position + Vector2(8, 16), 13, C_GOLD)
			elif inst["star"] > 1:
				_text("★".repeat(inst["star"]), rc.position + Vector2(6, 16), 13, C_GOLD)
			if ph == Ph.PREP and _can_merge(game.loc_bench(i)):
				_panel(Rect2(rc.position.x + 4, rc.end.y - 24, 22, 20), C_GREEN, Color(0, 0, 0, 0.4), 6, 1)
				_text_c("합", Vector2(rc.position.x + 15, rc.end.y - 14), 14, C_INK)
		if sel.get("k", "") == "mon" and sel["loc"] == game.loc_bench(i):
			_panel(rc, Color(0, 0, 0, 0), C_GOLD, 12, 4)
	_text("보관함", Vector2(352, BENCH_Y - 3), 16, C_DIM)
	for i in game.run["inv"].size():
		var rc2 := inv_rect(i)
		_panel(rc2, Color(0, 0, 0, 0.3), Color(1, 1, 1, 0.12), 12, 2)
		var id: String = game.run["inv"][i]
		if id == "":
			continue
		var skip2: bool = not drag.is_empty() and drag["k"] == "inv" and drag["i"] == i and (drag["pos"] - drag["start"]).length() > 14.0
		if not skip2:
			_draw_item_tile(id, rc2.grow(-6))
		if sel.get("k", "") == "inv" and sel["i"] == i:
			_panel(rc2, Color(0, 0, 0, 0), C_GOLD, 12, 4)

func _draw_info() -> void:
	_panel(INFO, C_PANEL, Color(1, 1, 1, 0.1), 14, 2)
	var x := INFO.position.x + 18
	var y := INFO.position.y
	var k: String = sel.get("k", "")
	if k == "mon" and game.get_mon(sel["loc"]) != null:
		var inst: Dictionary = game.get_mon(sel["loc"])
		var md: Dictionary = game.d["monsters"][inst["id"]]
		var is_room: bool = sel["loc"]["k"] == "room"
		var room: Dictionary = game.run["rooms"][sel["loc"]["r"]] if is_room else {"el": md["element"], "slots": [inst], "slot_lv": [0]}
		var st: Dictionary = Rules.stats(inst, room, game.d, game.mods())
		var is_lord: bool = inst.get("lord", false)
		_text(md["name"] + (" (유령)" if inst["ghost"] else ""), Vector2(x, y + 36), 27)
		var nx: float = x + FONT.get_string_size(md["name"] + (" (유령)" if inst["ghost"] else ""), HORIZONTAL_ALIGNMENT_LEFT, -1, 27).x + 12
		_chip("마왕 Lv%d" % inst["lv"] if is_lord else Rules.rarity_name(md["rarity"], game.cfg), Rect2(nx, y + 12, 86 if is_lord else 60, 26), Color("8a6a1a") if is_lord else _rar_col(md["rarity"]).darkened(0.35), 15)
		nx += 26.0 if is_lord else 0.0
		_chip(_ename(md["element"]), Rect2(nx + 66, y + 12, 56, 26), _ec(md["element"]).darkened(0.3), 15)
		if inst["star"] > 1 and not is_lord:
			_text("★".repeat(inst["star"]), Vector2(nx + 130, y + 34), 20, C_GOLD)
		var dt := "마법" if st["dtype"] == "magic" else "물리"
		var extra := ""
		if is_room:
			var res: float = Rules.resonance_bonus(room, md["element"], game.d)
			if res > 0:
				extra += "  공명 +%d%%" % round(res * 100)
			var slv: int = room["slot_lv"][sel["loc"]["s"]]
			if slv > 0:
				extra += "  칸 Lv%d" % slv
		_text("체력 %d  공격 %d (%s)  간격 %.1f초%s" % [st["hp"], round(st["atk"]), dt, st["cd"], extra], Vector2(x, y + 64), 18, C_DIM)
		_para(md["desc"], Vector2(x, y + 90), 17, C_TEXT, 640, 22)
		# 장비 3슬롯
		for gi in Rules.GEAR_SLOTS.size():
			var sk: String = Rules.GEAR_SLOTS[gi]
			var gid: String = inst["gear"][sk]
			var grc := Rect2(x + gi * 218, y + 120, 210, 36)
			if gid != "":
				_btn("ungear", grc, "%s: %s" % [Rules.GEAR_SLOT_NAME[sk], game.item_name(gid)], true, _rar_col(game.d["gear"][Rules.gear_base(gid)]["rarity"]).darkened(0.55), 15, sk)
			else:
				_panel(grc, Color(0, 0, 0, 0.3), Color(1, 1, 1, 0.12), 10, 2)
				_text_c("%s: 비어 있음" % Rules.GEAR_SLOT_NAME[sk], grc.get_center(), 15, C_DIM)
		# 동작 버튼 (최대 4개)
		var acts: Array = []
		if is_room:
			var sc: int = game.slot_up_cost(sel["loc"]["r"], sel["loc"]["s"])
			acts.append({"id": "slotup", "label": ("칸 강화 (마석 %d)" % sc) if sc >= 0 else "칸 최대 강화", "on": sc >= 0 and game.run["mana"] >= sc, "col": C_BTN, "arg": {"r": sel["loc"]["r"], "s": sel["loc"]["s"]}})
		if is_lord:
			var lc: int = game.lord_up_cost()
			acts.append({"id": "lordup", "label": ("마왕 강화 (마석 %d)" % lc) if lc >= 0 else "최고 레벨", "on": lc >= 0 and game.run["mana"] >= lc, "col": Color("b0862a"), "arg": null})
		if game.can_star_merge(sel["loc"]):
			acts.append({"id": "starup", "label": "★%d 합치기 (3/3)" % (inst["star"] + 1), "on": true, "col": Color("3f9a62"), "arg": null})
		for opt in game.recipe_options(sel["loc"]):
			acts.append({"id": "combine", "label": "조합→" + game.d["monsters"][opt["to"]]["name"], "on": true, "col": Color("b0862a"), "arg": opt})
		if is_room:
			for t in [sel["loc"]["s"] - 1, sel["loc"]["s"] + 1]:
				var other: Dictionary = game.loc_room(sel["loc"]["r"], t)
				if game.can_devour(sel["loc"], other):
					var prey: Dictionary = game.get_mon(other)
					acts.append({"id": "devour", "label": "삼키기: " + game.d["monsters"][prey["id"]]["name"], "on": true, "col": Color("3f9a62"), "arg": [sel["loc"], other]})
		var bx := x
		for i in mini(acts.size(), 4):
			var ac: Dictionary = acts[i]
			_btn(ac["id"], Rect2(bx, y + 176, 160, 44), ac["label"], ac["on"], ac["col"], 16, ac["arg"])
			bx += 168
	elif k == "slot" and sel["loc"]["k"] == "room":
		var sr: int = sel["loc"]["r"]
		var ss: int = sel["loc"]["s"]
		var slv2: int = game.run["rooms"][sr]["slot_lv"][ss]
		_text("%d방 %d번 칸  (강화 Lv%d)" % [sr + 1, ss + 1, slv2], Vector2(x, y + 40), 28)
		_text("이 칸에 있는 몬스터의 체력·공격 +%d%% (레벨당 +%d%%)" % [round(slv2 * game.cfg["slot_up_gain"] * 100), round(game.cfg["slot_up_gain"] * 100)], Vector2(x, y + 78), 19, C_DIM)
		_text("강화는 칸에 남아요. 몬스터를 옮겨도 칸 레벨은 그대로예요.", Vector2(x, y + 108), 17, C_DIM)
		var sc2: int = game.slot_up_cost(sr, ss)
		_btn("slotup", Rect2(x, y + 140, 260, 50), ("칸 강화 (마석 %d)" % sc2) if sc2 >= 0 else "최대 강화", sc2 >= 0 and game.run["mana"] >= sc2, C_BTN, 20, {"r": sr, "s": ss})
	elif k == "room":
		var r: int = sel["r"]
		var room2: Dictionary = game.run["rooms"][r]
		_text("%d방  (%s 속성)" % [r + 1, _ename(room2["el"])], Vector2(x, y + 38), 28)
		_text("같은 속성 몬스터 +%d%%, 상극(%s) -%d%%" % [(game.cfg["element_same"] - 1) * 100, _ename(game.cfg["elements"][room2["el"]]["opp"]), (1 - game.cfg["element_opp"]) * 100], Vector2(x, y + 68), 18, C_DIM)
		var rn: int = Rules.same_el_count(room2, game.d)
		_text("속성 공명: 같은 속성 %d마리 → 추가 +%d%%" % [rn, round(minf(maxi(0, rn - 1) * game.cfg["resonance_per"], game.cfg["resonance_max"]) * 100)], Vector2(x, y + 94), 18, C_GREEN if rn >= 2 else C_DIM)
		if room2["trap"] != "":
			_text("함정: " + game.d["traps"][room2["trap"]]["name"] + " — " + game.d["traps"][room2["trap"]]["desc"], Vector2(x, y + 120), 17, C_GOLD)
		else:
			_text("함정: 없음 (보관함의 함정을 이 방에 끌어놓으세요)", Vector2(x, y + 120), 17, C_DIM)
		var c1: int = game.slot_cost(r)
		_btn("slot+", Rect2(x, y + 140, 200, 46), ("칸 +1 (마석 %d)" % c1) if c1 >= 0 else "칸 최대", c1 >= 0 and game.run["mana"] >= c1, C_BTN, 19, r)
		_btn("elem", Rect2(x + 210, y + 140, 220, 46), "속성 변경 (마석 %d)" % game.cfg["element_cost"], game.run["mana"] >= game.cfg["element_cost"], C_BTN, 19, r)
		if room2["trap"] != "":
			_btn("untrap", Rect2(x + 440, y + 140, 200, 46), "함정 회수", true, Color("4a4468"), 19, r)
	elif k == "inv" and game.run["inv"][sel["i"]] != "":
		var id: String = game.run["inv"][sel["i"]]
		var nm: String = game.item_name(id)
		var base := Rules.gear_base(id)
		var is_gear: bool = game.d["gear"].has(base)
		var ds: String = game.d["gear"][base]["desc"] if is_gear else game.d["traps"][base]["desc"]
		_text(nm, Vector2(x, y + 40), 28)
		if is_gear:
			var gd: Dictionary = game.d["gear"][base]
			_chip(Rules.rarity_name(gd["rarity"], game.cfg), Rect2(x + 250, y + 16, 60, 26), _rar_col(gd["rarity"]).darkened(0.35), 15)
			_chip(Rules.GEAR_SLOT_NAME[gd["slot"]], Rect2(x + 316, y + 16, 66, 26), Color("4a4468"), 15)
			if game.d["gear_set"].has(base):
				_text("세트: " + game.d["sets"][game.d["gear_set"][base]]["name"] + " (2개 +10%, 3개 +25%)", Vector2(x, y + 120), 17, C_GREEN)
		_para(ds + ("  (+%d 강화: 효과 ×%.2f)" % [Rules.gear_plus(id), 1.0 + game.cfg["gear_plus_gain"] * Rules.gear_plus(id)] if Rules.gear_plus(id) > 0 else ""), Vector2(x, y + 76), 20, C_TEXT, 640, 26)
		var hint := "몬스터에게 끌어놓기. 같은 장비 위로 끌면 합쳐져 강화돼요" if is_gear else "방의 빈 곳에 끌어놓으세요"
		_text(hint, Vector2(x, y + 160), 17, C_GOLD)
	else:
		_text("웨이브 %d 예고" % game.run["wave"], Vector2(x, y + 38), 28)
		var names: Array = []
		for e in Rules.wave_heroes(game.run["wave"], int(game.run.get("cycle", 1)), game.d):
			names.append("%s(%s)×%d" % [game.d["heroes"][e[0]]["name"], _ename(game.d["heroes"][e[0]]["element"]), int(e[1])])
		_para(" ".join(names), Vector2(x, y + 70), 19, C_TEXT, 640, 24)
		_para(Rules.wave_hint(game.run["wave"], game.d, int(game.run.get("cycle", 1))), Vector2(x, y + 124), 18, C_GOLD, 640, 24)
		_text("상성: " + _wheel_text() + "  (화살표 = 이긴다)", Vector2(x, y + 214), 15, C_DIM)

func _draw_loot() -> void:
	_modal = true
	draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, 0.72))
	var wob := sin(t_loot * 7.0) * 5.0 * clampf(1.5 - t_loot, 0.0, 1.0)
	_ellipse(Vector2(360, 236 + wob), 62, 52, Color("a56f36"))
	draw_circle(Vector2(360, 178 + wob), 14, Color("a56f36"))
	draw_arc(Vector2(360, 178 + wob), 14, 0, TAU, 14, C_INK, 3.0)
	for i in 5:
		draw_circle(Vector2(320 + i * 20, 210 - fmod(t_loot * 90.0 + i * 37.0, 80.0) + wob), 5, Color(1, 0.82, 0.25, 0.9))
	_text_c("용사의 가방을 털었다!", Vector2(360, 322), 38, C_GOLD)
	_text_c("전리품 %d개 고르기" % game.run["picks"], Vector2(360, 366), 22, C_TEXT)
	for i in game.run["loot"].size():
		var o: Dictionary = game.run["loot"][i]
		var a := clampf((t_loot - 0.3 - i * 0.1) * 4.0, 0.0, 1.0)
		var rc := Rect2(40, 400 + i * 108, 640, 98)
		var yoff := (1.0 - a) * 30.0
		rc.position.y += yoff
		var title := ""
		var desc := ""
		var col := Color("3f6aa0")
		match o["t"]:
			"egg":
				var md: Dictionary = game.d["monsters"][o["id"]]
				title = "알: " + md["name"]
				desc = "%s · %s 속성. %s" % [Rules.rarity_name(md["rarity"], game.cfg), _ename(md["element"]), md["desc"]]
				col = _ec(md["element"]).darkened(0.3)
			"gear":
				title = game.d["gear"][o["id"]]["name"]
				desc = game.d["gear"][o["id"]]["desc"]
			"trap":
				title = game.d["traps"][o["id"]]["name"]
				desc = game.d["traps"][o["id"]]["desc"]
				col = Color("a8473f")
			"mana":
				title = "마석 +%d" % o["n"]
				desc = "방 칸 확장과 속성 변경에 써요"
				col = Color("7a55c8")
		_panel(rc, Color(C_PANEL.r, C_PANEL.g, C_PANEL.b, a), Color(1, 1, 1, 0.25 * a), 16, 2)
		_panel(Rect2(rc.position + Vector2(10, 10), Vector2(78, 78)), Color(col.r, col.g, col.b, a), Color(1, 1, 1, 0.3 * a), 12, 2)
		if o["t"] == "egg":
			_draw_monster(o["id"], rc.position + Vector2(49, 52), 56)
		elif o["t"] == "mana":
			_text_c("◆", rc.position + Vector2(49, 50), 40, Color(1, 1, 1, a))
		else:
			_draw_item_tile(o["id"], Rect2(rc.position + Vector2(14, 14), Vector2(70, 70)))
		_text(title, rc.position + Vector2(104, 40), 26, Color(1, 1, 1, a))
		_para(desc, rc.position + Vector2(104, 68), 18, Color(C_DIM.r, C_DIM.g, C_DIM.b, a), 520, 24)
		var hint: String = game.loot_hint(o)
		var from_x := rc.end.x - 150
		if hint != "":
			var good := not hint.begins_with("같은")
			var pc := Color("2f8f4a") if good else Color("56608a")
			var pr := Rect2(rc.end.x - 190, rc.position.y + 6, 180, 28)
			_panel(pr, Color(pc.r, pc.g, pc.b, a), Color(1, 1, 1, 0.5 * a), 12, 2)
			_text_c(hint, pr.get_center(), 16, Color(1, 1, 1, a))
			from_x = pr.position.x - 118
		if o["from"] != "":
			_text(game.d["heroes"][o["from"]]["name"] + "의 가방", Vector2(from_x, rc.position.y + 30), 15, Color(C_GOLD.r, C_GOLD.g, C_GOLD.b, a))
		if a >= 1.0:
			_area("loot", rc, i)

func _draw_over() -> void:
	_modal = true
	draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, 0.78))
	_panel(Rect2(40, 150, 640, 900), C_PANEL, C_RED, 22, 3)
	_text_c("던전이 무너졌다...", Vector2(360, 220), 44, C_RED)
	_text_c("%d웨이브에서 곳간을 빼앗겼어요" % game.run["wave"], Vector2(360, 276), 24)
	_text_c("가장 활약한 수하가 유령이 되어 돌아와요", Vector2(360, 326), 22, Color("9fd8ff"))
	var tops: Array = game.top_monsters(2)
	for i in tops.size():
		var m: Dictionary = tops[i]
		var cx := 220.0 + i * 280.0
		_draw_monster(m["id"], Vector2(cx, 430), 110, 0.0, true)
		_text_c(game.d["monsters"][m["id"]]["name"], Vector2(cx, 520), 24)
		_text_c("누적 피해 %d" % int(m["dealt"]), Vector2(cx, 554), 18, C_DIM)
	_text_c("최고 기록 %d웨이브" % game.meta["best"], Vector2(360, 610), 20, C_DIM)
	var why: Array = game.run.get("result", {}).get("why", [])
	if not why.is_empty():
		_text_c("패인 분석", Vector2(360, 666), 24, C_GOLD)
		for i in why.size():
			_text_c(String(why[i]), Vector2(360, 710 + i * 38), 20)
	var rw: Dictionary = game.run.get("reward", {})
	_text_c("%s +%d" % [game.currency_name(), int(rw.get("regret", 0))], Vector2(360, 860), 32, Color("9fd8ff"))
	_text_c("마왕의 성에서 곳간을 강화하고 다시 회귀해요", Vector2(360, 906), 20, C_DIM)
	_btn("title", Rect2(150, 940, 420, 90), "다시 도전", true, C_BTN, 34)

func _draw_clear() -> void:
	_modal = true
	draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, 0.78))
	var rw: Dictionary = game.run.get("reward", {})
	var end: bool = rw.get("ending", false)
	_panel(Rect2(40, 180, 640, 880), C_PANEL, C_GOLD, 22, 3)
	_text_c(game.d["cycle"]["ending"]["title"] if end else "곳간을 지켜냈다!", Vector2(360, 250), 46, C_GOLD)
	_draw_overlord(game.run["overlord"], Vector2(360, 400), 130)
	if end:
		var y := 520.0
		for ln in game.d["cycle"]["ending"]["lines"]:
			_text_c(ln, Vector2(360, y), 22)
			y += 38.0
	else:
		_text_c("용사들은 빈손으로 돌아갔어요", Vector2(360, 530), 24)
	_text_c("%d차 원정 클리어   도감 %d/%d" % [int(rw.get("cycle", 1)), game.meta["owned"].size(), game.d["monster_order"].size()], Vector2(360, 700), 22, C_DIM)
	_text_c("%s +%d" % [game.currency_name(), int(rw.get("regret", 0))], Vector2(360, 760), 32, Color("9fd8ff"))
	if rw.get("cycle_up", false):
		_text_c("%d차 원정이 열렸어요" % (int(rw["cycle"]) + 1), Vector2(360, 820), 26, C_RED)
		_text_c("용사들이 더 강해져서, 새 기술을 익히고 돌아와요", Vector2(360, 858), 19, C_DIM)
	if end:
		_text_c("이제 끝없는 원정이 이어져요", Vector2(360, 896), 19, C_GOLD)
	_btn("title", Rect2(150, 940, 420, 90), "처음으로", true, C_BTN, 34)
