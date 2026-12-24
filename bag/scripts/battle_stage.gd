extends RefCounted
# 전투 전용 화면. 던전 전체 대신 "지금 싸우는 방" 하나를 크게 보여주고,
# 몬스터(아래)와 용사(위)가 마주 보며 공격/스킬/함정 연출을 한다.
# 게임 규칙은 sim.gd 가 하고, 여기는 sim 이벤트를 받아 보여주기만 한다.

const GOLD := Color("ffcf4a")
const RED := Color("ef5a6a")
const GREEN := Color("56d08a")
const TEXT := Color("f3f0ff")
const DIM := Color("9a93b8")
const AREA := Rect2(0, 150, 720, 790)
const SLOT_POS := [Vector2(150, 700), Vector2(360, 700), Vector2(570, 700), Vector2(255, 850), Vector2(465, 850)]
const MON_SIZE := 104.0
const INTRO := 1.0

var v: Node2D
var sim
var intro_t := 0.0
var room_t := 0.0
var t := 0.0
var scroll := 0.0
var lunge := {}
var cast_t := 0.0
var dead := {}
var fx: Array = []
var banner := {}
var flash_col := Color(0, 0, 0, 0)

func start(view: Node2D, s) -> void:
	v = view
	sim = s
	intro_t = 0.0
	room_t = 1.0
	scroll = 0.0
	lunge.clear()
	dead.clear()
	fx.clear()
	banner = {}
	flash_col = Color(0, 0, 0, 0)

func skip_intro() -> void:
	intro_t = INTRO + 1.0

func intro_done() -> bool:
	return intro_t >= INTRO

# ---------- 위치 ----------
func mon_pos(uid: int) -> Vector2:
	for r in sim.rooms.size():
		for m in sim.rooms[r]["mons"]:
			if m["uid"] == uid:
				return SLOT_POS[mini(m["slot"], SLOT_POS.size() - 1)]
	return Vector2(360, 700)

func hero_index(uid: int) -> int:
	for i in sim.heroes.size():
		if sim.heroes[i]["uid"] == uid:
			return i
	return 0

func hero_pos(uid: int) -> Vector2:
	var n: int = sim.heroes.size()
	var i := hero_index(uid)
	var per := 5
	var row := i / per
	var col := i % per
	var cnt := mini(per, n - row * per)
	var spacing := 118.0 if cnt <= 5 else 100.0
	var x := 360.0 + (col - (cnt - 1) * 0.5) * spacing
	var y := 470.0 - row * 130.0 + (col % 2) * 16.0
	# 방에 들어올 때 위쪽 문에서 내려온다
	var k := clampf(room_t / 0.7, 0.0, 1.0)
	var ease_k := 1.0 - pow(1.0 - k, 3.0)
	y -= (1.0 - ease_k) * 260.0
	if intro_t < INTRO:
		y -= (1.0 - clampf(intro_t / 0.7, 0.0, 1.0)) * 120.0
	return Vector2(x, y)

func _hero(uid: int) -> Dictionary:
	for h in sim.heroes:
		if h["uid"] == uid:
			return h
	return {}

func _mon(uid: int) -> Dictionary:
	for r in sim.rooms:
		for m in r["mons"]:
			if m["uid"] == uid:
				return m
	return {}

func _lord_pos() -> Vector2:
	if sim.cur < sim.rooms.size():
		for m in sim.rooms[sim.cur]["mons"]:
			if m["inst"].get("lord", false):
				return mon_pos(m["uid"])
	return Vector2(360, 700)

func _heroes_alive_pos() -> Array:
	return sim.alive_heroes().map(func(h): return hero_pos(h["uid"]))

func _mons_alive_pos() -> Array:
	if sim.cur >= sim.rooms.size():
		return []
	return sim.alive_mons(sim.cur).map(func(m): return mon_pos(m["uid"]))

# ---------- 이벤트 → 연출 ----------
func _add(d: Dictionary) -> void:
	d["wait"] = d.get("wait", 0.0)
	d["t"] = d["dur"]
	fx.append(d)

func _say(txt: String, col: Color, dur: float = 1.1, size: int = 44) -> void:
	banner = {"txt": txt, "col": col, "t": dur, "dur": dur, "size": size}

func _flash(col: Color) -> void:
	flash_col = col

func _el_col(el: String) -> Color:
	return v._ec(el)

