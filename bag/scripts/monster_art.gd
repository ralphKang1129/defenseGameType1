extends RefCounted
# 코드로 그리는 몬스터 모습. data/monsters.json 의 "look" 설정을 읽어 몸/부위/얼굴을 겹쳐 그린다.
# 이미지(assets/monsters/*.png)가 있으면 view 쪽에서 그걸 우선 쓴다.
# 다각형은 볼록해야 하므로 삼각형/타원 위주로 쌓는다.

const INK := Color("1d1b2e")
const BONE := Color("efe3c0")

var ci: CanvasItem
var ghost := false
var t := 0.0

func _tc(c: Color) -> Color:
	if ghost:
		var g := c.lerp(Color("bfe9ff"), 0.55)
		g.a = 0.72
		return g
	return c

func _ell(c: Vector2, rx: float, ry: float, col: Color, outline: bool = true, w: float = 3.0) -> void:
	var pts := PackedVector2Array()
	for i in 28:
		var a := TAU * i / 28.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	ci.draw_colored_polygon(pts, _tc(col))
	if outline:
		pts.append(pts[0])
		ci.draw_polyline(pts, _tc(INK), w, true)

func _poly(pts: PackedVector2Array, col: Color, outline: bool = true, w: float = 3.0) -> void:
	ci.draw_colored_polygon(pts, _tc(col))
	if outline:
		var o := pts.duplicate()
		o.append(pts[0])
		ci.draw_polyline(o, _tc(INK), w, true)

func _tri(a: Vector2, b: Vector2, c: Vector2, col: Color, outline: bool = true) -> void:
	_poly(PackedVector2Array([a, b, c]), col, outline, 2.5)

# 입체감 있는 타원: 어두운 테두리 → 밝은 속 → 하이라이트
func _shaded(c: Vector2, rx: float, ry: float, col: Color) -> void:
	_ell(c, rx, ry, col.darkened(0.28))
	_ell(c + Vector2(-rx * 0.06, -ry * 0.1), rx * 0.88, ry * 0.86, col, false)
	_ell(c + Vector2(-rx * 0.32, -ry * 0.42), rx * 0.3, ry * 0.15, Color(1, 1, 1, 0.3), false)

func _rrect(c: Vector2, hw: float, hh: float, cut: float, col: Color, outline: bool = true) -> void:
	_poly(PackedVector2Array([
		c + Vector2(-hw + cut, -hh), c + Vector2(hw - cut, -hh), c + Vector2(hw, -hh + cut), c + Vector2(hw, hh - cut),
		c + Vector2(hw - cut, hh), c + Vector2(-hw + cut, hh), c + Vector2(-hw, hh - cut), c + Vector2(-hw, -hh + cut)]), col, outline)

func _eyes(fc: Vector2, rx: float, ry: float, style: String, ecol: Color) -> void:
	var sp := rx * 0.5
	var r := minf(rx, ry) * 0.26
	var ey := fc + Vector2(0, -ry * 0.05)
	match style:
		"cyclops":
			var rr := r * 1.7
			_ell(ey, rr, rr, Color.WHITE, true, 2.5)
			_ell(ey, rr * 0.55, rr * 0.55, ecol, false)
			ci.draw_circle(ey + Vector2(0, 0), rr * 0.25, _tc(INK))
		"glow":
			for sx in [-1, 1]:
				var p: Vector2 = ey + Vector2(sx * sp, 0)
				ci.draw_circle(p, r * 1.5, _tc(Color(ecol.r, ecol.g, ecol.b, 0.28)))
				ci.draw_circle(p, r * 0.95, _tc(ecol))
				ci.draw_circle(p, r * 0.4, _tc(Color.WHITE))
		"hollow":
			for sx in [-1, 1]:
				var p2: Vector2 = ey + Vector2(sx * sp, 0)
				_ell(p2, r * 1.0, r * 1.25, Color("0d0b16"), false)
				ci.draw_circle(p2 + Vector2(0, r * 0.1), r * 0.4, _tc(ecol))
		"slit":
			for sx in [-1, 1]:
				var p3: Vector2 = ey + Vector2(sx * sp, 0)
				_ell(p3, r * 1.15, r * 0.95, ecol, true, 2.0)
				_ell(p3, r * 0.3, r * 0.85, INK, false)
		"angry":
			for sx in [-1, 1]:
				var p4: Vector2 = ey + Vector2(sx * sp, 0)
				_ell(p4, r * 1.05, r * 1.05, Color.WHITE, true, 2.0)
				ci.draw_circle(p4 + Vector2(0, r * 0.1), r * 0.55, _tc(ecol if ecol != Color.WHITE else INK))
				ci.draw_line(p4 + Vector2(-sx * r * 1.4, -r * 1.7), p4 + Vector2(sx * r * 0.9, -r * 0.7), _tc(INK), 3.5)
		_:
			for sx in [-1, 1]:
				var p5: Vector2 = ey + Vector2(sx * sp, 0)
				_ell(p5, r * 1.1, r * 1.2, Color.WHITE, true, 2.0)
				ci.draw_circle(p5 + Vector2(0, r * 0.1), r * 0.65, _tc(INK))
				ci.draw_circle(p5 + Vector2(-r * 0.2, -r * 0.2), r * 0.22, _tc(Color.WHITE))

