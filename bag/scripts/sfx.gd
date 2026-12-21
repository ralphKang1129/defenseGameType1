extends RefCounted
# 효과음: 오디오 파일 없이 코드로 합성한다 (웹에서도 파일 로딩 없음).
# 레시피 = 소리 조각 목록. f0→f1 주파수, d 길이(초), w 파형(sine/square/saw/tri/noise), n 소음 섞기, v 음량, tr 떨림(Hz)

const RATE := 22050
const RECIPES := {
	"click": [{"f0": 880, "f1": 1200, "d": 0.05, "w": "sine", "v": 0.35}],
	"hit": [{"f0": 220, "f1": 80, "d": 0.09, "w": "sine", "n": 0.55, "v": 0.5}],
	"hit_big": [{"f0": 320, "f1": 90, "d": 0.16, "w": "square", "n": 0.5, "v": 0.5}],
	"hurt": [{"f0": 180, "f1": 90, "d": 0.1, "w": "saw", "n": 0.4, "v": 0.45}],
	"guard_hit": [{"f0": 900, "f1": 600, "d": 0.08, "w": "tri", "n": 0.2, "v": 0.4}],
	"die": [{"f0": 420, "f1": 70, "d": 0.35, "w": "tri", "v": 0.5}],
	"mdie": [{"f0": 300, "f1": 55, "d": 0.3, "w": "saw", "n": 0.2, "v": 0.45}],
	"warn": [{"f0": 780, "f1": 780, "d": 0.12, "w": "square", "v": 0.3}, {"f0": 980, "f1": 980, "d": 0.12, "w": "square", "v": 0.3}],
	"boom": [{"f0": 110, "f1": 35, "d": 0.55, "w": "sine", "n": 0.7, "v": 0.65}],
	"stagger": [{"f0": 1300, "f1": 1900, "d": 0.12, "w": "sine", "n": 0.1, "v": 0.45}],
	"cancel": [{"f0": 1000, "f1": 1400, "d": 0.08, "w": "sine", "v": 0.45}, {"f0": 1500, "f1": 2200, "d": 0.18, "w": "sine", "v": 0.45}],
	"guard": [{"f0": 500, "f1": 900, "d": 0.16, "w": "tri", "v": 0.45}],
	"roar": [{"f0": 130, "f1": 55, "d": 0.6, "w": "saw", "n": 0.3, "v": 0.55, "tr": 28}],
	"trap": [{"f0": 320, "f1": 140, "d": 0.16, "w": "saw", "n": 0.5, "v": 0.45}],
	"alarm": [{"f0": 520, "f1": 420, "d": 0.5, "w": "square", "v": 0.35, "tr": 9}],
	"coin": [{"f0": 1570, "f1": 1570, "d": 0.06, "w": "sine", "v": 0.4}, {"f0": 2090, "f1": 2090, "d": 0.16, "w": "sine", "v": 0.4}],
	"horn": [{"f0": 196, "f1": 262, "d": 0.45, "w": "saw", "v": 0.4, "tr": 6}],
	"win": [{"f0": 523, "f1": 523, "d": 0.12, "w": "square", "v": 0.35}, {"f0": 659, "f1": 659, "d": 0.12, "w": "square", "v": 0.35}, {"f0": 784, "f1": 784, "d": 0.12, "w": "square", "v": 0.35}, {"f0": 1046, "f1": 1046, "d": 0.4, "w": "square", "v": 0.35}],
	"lose": [{"f0": 392, "f1": 392, "d": 0.2, "w": "tri", "v": 0.5}, {"f0": 330, "f1": 330, "d": 0.2, "w": "tri", "v": 0.5}, {"f0": 262, "f1": 262, "d": 0.2, "w": "tri", "v": 0.5}, {"f0": 196, "f1": 120, "d": 0.6, "w": "tri", "v": 0.5}],
	"heal": [{"f0": 880, "f1": 1320, "d": 0.22, "w": "sine", "v": 0.3}],
}
const POOL := 8

var enabled := true
var _cache := {}
var _players: Array = []
var _last := {}

func attach(host: Node) -> void:
	for i in POOL:
		var p := AudioStreamPlayer.new()
		p.volume_db = -6.0
		host.add_child(p)
		_players.append(p)

func _build(name: String) -> AudioStreamWAV:
	var data := PackedByteArray()
	for seg in RECIPES[name]:
		var n := int(float(seg["d"]) * RATE)
		var ph := 0.0
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		var buf := PackedByteArray()
		buf.resize(n * 2)
		for i in n:
			var k := float(i) / float(n)
			var f: float = lerpf(float(seg["f0"]), float(seg["f1"]), k)
			ph += f / RATE
			var w := 0.0
			match String(seg["w"]):
				"sine": w = sin(ph * TAU)
				"square": w = 1.0 if fmod(ph, 1.0) < 0.5 else -1.0
				"saw": w = fmod(ph, 1.0) * 2.0 - 1.0
				"tri": w = absf(fmod(ph, 1.0) * 4.0 - 2.0) - 1.0
			var nz: float = float(seg.get("n", 0.0))
			if nz > 0.0:
				w = w * (1.0 - nz) + (rng.randf() * 2.0 - 1.0) * nz
			var env := pow(1.0 - k, 1.6) * minf(1.0, float(i) / 60.0)
			var tr: float = float(seg.get("tr", 0.0))
			if tr > 0.0:
				env *= 0.6 + 0.4 * sin(float(i) / RATE * tr * TAU)
			var s := int(clampf(w * env * float(seg["v"]), -1.0, 1.0) * 32000.0)
			buf.encode_s16(i * 2, s)
		data.append_array(buf)
	var st := AudioStreamWAV.new()
	st.format = AudioStreamWAV.FORMAT_16_BITS
	st.mix_rate = RATE
	st.stereo = false
	st.data = data
	return st

func play(name: String, min_gap: float = 0.05) -> void:
	if not enabled or _players.is_empty() or not RECIPES.has(name):
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_last.get(name, -9.0)) < min_gap:
		return
	_last[name] = now
	if not _cache.has(name):
		_cache[name] = _build(name)
	for p in _players:
		if not p.playing:
			p.stream = _cache[name]
			p.play()
			return
	_players[0].stream = _cache[name]
	_players[0].play()