func on_event(e: Dictionary) -> void:
	# 빠른 배속/건너뛰기에서는 연출을 만들지 않는다 (수백 개가 쌓여 끊김)
	if v.speed >= 8 or fx.size() > 80:
		return
	match e["k"]:
		"enter":
			if int(e["room"]) > 0:
				room_t = 0.0
			_say("%d방" % (int(e["room"]) + 1), Color(1, 1, 1, 0.9), 0.9, 40)
		"mon_atk", "hero_atk":
			lunge[e["uid"]] = 0.28
		"mon_hit":
			var h := _hero(e["src"])
			var b := mon_pos(e["uid"])
			var a := hero_pos(e["src"])
			var col := _el_col(h["el"]) if not h.is_empty() else Color.WHITE
			if not h.is_empty() and h["dtype"] == "magic":
				_add({"k": "proj", "a": a, "b": b, "col": col, "dur": 0.2, "big": true})
			elif not h.is_empty() and h["skill"] == "snipe":
				_add({"k": "proj", "a": a, "b": b, "col": Color("e8f0ff"), "dur": 0.16, "big": false})
			else:
				_add({"k": "slash", "b": b, "col": Color.WHITE, "dur": 0.2, "wait": 0.08})
			_add({"k": "burst", "a": b, "col": col, "dur": 0.25, "wait": 0.12, "r": 44.0 if float(e.get("mu", 1.0)) <= 1.0 else 64.0})
		"hero_hit":
			var b2 := hero_pos(e["uid"])
			if e["src"] >= 0:
				var m := _mon(e["src"])
				var a2 := mon_pos(e["src"])
				var col2 := _el_col(m["el"]) if not m.is_empty() else Color.WHITE
				if not m.is_empty() and m["dtype"] == "magic":
					_add({"k": "proj", "a": a2, "b": b2, "col": col2, "dur": 0.2, "big": true})
				else:
					_add({"k": "slash", "b": b2, "col": Color(1, 0.92, 0.8), "dur": 0.2, "wait": 0.08})
				_add({"k": "burst", "a": b2, "col": col2, "dur": 0.25, "wait": 0.12, "r": 44.0 if float(e.get("mu", 1.0)) <= 1.0 else 64.0})
			else:
				_add({"k": "burst", "a": b2, "col": GREEN, "dur": 0.3, "r": 40.0})
		"hero_die":
			dead[e["uid"]] = 0.0
			_add({"k": "ring", "a": hero_pos(e["uid"]), "col": GOLD, "dur": 0.5, "r": 70.0})
		"mon_die":
			dead[e["uid"]] = 0.0
			_add({"k": "ring", "a": mon_pos(e["uid"]), "col": Color(0.8, 0.8, 0.9), "dur": 0.5, "r": 60.0})
		"heal":
			_add({"k": "sparkle", "a": hero_pos(e["uid"]), "col": GREEN, "dur": 0.9})
		"revive_hero":
			_add({"k": "sparkle", "a": hero_pos(e["uid"]), "col": Color("fff3a0"), "dur": 1.0})
			_add({"k": "ring", "a": hero_pos(e["uid"]), "col": Color("fff3a0"), "dur": 0.7, "r": 80.0})
		"mon_revive":
			_add({"k": "sparkle", "a": mon_pos(e["uid"]), "col": Color("fff3a0"), "dur": 1.0})
			_add({"k": "ring", "a": mon_pos(e["uid"]), "col": Color("fff3a0"), "dur": 0.7, "r": 80.0})
		"stagger":
			var hp5 := hero_pos(e["uid"])
			_add({"k": "ring", "a": hp5, "col": GOLD if e["cancel"] else Color.WHITE, "dur": 0.5, "r": 90.0, "w": 7.0})
			_add({"k": "stars", "a": hp5 + Vector2(0, -50), "col": GOLD, "dur": 1.2})
			if e["cancel"]:
				_say("기술을 끊었다!", GOLD, 1.0, 44)
				_flash(Color(1, 0.9, 0.4, 0.2))
		"guard":
			_add({"k": "ring", "a": mon_pos(e["uid"]), "col": Color("8fd8ff"), "dur": 0.6, "r": 80.0, "w": 6.0})
		"guard_hit":
			_add({"k": "burst", "a": mon_pos(e["uid"]), "col": Color("8fd8ff"), "dur": 0.25, "r": 50.0})
		"hero_warn":
			_say(e["name"] + " 준비!", Color("ffa24a"), 1.0, 40)
		"hero_cs":
			_cs_fx(e)
		"mon_stun":
			var p := mon_pos(e["uid"])
			_add({"k": "ring", "a": p, "col": GOLD, "dur": 0.5, "r": 70.0})
			_add({"k": "stars", "a": p + Vector2(0, -60), "col": GOLD, "dur": 2.0})
		"lord_skill":
			cast_t = 0.7
			_say(e["name"] + "!", GOLD, 1.3, 50)
			var lp := _lord_pos()
			match String(e.get("skill", "")):
				"roar":
					for i in 3:
						_add({"k": "ring", "a": lp, "col": Color("ffd96a"), "dur": 0.8, "r": 520.0, "wait": i * 0.18, "w": 8.0})
					v.shake = maxf(v.shake, 0.4)
				"fog":
					for hp in _heroes_alive_pos():
						_add({"k": "cloud", "a": hp, "col": Color("8aff6a"), "dur": 1.6})
				"mend":
					for mp in _mons_alive_pos():
						_add({"k": "sparkle", "a": mp, "col": GREEN, "dur": 1.0})
			_flash(Color(1, 0.85, 0.3, 0.35))
		"trap":
			match String(e["kind"]):
				"spike":
					for hp2 in _heroes_alive_pos():
						_add({"k": "spikes", "a": hp2, "col": Color("c8d0e0"), "dur": 0.7})
					_say("가시 함정!", GOLD, 0.9, 38)
				"poison":
					for hp3 in _heroes_alive_pos():
						_add({"k": "cloud", "a": hp3, "col": Color("9a6aff"), "dur": 1.4})
					_say("독 함정!", Color("c8a8ff"), 0.9, 38)
				_:
					for hp4 in _heroes_alive_pos():
						_add({"k": "ring", "a": hp4, "col": Color("8fd8ff"), "dur": 0.6, "r": 60.0})
					_say("늑대 송곳니 함정!", Color("8fd8ff"), 0.9, 34)
		"disarm":
			_say("함정 해제됨", DIM, 0.9, 34)
		"core_hit":
			_flash(Color(1, 0.2, 0.2, 0.45))
			_say("곳간 침공! -%d" % e["v"], RED, 1.4, 48)
			v.shake = maxf(v.shake, 0.6)