func _mouth(fc: Vector2, rx: float, ry: float, style: String) -> void:
	var m := fc + Vector2(0, ry * 0.42)
	match style:
		"smile":
			ci.draw_arc(m + Vector2(0, -ry * 0.1), rx * 0.2, 0.2, PI - 0.2, 10, _tc(INK), 2.8)
		"fangs":
			ci.draw_line(m + Vector2(-rx * 0.32, 0), m + Vector2(rx * 0.32, 0), _tc(INK), 3.0)
			_tri(m + Vector2(-rx * 0.26, 0), m + Vector2(-rx * 0.12, 0), m + Vector2(-rx * 0.19, ry * 0.26), Color.WHITE, false)
			_tri(m + Vector2(rx * 0.12, 0), m + Vector2(rx * 0.26, 0), m + Vector2(rx * 0.19, ry * 0.26), Color.WHITE, false)
		"grin":
			_poly(PackedVector2Array([m + Vector2(-rx * 0.4, -ry * 0.05), m + Vector2(rx * 0.4, -ry * 0.05), m + Vector2(rx * 0.3, ry * 0.25), m + Vector2(-rx * 0.3, ry * 0.25)]), Color("2a1020"), true, 2.5)
			for i in 4:
				var x := -rx * 0.27 + i * rx * 0.18
				_tri(m + Vector2(x, -ry * 0.04), m + Vector2(x + rx * 0.14, -ry * 0.04), m + Vector2(x + rx * 0.07, ry * 0.1), Color.WHITE, false)
		"tongue":
			ci.draw_arc(m + Vector2(0, -ry * 0.1), rx * 0.22, 0.2, PI - 0.2, 10, _tc(INK), 2.8)
			_ell(m + Vector2(rx * 0.08, ry * 0.12), rx * 0.1, ry * 0.12, Color("ff8fa0"), false)
		"line":
			ci.draw_line(m + Vector2(-rx * 0.22, 0), m + Vector2(rx * 0.22, 0), _tc(INK), 3.0)

