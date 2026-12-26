extends Node
## Loops for the sea and weather, plus one-shot effects.

const LOOPS := ["sea", "wind", "rain", "music"]
const SHOTS := ["thunder", "dock", "wreck", "horn", "raid", "lit", "click", "red", "win", "lose"]
var _loops := {}
var _streams := {}
var _pool: Array[AudioStreamPlayer] = []
var _target := {"sea": 0.5, "wind": 0.15, "rain": 0.0, "music": 0.8}
var _now := {"sea": 0.0, "wind": 0.0, "rain": 0.0, "music": 0.0}
var _last := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n in LOOPS:
		var st: AudioStreamWAV = load("res://audio/%s.wav" % n)
		st.loop_mode = AudioStreamWAV.LOOP_FORWARD
		st.loop_begin = 0
		st.loop_end = int(st.get_length() * st.mix_rate)
		var p := AudioStreamPlayer.new()
		p.stream = st
		p.volume_db = -80.0
		add_child(p)
		p.play()
		_loops[n] = p
	for n in SHOTS: _streams[n] = load("res://audio/%s.wav" % n)
	for i in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)

func weather(storm: float, rain: float) -> void:
	_target.sea = 0.45 + 0.4 * storm
	_target.wind = 0.12 + 0.6 * storm
	_target.rain = rain * 0.7

func music(level: float) -> void: _target.music = level

func play(n: String, volume := 1.0, pitch := 1.0) -> void:
	var t := Time.get_ticks_msec()
	if t - int(_last.get(n, -1000)) < 60: return
	_last[n] = t
	for p in _pool:
		if not p.playing:
			p.stream = _streams[n]
			p.volume_db = linear_to_db(maxf(0.0001, volume * float(Save.data.sfx)))
			p.pitch_scale = pitch
			p.play()
			return

func _process(dt: float) -> void:
	for n in LOOPS:
		_now[n] = move_toward(_now[n], _target[n], dt * 0.4)
		var g: float = Save.data.music if n == "music" else Save.data.sfx
		_loops[n].volume_db = linear_to_db(maxf(0.0001, _now[n] * g))