func _cs_fx(e: Dictionary) -> void:
	var caster := hero_pos(e["uid"])
	_say(e["name"] + "!", RED, 1.1, 48)
	match String(e.get("kind", "")):
		"aoe":
			var i := 0
			for mp in _mons_alive_pos():
				_add({"k": "meteor", "a": mp, "col": Color("ff8a3d"), "dur": 0.35, "wait": 0.1 * i})
				_add({"k": "burst", "a": mp, "col": Color("ffb347"), "dur": 0.5, "wait": 0.35 + 0.1 * i, "r": 90.0})
				i += 1
			_flash(Color(1, 0.5, 0.15, 0.3))
		"weaken":
			for mp2 in _mons_alive_pos():
				_add({"k": "cloud", "a": mp2, "col": Color("b080ff"), "dur": 1.4})
			_add({"k": "ring", "a": caster, "col": Color("b080ff"), "dur": 0.8, "r": 500.0, "w": 6.0})
		"heal_all":
			for hp in _heroes_alive_pos():
				_add({"k": "sparkle", "a": hp, "col": GREEN, "dur": 1.0})
			_add({"k": "ring", "a": caster, "col": GREEN, "dur": 0.7, "r": 120.0})
		"enrage":
			_add({"k": "ring", "a": caster, "col": RED, "dur": 0.9, "r": 130.0, "w": 8.0})
			_add({"k": "aura", "a": caster, "col": RED, "dur": 1.6})
			_flash(Color(0.9, 0.1, 0.1, 0.25))
		_:
			_add({"k": "ring", "a": caster, "col": RED, "dur": 0.6, "r": 90.0})

# ---------- 갱신 ----------
func update(dt: float) -> void:
	t += dt
	intro_t += dt
	room_t += dt
	if sim.phase == "move":
		scroll += dt * 260.0
	cast_t = maxf(0.0, cast_t - dt)
	for k in lunge.keys():
		lunge[k] -= dt
		if lunge[k] <= 0.0:
			lunge.erase(k)
	for k in dead.keys():
		dead[k] += dt
	for f in fx:
		if f["wait"] > 0.0:
			f["wait"] -= dt
		else:
			f["t"] -= dt
	fx = fx.filter(func(f): return f["t"] > 0.0)
	if not banner.is_empty():
		banner["t"] -= dt
		if banner["t"] <= 0.0:
			banner = {}
	flash_col.a = maxf(0.0, flash_col.a - dt * 1.6)