# 몸 뒤쪽 부위 (날개, 꼬리, 후드 …)
func _back(feat: Array, col: Color, accent: Color, c: Vector2, k: float, hd: Vector2, hr: Vector2) -> void:
	var flap := sin(t * 7.0 + c.x * 0.05) * 0.18
	for f in feat:
		match f:
			"wings_bat", "wings_fire", "wings_dragon":
				var wc: Color = col.darkened(0.2)
				if f == "wings_fire":
					wc = accent
				elif f == "wings_dragon":
					wc = accent.darkened(0.1)
				for sx in [-1, 1]:
					var root := c + Vector2(sx * k * 0.35, -k * 0.05)
					var span: float = k * (1.35 if f != "wings_bat" else 1.25)
					var up: float = -k * (0.95 + flap)
					var tip := root + Vector2(sx * span, up)
					var mid := root + Vector2(sx * span * 0.9, k * 0.05 + flap * k * 0.4)
					var low := root + Vector2(sx * span * 0.45, k * 0.45)
					_poly(PackedVector2Array([root, tip, mid]), wc)
					_poly(PackedVector2Array([root, mid, low]), wc.darkened(0.12))
			"tail":
				var base := c + Vector2(k * 0.55, k * 0.5)
				var pts := PackedVector2Array([base, base + Vector2(k * 0.45, k * 0.1), base + Vector2(k * 0.7, -k * 0.2 + sin(t * 4.0) * k * 0.1), base + Vector2(k * 0.85, -k * 0.5)])
				ci.draw_polyline(pts, _tc(INK), 9.0, true)
				ci.draw_polyline(pts, _tc(col.darkened(0.1)), 5.0, true)
				ci.draw_circle(pts[3], k * 0.1, _tc(accent))
			"tail_bushy":
				_ell(c + Vector2(k * 0.85, k * 0.2 + sin(t * 4.0) * k * 0.05), k * 0.4, k * 0.22, col.lightened(0.1))
			"hood":
				_ell(hd + Vector2(0, -hr.y * 0.1), hr.x * 1.25, hr.y * 1.25, col.darkened(0.45))
				_tri(hd + Vector2(-hr.x * 0.6, -hr.y * 0.9), hd + Vector2(0, -hr.y * 1.7), hd + Vector2(hr.x * 0.6, -hr.y * 0.9), col.darkened(0.45))
			"cape":
				_poly(PackedVector2Array([c + Vector2(-k * 0.6, -k * 0.2), c + Vector2(k * 0.6, -k * 0.2), c + Vector2(k * 1.0, k * 0.85), c + Vector2(-k * 1.0, k * 0.85)]), accent.darkened(0.3))

