extends RefCounted
# 배경음악: 코드로 합성한 짧은 반복곡 2개 (차분한 곡 / 전투 곡). 끊김을 막으려고 여러 프레임에 나눠 만든다.

const RATE := 11025
const TRACKS := {
	# bpm, 코드 진행(루트 반음 수, 장/단), 곡 느낌
	"calm": {"bpm": 84, "chords": [[9, "m"], [5, "M"], [0, "M"], [7, "M"]], "arp": 2, "lead": "tri", "drums": false},
	"battle": {"bpm": 132, "chords": [[9, "m"], [9, "m"], [5, "M"], [7, "M"]], "arp": 4, "lead": "square", "drums": true},
}

var enabled := true
var ready := {}
var _streams := {}
var _jobs: Array = []        # 만드는 중인 곡
var _player: AudioStreamPlayer
var _cur := ""

func attach(host: Node) -> void:
	_player = AudioStreamPlayer.new()
	_player.volume_db = -16.0
	host.add_child(_player)
	for name in TRACKS:
		_jobs.append(_start_job(name))

func _freq(semi_from_c4: float) -> float:
	return 261.63 * pow(2.0, semi_from_c4 / 12.0)

func _start_job(name: String) -> Dictionary:
	var t: Dictionary = TRACKS[name]
	var beat := 60.0 / float(t["bpm"])
	var bar := beat * 4.0
	var total := int(bar * 4.0 * RATE)
	var notes: Array = []
	for ci in 4:
		var root: int = t["chords"][ci][0]
		var minor: bool = t["chords"][ci][1] == "m"
		var third := 3 if minor else 4
		var t0 := ci * bar
		var chord := [root, root + third, root + 7]
		# 베이스
		for b in 4:
			notes.append({"t": t0 + b * beat, "d": beat * 0.9, "f": _freq(root - 24), "w": "tri", "v": 0.34})
		# 패드
		for n in chord:
			notes.append({"t": t0, "d": bar * 0.98, "f": _freq(n - 12), "w": "sine", "v": 0.10})
		# 아르페지오
		var steps: int = 4 * int(t["arp"])
		var sl := bar / float(steps)
		for s in steps:
			var n: int = chord[s % 3] + (12 if (s / 3) % 2 == 1 else 0)
			notes.append({"t": t0 + s * sl, "d": sl * 1.6, "f": _freq(n), "w": t["lead"], "v": 0.12 if t["lead"] == "square" else 0.16})
		if t["drums"]:
			for b in 8:
				notes.append({"t": t0 + b * beat * 0.5, "d": 0.05, "f": 0.0, "w": "noise", "v": 0.07})
			for b in 4:
				notes.append({"t": t0 + b * beat, "d": 0.16, "f": 90.0, "w": "kick", "v": 0.5})
	var buf := PackedFloat32Array()
	buf.resize(total)
	return {"name": name, "notes": notes, "i": 0, "buf": buf, "total": total, "pcm": PackedByteArray(), "pos": 0, "phase": "notes"}

# 프레임마다 조금씩 만든다. 다 만들면 true.
func work() -> bool:
	if _jobs.is_empty():
		return true
	var j: Dictionary = _jobs[0]
	var budget := 2600     # 프레임당 샘플 수
	if j["phase"] == "notes":
		while j["i"] < j["notes"].size() and budget > 0:
			var n: Dictionary = j["notes"][j["i"]]
			budget -= _render(n, j["buf"], j["total"])
			j["i"] += 1
		if j["i"] >= j["notes"].size():
			j["phase"] = "pcm"
			j["pcm"].resize(j["total"] * 2)
	else:
		var end := mini(j["total"], j["pos"] + 14000)
		var buf: PackedFloat32Array = j["buf"]
		var pcm: PackedByteArray = j["pcm"]
		for i in range(j["pos"], end):
			pcm.encode_s16(i * 2, int(clampf(buf[i], -1.0, 1.0) * 26000.0))
		j["pcm"] = pcm
		j["pos"] = end
		if end >= j["total"]:
			var st := AudioStreamWAV.new()
			st.format = AudioStreamWAV.FORMAT_16_BITS
			st.mix_rate = RATE
			st.data = pcm
			st.loop_mode = AudioStreamWAV.LOOP_FORWARD
			st.loop_begin = 0
			st.loop_end = j["total"]
			_streams[j["name"]] = st
			ready[j["name"]] = true
			_jobs.pop_front()
	return _jobs.is_empty()

func _render(n: Dictionary, buf: PackedFloat32Array, total: int) -> int:
	var start := int(float(n["t"]) * RATE)
	var len := int(float(n["d"]) * RATE)
	var f: float = n["f"]
	var v: float = n["v"]
	var w: String = n["w"]
	var ph := 0.0
	var seed_ := 12345 + start
	for i in len:
		var k := float(i) / float(len)
		var env := minf(1.0, float(i) / 80.0) * pow(1.0 - k, 1.4 if w != "sine" else 0.6)
		var s := 0.0
		match w:
			"sine":
				ph += f / RATE
				s = sin(ph * TAU)
			"tri":
				ph += f / RATE
				s = absf(fmod(ph, 1.0) * 4.0 - 2.0) - 1.0
			"square":
				ph += f / RATE
				s = 1.0 if fmod(ph, 1.0) < 0.5 else -1.0
			"kick":
				ph += (f * (1.0 - k * 0.7)) / RATE
				s = sin(ph * TAU)
				env = pow(1.0 - k, 2.0)
			"noise":
				seed_ = (seed_ * 1103515245 + 12345) & 0x7fffffff
				s = float(seed_ % 2000) / 1000.0 - 1.0
				env = pow(1.0 - k, 3.0)
		buf[(start + i) % total] += s * env * v
	return len

func play(name: String) -> void:
	if _player == null:
		return
	if not enabled or not ready.get(name, false):
		if _player.playing and not enabled:
			_player.stop()
			_cur = ""
		return
	if _cur != name or not _player.playing:
		_cur = name
		_player.stream = _streams[name]
		_player.play()