# ---------- 그리기 ----------
func draw() -> void:
	var el: String = sim.rooms[mini(sim.cur, sim.rooms.size() - 1)]["el"]
	_bg(el)
	_header(el)
	var cur_room: int = mini(sim.cur, sim.rooms.size() - 1)
	var room: Dictionary = sim.rooms[cur_room]
	if room["trap"] != "":
		v._draw_item_tile(room["trap"], Rect2(360 - 24, 560, 48, 48))
	# 다음 방으로 이동 중이면 다음 방 몬스터가 아래에서 올라온다
	var moving: bool = sim.phase == "move" and sim.cur + 1 < sim.rooms.size()
	if moving:
		var ratio := clampf(sim.move_t / float(sim.cfg["room_move_delay"]), 0.0, 1.0)
		for m in sim.rooms[sim.cur + 1]["mons"]:
			_draw_mon_unit(m, Vector2(0, ratio * 360.0))
	else:
		for m in room["mons"]:
			_draw_mon_unit(m, Vector2.ZERO)
	for i in sim.heroes.size():
		_draw_hero_unit(sim.heroes[i])
	_draw_casts()
	_draw_fx()
	_draw_bags()
	if flash_col.a > 0.01:
		v.draw_rect(AREA, flash_col)
	if not banner.is_empty():
		var a := clampf(banner["t"] / 0.3, 0.0, 1.0) * clampf((banner["dur"] - banner["t"]) / 0.12, 0.0, 1.0)
		var c: Color = banner["col"]
		c.a = a
		v._text_c(banner["txt"], Vector2(360, 330), int(banner["size"]) + 2, Color(0, 0, 0, a * 0.6))
		v._text_c(banner["txt"], Vector2(360, 326), banner["size"], c)
	if sim.done:
		var win: bool = sim.alive_heroes().is_empty()
		v._text_c("용사 파티 격퇴!" if win else "곳간이 습격당했다", Vector2(360, 540), 46, GREEN if win else RED)
	if intro_t < INTRO:
		var a2 := 1.0 - clampf(intro_t / INTRO, 0.0, 1.0)
		v.draw_rect(AREA, Color(0, 0, 0, 0.7 * a2))
		v._text_c("웨이브 %d 습격!" % v.game.run["wave"], Vector2(360, 480), 56, Color(GOLD.r, GOLD.g, GOLD.b, a2))
		v._text_c("용사 파티가 쳐들어왔다", Vector2(360, 548), 26, Color(1, 1, 1, a2))