# 몸 앞쪽 부위 (뿔, 귀, 불꽃 …)
func _front(feat: Array, col: Color, accent: Color, c: Vector2, k: float, hd: Vector2, hr: Vector2) -> void:
	for f in feat:
		match f:
			"belly":
				_ell(c + Vector2(0, k * 0.28), k * 0.5, k * 0.4, col.lightened(0.28), false)
			"horns":
				for sx in [-1, 1]:
					_tri(hd + Vector2(sx * hr.x * 0.25, -hr.y * 0.85), hd + Vector2(sx * hr.x * 0.72, -hr.y * 0.7), hd + Vector2(sx * hr.x * 0.82, -hr.y * 1.5), BONE)
			"horns_big":
				for sx in [-1, 1]:
					_tri(hd + Vector2(sx * hr.x * 0.2, -hr.y * 0.8), hd + Vector2(sx * hr.x * 0.7, -hr.y * 0.55), hd + Vector2(sx * hr.x * 1.1, -hr.y * 1.75), BONE)
			"ears_pointed":
				for sx in [-1, 1]:
					_tri(hd + Vector2(sx * hr.x * 0.3, -hr.y * 0.8), hd + Vector2(sx * hr.x * 0.85, -hr.y * 0.35), hd + Vector2(sx * hr.x * 0.7, -hr.y * 1.45), col.darkened(0.1))
					_tri(hd + Vector2(sx * hr.x * 0.4, -hr.y * 0.78), hd + Vector2(sx * hr.x * 0.72, -hr.y * 0.5), hd + Vector2(sx * hr.x * 0.66, -hr.y * 1.15), Color("ffb3c0"), false)
			"ears_round":
				for sx in [-1, 1]:
					_ell(hd + Vector2(sx * hr.x * 0.7, -hr.y * 0.75), hr.x * 0.3, hr.x * 0.3, col.darkened(0.08))
			"flame_hair":
				for i in 3:
					var x := (i - 1) * hr.x * 0.5
					var h: float = hr.y * (0.75 + 0.15 * sin(t * 6.0 + i * 1.7)) * (1.15 if i == 1 else 0.8)
					_tri(hd + Vector2(x - hr.x * 0.3, -hr.y * 0.7), hd + Vector2(x + hr.x * 0.3, -hr.y * 0.7), hd + Vector2(x + sin(t * 5.0 + i) * hr.x * 0.15, -hr.y * 0.7 - h), accent.lightened(0.1 * i))
			"icicles":
				for i in 3:
					var x2 := (i - 1) * hr.x * 0.45
					var h2: float = hr.y * (0.85 if i == 1 else 0.6)
					_tri(hd + Vector2(x2 - hr.x * 0.18, -hr.y * 0.8), hd + Vector2(x2 + hr.x * 0.18, -hr.y * 0.8), hd + Vector2(x2, -hr.y * 0.8 - h2), Color("dff6ff"))
			"crown":
				var cy := hd.y - hr.y * 0.95
				_poly(PackedVector2Array([Vector2(hd.x - hr.x * 0.45, cy + hr.y * 0.25), Vector2(hd.x - hr.x * 0.5, cy - hr.y * 0.25), Vector2(hd.x - hr.x * 0.22, cy), Vector2(hd.x, cy - hr.y * 0.4), Vector2(hd.x + hr.x * 0.22, cy), Vector2(hd.x + hr.x * 0.5, cy - hr.y * 0.25), Vector2(hd.x + hr.x * 0.45, cy + hr.y * 0.25)]), Color("ffcf4a"))
				ci.draw_circle(Vector2(hd.x, cy + hr.y * 0.05), hr.x * 0.07, _tc(Color("e5484d")))
			"halo":
				ci.draw_arc(hd + Vector2(0, -hr.y * 1.35), hr.x * 0.42, 0, TAU, 20, _tc(Color("fff3a0")), 4.0)
			"spikes":
				for i in 3:
					var x3 := (i - 1) * k * 0.45
					_tri(c + Vector2(x3 - k * 0.15, -k * 0.62 + absf(x3) * 0.25), c + Vector2(x3 + k * 0.15, -k * 0.62 + absf(x3) * 0.25), c + Vector2(x3, -k * 0.98 + absf(x3) * 0.25), accent.darkened(0.15))
			"cracks":
				var cc := accent.lightened(0.2)
				ci.draw_polyline(PackedVector2Array([c + Vector2(-k * 0.5, -k * 0.2), c + Vector2(-k * 0.3, k * 0.05), c + Vector2(-k * 0.45, k * 0.3), c + Vector2(-k * 0.2, k * 0.5)]), _tc(cc), 3.0, true)
				ci.draw_polyline(PackedVector2Array([c + Vector2(k * 0.55, -k * 0.05), c + Vector2(k * 0.3, k * 0.15), c + Vector2(k * 0.45, k * 0.4)]), _tc(cc), 3.0, true)
			"moss":
				for p in [Vector2(-0.45, -0.45), Vector2(0.4, -0.5), Vector2(0.5, 0.2), Vector2(-0.5, 0.3)]:
					_ell(c + p * k, k * 0.22, k * 0.14, accent, false)
			"scars":
				ci.draw_line(c + Vector2(-k * 0.5, -k * 0.1), c + Vector2(-k * 0.2, k * 0.2), _tc(INK), 2.5)
				ci.draw_line(c + Vector2(-k * 0.42, k * 0.1), c + Vector2(-k * 0.22, -k * 0.1), _tc(INK), 2.5)
			"arms":
				for sx in [-1, 1]:
					_ell(c + Vector2(sx * k * 0.95, k * 0.15), k * 0.2, k * 0.3, col.darkened(0.05))
			"scythe":
				var hx := c.x + k * 1.0
				ci.draw_line(Vector2(hx, c.y + k * 0.9), Vector2(hx, c.y - k * 0.95), _tc(Color("6b5a3a")), 5.0)
				ci.draw_arc(Vector2(hx - k * 0.32, c.y - k * 0.95), k * 0.32, -PI * 0.95, -PI * 0.05, 10, _tc(Color("dfe6ee")), 5.0)
			"gems":
				for p2 in [Vector2(-0.3, -0.5), Vector2(0.35, -0.25), Vector2(0.0, 0.1)]:
					_tri(c + p2 * k + Vector2(-k * 0.1, k * 0.1), c + p2 * k + Vector2(k * 0.1, k * 0.1), c + p2 * k + Vector2(0, -k * 0.14), accent.lightened(0.25))
			"tusks":
				for sx in [-1, 1]:
					_tri(hd + Vector2(sx * hr.x * 0.4, hr.y * 0.35), hd + Vector2(sx * hr.x * 0.58, hr.y * 0.3), hd + Vector2(sx * hr.x * 0.5, hr.y * 0.95), BONE)
			"snowcap":
				_ell(hd + Vector2(0, -hr.y * 0.75), hr.x * 0.75, hr.y * 0.3, Color("f2fbff"), false)

