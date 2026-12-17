extends Node
# 효과음/BGM 재생. 웹에서는 첫 터치 이후에 소리가 난다.

var players: Array = []
var idx := 0
var cache := {}
var sound_on := true
var music_on := true
var bgm: AudioStreamPlayer
var bgm_name := ""
var last_play := {}

func _init() -> void:
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		players.append(p)
	bgm = AudioStreamPlayer.new()
	bgm.volume_db = -9.0
	add_child(bgm)
	bgm.finished.connect(func(): if music_on and bgm_name != "": bgm.play())

func _stream(name: String) -> AudioStream:
	if not cache.has(name):
		var path := "res://assets/audio/%s.wav" % name
		cache[name] = load(path) if ResourceLoader.exists(path) else null
	return cache[name]

# min_gap: 같은 소리를 너무 자주 재생하지 않도록 하는 최소 간격(초)
func play(name: String, vol_db: float = 0.0, min_gap: float = 0.0) -> void:
	if not sound_on:
		return
	var now := Time.get_ticks_msec() / 1000.0
	if min_gap > 0.0 and now - float(last_play.get(name, -10.0)) < min_gap:
		return
	last_play[name] = now
	var s := _stream(name)
	if s == null:
		return
	var p: AudioStreamPlayer = players[idx]
	idx = (idx + 1) % players.size()
	p.stream = s
	p.volume_db = vol_db
	p.play()

func play_bgm(name: String) -> void:
	if name == bgm_name:
		return
	bgm_name = name
	if not music_on:
		bgm.stop()
		return
	bgm.stream = _stream(name)
	bgm.play()

func apply_settings(sound: bool, music: bool) -> void:
	sound_on = sound
	music_on = music
	if not music_on:
		bgm.stop()
	elif bgm_name != "" and not bgm.playing:
		bgm.stream = _stream(bgm_name)
		bgm.play()