func _bg(el: String) -> void:
	var ec: Color = _el_col(el)
	var wall := ec.darkened(0.8)
	var floor_c := ec.darkened(0.7)
	var tw: Texture2D = v._img("rooms", "stage_wall_" + el)
	var tf: Texture2D = v._img("rooms", "stage_floor_" + el)
	if tw != null and tf != null:
		v.draw_texture_rect(tw, Rect2(0, 150, 720, 290), false)
		v.draw_texture_rect(tf, Rect2(0, 440, 720, 500), false)
		v.draw_rect(Rect2(0, 150, 720, 790), Color(0, 0, 0, 0.3))
	else:
		v.draw_rect(Rect2(0, 150, 720, 290), wall)
		v.draw_rect(Rect2(0, 440, 720, 500), floor_c)
		for r in 7:
			var y := 156.0 + r * 40.0
			v.draw_line(Vector2(0, y), Vector2(720, y), Color(0, 0, 0, 0.25), 2.0)
			var off := 0.0 if r % 2 == 0 else 45.0
			for c in 9:
				var x := off + c * 90.0
				v.draw_line(Vector2(x, y), Vector2(x, y + 40), Color(0, 0, 0, 0.18), 2.0)
	# 문
	v.draw_rect(Rect2(310, 196, 100, 170), Color(0, 0, 0, 0.55))
	v.draw_arc(Vector2(360, 196), 50, PI, TAU, 16, Color(0, 0, 0, 0.55), 6.0)
	# 횃불
	for tx in [80.0, 640.0]:
		v.draw_rect(Rect2(tx - 5, 290, 10, 40), Color("5a3a1a"))
		var fl := 14.0 + sin(t * 9.0 + tx) * 3.0
		v.draw_circle(Vector2(tx, 280), fl * 2.4, Color(1, 0.6, 0.2, 0.12))
		v.draw_colored_polygon(PackedVector2Array([Vector2(tx - 9, 288), Vector2(tx, 288 - fl * 2.0), Vector2(tx + 9, 288)]), Color("ffb347"))
		v.draw_colored_polygon(PackedVector2Array([Vector2(tx - 5, 288), Vector2(tx, 288 - fl), Vector2(tx + 5, 288)]), Color("ffe9a0"))
	# 바닥 선 (움직이면 흐른다)
	v.draw_line(Vector2(0, 440), Vector2(720, 440), Color(0, 0, 0, 0.35), 3.0)
	for i in 9:
		var y2 := 440.0 + fmod(i * 70.0 + scroll, 560.0)
		if y2 > 440.0 and y2 < 940.0:
			v.draw_line(Vector2(0, y2), Vector2(720, y2), Color(1, 1, 1, 0.05 + (y2 - 440.0) / 500.0 * 0.06), 2.0)
	for i in 9:
		v.draw_line(Vector2(360 + (i - 4) * 30, 440), Vector2(360 + (i - 4) * 150, 940), Color(1, 1, 1, 0.05), 2.0)
	# 속성 분위기
	for i in 8:
		var ph := fmod(t * 0.25 + i * 0.125, 1.0)
		var x2 := 40.0 + fmod(i * 97.0, 640.0)
		match el:
			"lava":
				v.draw_circle(Vector2(x2, 930 - ph * 480), 4, Color(1, 0.55, 0.2, 0.5 * (1 - ph)))
			"ice":
				v.draw_circle(Vector2(x2 + sin(t + i) * 20, 200 + ph * 700), 3, Color(0.9, 0.97, 1, 0.55 * (1 - ph)))
			"swamp":
				v.draw_circle(Vector2(x2, 900 - ph * 200), 26 + ph * 20, Color(0.5, 0.9, 0.4, 0.05))
			_:
				v.draw_circle(Vector2(x2, 920 - ph * 600), 6, Color(0.7, 0.4, 1, 0.4 * (1 - ph)))
	v.draw_rect(Rect2(0, 440, 720, 500), Color(ec.r, ec.g, ec.b, 0.06))

func _header(el: String) -> void:
	var ec: Color = _el_col(el)
	var cur: int = mini(sim.cur, sim.rooms.size() - 1)
	v.draw_rect(Rect2(0, 150, 720, 50), Color(0, 0, 0, 0.45))
	v._text("%d방" % (cur + 1), Vector2(24, 186), 28)
	v._chip(v._ename(el), Rect2(100, 160, 76, 30), ec.darkened(0.2), 18)
	for i in sim.rooms.size():
		var done: bool = i < sim.cur or (i == sim.cur and sim.phase == "move")
		var col: Color = GOLD if i == cur else (GREEN if done else Color(1, 1, 1, 0.25))
		v.draw_circle(Vector2(560 + i * 36, 175), 11 if i == cur else 8, col)
	v._text("경과 %.0f초" % sim.time, Vector2(420, 186), 16, DIM)