# 속성 분위기 입자 (불씨/눈송이/포자/영혼)
func _fx(kind: String, c: Vector2, k: float, accent: Color) -> void:
	for i in 4:
		var ph := fmod(t * 0.6 + i * 0.25, 1.0)
		var x := c.x + sin(i * 2.1 + t) * k * 0.9
		var y := c.y + k * 0.5 - ph * k * 1.8
		var a := 1.0 - ph
		match kind:
			"embers":
				ci.draw_circle(Vector2(x, y), k * 0.07, _tc(Color(1.0, 0.75, 0.3, a)))
			"snow":
				ci.draw_circle(Vector2(x, c.y - k * 0.9 + ph * k * 1.6), k * 0.06, _tc(Color(0.9, 0.97, 1, a)))
			"spores":
				ci.draw_circle(Vector2(x, y), k * 0.06, _tc(Color(0.7, 1.0, 0.5, a * 0.8)))
			"souls":
				ci.draw_circle(Vector2(x, y), k * 0.08, _tc(Color(accent.r, accent.g, accent.b, a * 0.7)))

# look 설정 하나로 몬스터를 그린다
func draw(target: CanvasItem, look: Dictionary, col: Color, c: Vector2, sz: float, rar: int, rcol: Color, is_ghost: bool, time: float) -> void:
	ci = target
	ghost = is_ghost
	t = time
	var k := sz * 0.44
	var accent: Color = Color(String(look.get("acc", "")), 1.0) if look.has("acc") else col.lightened(0.3)
	var ecol: Color = Color(String(look.get("ecol", "ffffff")), 1.0)
	var feat: Array = look.get("feat", [])
	var body: String = look.get("body", "round")
	var bob := sin(t * 3.0 + c.x * 0.05) * k * 0.05
	c += Vector2(0, bob)
	# 바닥 그림자
	var sh := PackedVector2Array()
	for i in 20:
		var a := TAU * i / 20.0
		sh.append(c + Vector2(0, k * 0.95) + Vector2(cos(a) * k * 0.85, sin(a) * k * 0.85 * 0.28))
	ci.draw_colored_polygon(sh, Color(0, 0, 0, 0.28))
	# 등급 기운 (에픽 이상)
	if rar >= 3 and not ghost:
		var pulse := 0.5 + 0.5 * sin(t * 2.5)
		ci.draw_circle(c, k * (1.25 + 0.05 * pulse), Color(rcol.r, rcol.g, rcol.b, 0.10 + 0.05 * pulse))
		if rar >= 5:
			ci.draw_arc(c, k * 1.3, t, t + TAU * 0.7, 24, Color(rcol.r, rcol.g, rcol.b, 0.5), 2.5)
	# 몸 형태 → 머리(얼굴) 위치/크기
	var hd := c
	var hr := Vector2(k * 0.9, k * 0.85)
	match body:
		"blob":
			hd = c + Vector2(0, k * 0.15)
			hr = Vector2(k * 0.98, k * 0.78)
		"tall":
			hd = c + Vector2(0, -k * 0.1)
			hr = Vector2(k * 0.7, k * 0.95)
		"box":
			hd = c
			hr = Vector2(k * 0.85, k * 0.8)
		"beast":
			hd = c + Vector2(0, -k * 0.38)
			hr = Vector2(k * 0.62, k * 0.52)
		"dragon":
			hd = c + Vector2(0, -k * 0.42)
			hr = Vector2(k * 0.55, k * 0.46)
		"ghost":
			hd = c + Vector2(0, -k * 0.2)
			hr = Vector2(k * 0.72, k * 0.7)
		"tiny":
			hd = c
			hr = Vector2(k * 0.62, k * 0.6)
	_back(feat, col, accent, c, k, hd, hr)
	match body:
		"blob":
			_ell(c + Vector2(0, k * 0.5), k * 0.98, k * 0.28, col.darkened(0.35))
			_shaded(hd, hr.x, hr.y, col)
		"box":
			_rrect(c, hr.x, hr.y, k * 0.22, col.darkened(0.3))
			_rrect(c + Vector2(-k * 0.03, -k * 0.04), hr.x * 0.9, hr.y * 0.9, k * 0.2, col, false)
			ci.draw_rect(Rect2(c + Vector2(-hr.x * 0.8, -hr.y * 0.78), Vector2(hr.x * 0.5, hr.y * 0.14)), _tc(Color(1, 1, 1, 0.25)))
		"beast":
			_shaded(c + Vector2(0, k * 0.32), k * 0.85, k * 0.58, col)
			for sx in [-1, 1]:
				_ell(c + Vector2(sx * k * 0.5, k * 0.85), k * 0.2, k * 0.14, col.darkened(0.15))
			_shaded(hd, hr.x, hr.y, col)
		"dragon":
			_shaded(c + Vector2(0, k * 0.3), k * 0.72, k * 0.62, col)
			_ell(c + Vector2(0, k * 0.4), k * 0.4, k * 0.4, col.lightened(0.25), false)
			_shaded(hd, hr.x, hr.y, col)
			_ell(hd + Vector2(0, hr.y * 0.35), hr.x * 0.6, hr.y * 0.4, col.lightened(0.12), false)
		"ghost":
			_ell(c + Vector2(0, k * 0.2), k * 0.74, k * 0.78, col.darkened(0.28))
			for i in 3:
				_ell(c + Vector2((i - 1) * k * 0.5, k * 0.85 + sin(t * 4.0 + i) * k * 0.05), k * 0.26, k * 0.22, col.darkened(0.28))
			_ell(c + Vector2(-k * 0.02, k * 0.16), k * 0.66, k * 0.72, col, false)
			for i in 3:
				_ell(c + Vector2((i - 1) * k * 0.5, k * 0.82 + sin(t * 4.0 + i) * k * 0.05), k * 0.2, k * 0.17, col, false)
			_shaded(hd, hr.x, hr.y, col)
		"tall":
			_shaded(c + Vector2(0, k * 0.05), k * 0.72, k * 0.96, col)
			hd = c + Vector2(0, -k * 0.1)
		"tiny":
			_shaded(c, hr.x, hr.y, col)
		"chest":
			hd = c + Vector2(0, -k * 0.25)
			hr = Vector2(k * 0.8, k * 0.5)
			_rrect(c + Vector2(0, k * 0.4), k * 0.9, k * 0.42, k * 0.15, col.darkened(0.25))
			_rrect(c + Vector2(0, k * 0.4), k * 0.84, k * 0.36, k * 0.12, col, false)
			_rrect(c + Vector2(0, -k * 0.35), k * 0.9, k * 0.4, k * 0.2, col.darkened(0.1))
			ci.draw_rect(Rect2(c + Vector2(-k * 0.9, -k * 0.02), Vector2(k * 1.8, k * 0.1)), _tc(Color("3a1a14")))
			for i in 5:
				var x := -k * 0.7 + i * k * 0.35
				_tri(c + Vector2(x, -k * 0.02), c + Vector2(x + k * 0.3, -k * 0.02), c + Vector2(x + k * 0.15, k * 0.22), Color.WHITE, false)
			_ell(c + Vector2(0, k * 0.55), k * 0.3, k * 0.14, Color("ff8fa0"), false)
			ci.draw_circle(c + Vector2(0, -k * 0.72), k * 0.1, _tc(Color("ffcf4a")))
		_:
			_shaded(hd, hr.x, hr.y, col)
	_front(feat, col, accent, c, k, hd, hr)
	# 얼굴
	var fc := hd + Vector2(0, -hr.y * 0.1)
	if body == "chest":
		fc = c + Vector2(0, -k * 0.35)
	_eyes(fc, hr.x, hr.y, String(look.get("eyes", "cute")), ecol)
	_mouth(fc, hr.x, hr.y, String(look.get("mouth", "smile")))
	if look.has("fx"):
		_fx(String(look["fx"]), c, k, accent)
	if ghost:
		ci.draw_arc(c, k * 1.15, 0, TAU, 28, Color(0.75, 0.95, 1, 0.55), 2.0)