func _draw_mon_unit(m: Dictionary, off: Vector2) -> void:
	var uid: int = m["uid"]
	var p: Vector2 = mon_pos(uid) + off
	var inst: Dictionary = m["inst"]
	var md: Dictionary = sim.d["monsters"][m["id"]]
	var ec: Color = _el_col(md["element"])
	# 바닥 속성 링
	v.draw_arc(p + Vector2(0, 44), 54, 0, TAU, 28, Color(ec.r, ec.g, ec.b, 0.55), 4.0)
	if not m["alive"]:
		var dtm: float = dead.get(uid, 99.0)
		if dtm < 0.6:
			v._draw_monster(m["id"], p, MON_SIZE, 0.0, inst["ghost"], "die", dtm / 0.6)
		else:
			_tomb(p + Vector2(0, 20))
		return
	var lg: float = lunge.get(uid, 0.0)
	var jit := Vector2.ZERO
	var fl := 0.0
	if v.flash.has(uid):
		fl = 0.5
		jit = Vector2(randf_range(-4, 4), randf_range(-3, 3))
	var lp := Vector2(0, -sin(lg / 0.28 * PI) * 34.0) if lg > 0.0 else Vector2.ZERO
	var sz := MON_SIZE * (1.12 if inst.get("lord", false) else 1.0)
	var pose := ""
	var pt := 0.0
	if lg > 0.0:
		pose = "attack"
		pt = 1.0 - lg / 0.28
	elif v.flash.has(uid):
		pose = "hurt"
		pt = clampf(1.0 - float(v.flash[uid]) / 0.3, 0.0, 1.0)
	if inst.get("lord", false) and cast_t > 0.0:
		pose = "cast"
		pt = 1.0 - cast_t / 0.7
	v._draw_monster(m["id"], p + lp + jit, sz, fl, inst["ghost"], pose, pt)
	if m.get("shield", 0.0) > 0.0:
		var sa := 0.35 + 0.15 * sin(t * 8.0)
		v.draw_circle(p + Vector2(0, 6), 62.0, Color(0.55, 0.85, 1.0, sa * 0.5))
		v.draw_arc(p + Vector2(0, 6), 62.0, 0, TAU, 28, Color(0.7, 0.92, 1.0, 0.9), 4.0)
	if inst.get("star", 1) > 1:
		v._text_c("★".repeat(int(inst["star"])), p + Vector2(0, -62), 16, GOLD)
	v._bar(Rect2(p.x - 44, p.y + 64, 88, 10), m["hp"] / m["maxhp"], GREEN)
	v._text_c(md["name"], p + Vector2(0, 86), 15, DIM)
	if m.get("stun", 0.0) > 0.0:
		v._chip("기절", Rect2(p.x - 26, p.y - 76, 52, 22), Color("b0902a"), 14)
	elif m.get("weak", 0.0) > 0.0:
		v._chip("약화", Rect2(p.x - 26, p.y - 76, 52, 22), Color("7a4aaa"), 14)

func _tomb(p: Vector2) -> void:
	v._panel(Rect2(p.x - 14, p.y - 18, 28, 36), Color("5a5870"), Color("2a2838"), 10, 2)
	v.draw_line(p + Vector2(0, -8), p + Vector2(0, 8), Color("2a2838"), 3.0)
	v.draw_line(p + Vector2(-6, -2), p + Vector2(6, -2), Color("2a2838"), 3.0)

func _draw_hero_unit(h: Dictionary) -> void:
	var uid: int = h["uid"]
	var hd: Dictionary = sim.d["heroes"][h["id"]]
	var boss: bool = hd.get("boss", false)
	var p: Vector2 = hero_pos(uid)
	var ec: Color = _el_col(hd["element"])
	if not h["alive"]:
		var dt: float = dead.get(uid, 0.0)
		if dt > 0.6:
			return
		# 쓰러지며 사라진다
		v.draw_arc(p + Vector2(0, 40), 46, 0, TAU, 24, Color(ec.r, ec.g, ec.b, 0.3 * (1.0 - dt / 0.6)), 4.0)
		v._draw_hero(h["id"], p, 108.0 if boss else 82.0, 0.0, "die", dt / 0.6)
		return
	v.draw_arc(p + Vector2(0, 40), 50 if not boss else 64, 0, TAU, 28, Color(ec.r, ec.g, ec.b, 0.6), 4.0)
	var lg: float = lunge.get(uid, 0.0)
	var lp := Vector2(0, sin(lg / 0.28 * PI) * 34.0) if lg > 0.0 else Vector2.ZERO
	var jit := Vector2.ZERO
	var fl := 0.0
	if v.flash.has(uid):
		fl = 0.5
		jit = Vector2(randf_range(-4, 4), randf_range(-3, 3))
	var march := 0.0
	if sim.phase == "move":
		march = absf(sin(t * 10.0 + float(hero_index(uid)))) * 8.0
	var sz := 108.0 if boss else 82.0
	var hpose := ""
	var hpt := 0.0
	if lg > 0.0:
		hpose = "attack"
		hpt = 1.0 - lg / 0.28
	elif v.flash.has(uid):
		hpose = "hurt"
		hpt = clampf(1.0 - float(v.flash[uid]) / 0.3, 0.0, 1.0)
	elif sim.phase == "move":
		hpose = "walk"
		hpt = fmod(t * 5.0 + hero_index(uid) * 0.25, 1.0)
	v._draw_hero(h["id"], p + lp + jit - Vector2(0, march), sz, fl, hpose, hpt)
	var bw := 96.0 if boss else 80.0
	v._bar(Rect2(p.x - bw * 0.5, p.y + sz * 0.58, bw, 9), h["hp"] / h["maxhp"], RED)
	var cy := p.y - sz * 0.72
	if h["poison_t"] > 0.0:
		v._chip("중독", Rect2(p.x - 28, cy, 56, 22), Color("5a8a3a"), 14)
	elif h["slow_t"] > 0.0:
		v._chip("둔화", Rect2(p.x - 28, cy, 56, 22), Color("4a8ab8"), 14)
	if h["enraged"]:
		v._chip("광폭", Rect2(p.x - 28, cy - 24, 56, 22), Color("b03a48"), 14)

# 스킬 시전 준비: 고리가 차오르고 대상을 표시한다 (막을 수 있다!)
func _draw_casts() -> void:
	var any_cast := false
	for h0 in sim.heroes:
		if h0["alive"] and h0["cast"] > 0.0 and not h0["cs"].is_empty():
			any_cast = true
	if any_cast:
		var pl := 0.5 + 0.5 * sin(t * 14.0)
		v._text_c("용사가 기술을 준비 중! 눌러서 끊어요", Vector2(360, 912), 22, Color(1, 0.8 + 0.2 * pl, 0.4))
	for h in sim.heroes:
		if not h["alive"] or h["cs"].is_empty() or h["cast"] <= 0.0:
			continue
		var cs: Dictionary = h["cs"]
		var p := hero_pos(h["uid"])
		var prog: float = 1.0 - h["cast"] / cs["windup"]
		var pulse := 0.5 + 0.5 * sin(t * 18.0)
		v.draw_arc(p + Vector2(0, 8), 64, -PI / 2, -PI / 2 + TAU * prog, 32, Color("ffa24a"), 7.0)
		v.draw_circle(p + Vector2(0, 8), 62, Color(1, 0.6, 0.2, 0.10 + 0.12 * pulse))
		v._text_c(cs["name"], p + Vector2(0, -78), 20, Color(1, 0.75 + 0.2 * pulse, 0.3))
		# 대상 표시
		var tgt: Array = []
		var living: Array = sim.alive_mons(sim.cur) if sim.cur < sim.rooms.size() else []
		if living.is_empty():
			continue
		match cs["kind"]:
			"aoe", "weaken":
				tgt = living
			"stun", "snipe":
				var best: Dictionary = living[0]
				for m in living:
					if m["atk"] > best["atk"]:
						best = m
				tgt = [best]
			"assassinate":
				var low: Dictionary = living[0]
				for m2 in living:
					if m2["hp"] / m2["maxhp"] < low["hp"] / low["maxhp"]:
						low = m2
				tgt = [low]
		for m3 in tgt:
			var mp := mon_pos(m3["uid"])
			var r := 62.0 - pulse * 6.0
			v.draw_arc(mp + Vector2(0, 8), r, 0, TAU, 28, Color(1, 0.3, 0.3, 0.9), 4.0)
			v.draw_line(mp + Vector2(-r - 8, 8), mp + Vector2(-r + 14, 8), Color(1, 0.3, 0.3, 0.9), 3.0)
			v.draw_line(mp + Vector2(r + 8, 8), mp + Vector2(r - 14, 8), Color(1, 0.3, 0.3, 0.9), 3.0)

func _draw_bags() -> void:
	for b in v.bags:
		var a := clampf(b["t"] * 2.0, 0.0, 1.0)
		if b["coin"]:
			v.draw_circle(b["pos"], 7, Color(1, 0.82, 0.25, a))
			v.draw_arc(b["pos"], 7, 0, TAU, 12, Color(0.6, 0.4, 0.05, a), 2.0)
		else:
			v._ellipse(b["pos"], 18, 16, Color("a56f36"))
			v.draw_circle(b["pos"] + Vector2(0, -16), 6, Color("a56f36"))

func _draw_fx() -> void:
	for f in fx:
		if f["wait"] > 0.0:
			continue
		var p: float = 1.0 - f["t"] / f["dur"]
		var col: Color = f["col"]
		match f["k"]:
			"burst":
				var r: float = f.get("r", 44.0) * (0.4 + 0.6 * p)
				v.draw_arc(f["a"], r, 0, TAU, 20, Color(col.r, col.g, col.b, 1.0 - p), 5.0 * (1.0 - p) + 1.0)
				v.draw_circle(f["a"], r * 0.5, Color(col.r, col.g, col.b, 0.35 * (1.0 - p)))
				for i in 6:
					var ang := TAU * i / 6.0 + 0.4
					v.draw_line(f["a"] + Vector2(cos(ang), sin(ang)) * r * 0.6, f["a"] + Vector2(cos(ang), sin(ang)) * r * 1.15, Color(1, 1, 1, 1.0 - p), 3.0)
			"ring":
				var r2: float = f["r"] * p
				v.draw_arc(f["a"], r2, 0, TAU, 32, Color(col.r, col.g, col.b, 1.0 - p), f.get("w", 5.0))
			"slash":
				var c: Vector2 = f["b"]
				var s := 52.0
				v.draw_line(c + Vector2(-s, -s) * (1.0 - p * 0.3), c + Vector2(s, s) * (p * 1.2 - 0.2), Color(col.r, col.g, col.b, 1.0 - p), 7.0 * (1.0 - p) + 2.0)
				v.draw_line(c + Vector2(s, -s * 0.6) * (1.0 - p * 0.3), c + Vector2(-s, s * 0.6) * (p * 1.2 - 0.2), Color(1, 1, 1, 0.7 * (1.0 - p)), 3.0)
			"proj":
				var a: Vector2 = f["a"]
				var b: Vector2 = f["b"]
				var pos := a.lerp(b, p)
				var tail := a.lerp(b, maxf(0.0, p - 0.25))
				if f.get("big", false):
					v.draw_line(tail, pos, Color(col.r, col.g, col.b, 0.5), 10.0)
					v.draw_circle(pos, 15, Color(col.r, col.g, col.b, 0.9))
					v.draw_circle(pos, 7, Color(1, 1, 1, 0.95))
				else:
					v.draw_line(tail, pos, Color(1, 1, 1, 0.9), 4.0)
					v.draw_circle(pos, 5, Color(col.r, col.g, col.b, 1.0))
			"meteor":
				var tp: Vector2 = f["a"]
				var from := tp + Vector2(60, -520)
				var pos2 := from.lerp(tp, p)
				v.draw_line(from.lerp(tp, maxf(0.0, p - 0.3)), pos2, Color(1, 0.6, 0.2, 0.7), 14.0)
				v.draw_circle(pos2, 22, Color(1, 0.55, 0.15, 1.0))
				v.draw_circle(pos2, 11, Color(1, 0.95, 0.6, 1.0))
			"sparkle":
				for i in 7:
					var ph := fmod(p + i * 0.14, 1.0)
					var sx: float = f["a"].x + sin(i * 2.3 + p * 3.0) * 40.0
					var sy: float = f["a"].y + 30.0 - ph * 110.0
					v.draw_circle(Vector2(sx, sy), 5.0 * (1.0 - ph) + 1.0, Color(col.r, col.g, col.b, 1.0 - ph))
					v.draw_line(Vector2(sx - 5, sy), Vector2(sx + 5, sy), Color(1, 1, 1, 1.0 - ph), 2.0)
					v.draw_line(Vector2(sx, sy - 5), Vector2(sx, sy + 5), Color(1, 1, 1, 1.0 - ph), 2.0)
			"cloud":
				for i in 5:
					var ang2 := TAU * i / 5.0 + t
					v.draw_circle(f["a"] + Vector2(cos(ang2), sin(ang2) * 0.5) * 34.0, 30.0, Color(col.r, col.g, col.b, 0.18 * (1.0 - p)))
				v.draw_circle(f["a"], 36.0, Color(col.r, col.g, col.b, 0.22 * (1.0 - p)))
			"spikes":
				for i in 5:
					var bx: float = f["a"].x + (i - 2) * 22.0
					var hgt := sin(p * PI) * 54.0
					v.draw_colored_polygon(PackedVector2Array([Vector2(bx - 9, f["a"].y + 52), Vector2(bx, f["a"].y + 52 - hgt), Vector2(bx + 9, f["a"].y + 52)]), Color(col.r, col.g, col.b, 1.0))
			"stars":
				for i in 3:
					var ang3 := t * 5.0 + TAU * i / 3.0
					v._text_c("*", f["a"] + Vector2(cos(ang3) * 30, sin(ang3) * 8), 34, Color(col.r, col.g, col.b, 1.0))
			"aura":
				v.draw_circle(f["a"] + Vector2(0, 8), 70.0 + sin(t * 12.0) * 4.0, Color(col.r, col.g, col.b, 0.22 * (1.0 - p)))
