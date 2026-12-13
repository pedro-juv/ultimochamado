extends Node
## Áudio do jogo: efeitos sintetizados na inicialização e trilhas geradas em segundo plano.

const POOL := 12
const TRACKS := {
	"stage": {"bpm": 104.0, "roots": [45, 41, 43, 40], "seed": 7, "intense": false},
	"boss": {"bpm": 132.0, "roots": [45, 45, 48, 47, 45, 45, 41, 40], "seed": 13, "intense": true},
}

var sounds: Dictionary = {}
var tracks: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _music: AudioStreamPlayer
var _want := ""
var _tasks: Dictionary = {}     # track id -> task id
var _results: Dictionary = {}
var _mutex := Mutex.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in POOL:
		var p := AudioStreamPlayer.new()
		p.volume_db = -3.0
		add_child(p)
		_players.append(p)
	_music = AudioStreamPlayer.new()
	_music.volume_db = -8.0
	add_child(_music)
	apply_volume()
	_build_sounds()


func play(id: String, pitch_var: float = 0.06, volume_db: float = 0.0) -> void:
	var stream: AudioStream = sounds.get(id)
	if stream == null or Game.sfx_volume <= 0:
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = stream
	p.volume_db = -3.0 + volume_db + linear_to_db(Game.sfx_volume / 10.0)
	p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
	p.play()


## Aplica o volume da música escolhido no menu (os efeitos leem o volume a cada som).
func apply_volume() -> void:
	_music.volume_db = -8.0 + linear_to_db(Game.music_volume / 10.0) if Game.music_volume > 0 else -80.0


func music(id: String) -> void:
	_want = id
	if id == "":
		_music.stop()
		return
	if tracks.has(id):
		if _music.stream != tracks[id] or not _music.playing:
			_music.stream = tracks[id]
			_music.play()
	else:
		request_track(id)


func request_track(id: String) -> void:
	if tracks.has(id) or _tasks.has(id) or not TRACKS.has(id):
		return
	if DisplayServer.get_name() == "headless":
		return
	_tasks[id] = WorkerThreadPool.add_task(_generate.bind(id), false, "musica " + id)


func _generate(id: String) -> void:
	var d: Dictionary = TRACKS[id]
	var stream := Synth.track(float(d["bpm"]), d["roots"], int(d["seed"]), bool(d["intense"]))
	_mutex.lock()
	_results[id] = stream
	_mutex.unlock()


func _process(_delta: float) -> void:
	for id: String in _tasks.keys():
		var task: int = _tasks[id]
		if WorkerThreadPool.is_task_completed(task):
			WorkerThreadPool.wait_for_task_completion(task)
			_tasks.erase(id)
			_mutex.lock()
			tracks[id] = _results.get(id)
			_mutex.unlock()
			if _want == id:
				music(id)


func _exit_tree() -> void:
	for id: String in _tasks.keys():
		WorkerThreadPool.wait_for_task_completion(_tasks[id])
	_tasks.clear()


# ------------------------------------------------------------------ efeitos

func _add(id: String, s: Synth) -> void:
	s.soft_clip(1.2)
	sounds[id] = s.to_wav()


func _build_sounds() -> void:
	var s: Synth
	# golpes do notebook: cada um tem o seu som
	s = Synth.new(0.16, 1)
	s.noise(0.0, 0.15, 0.55, 1400.0, 5200.0, 1.6, false, 0.02)
	_add("swing1", s)
	s = Synth.new(0.2, 2)
	s.noise(0.0, 0.13, 0.5, 2400.0, 7000.0, 1.5, false, 0.015)
	s.tone(0.05, 0.015, 1900.0, 1700.0, "square", 0.25)   # tampa abrindo
	s.tone(0.13, 0.02, 1500.0, 1200.0, "square", 0.35)    # e fechando: "clac!"
	s.noise(0.13, 0.03, 0.4, 6000.0, 6000.0, 2.0, true)
	_add("swing2", s)
	s = Synth.new(0.3, 3)
	s.noise(0.0, 0.26, 0.65, 500.0, 2600.0, 1.2, false, 0.05)
	s.tone(0.0, 0.25, 140.0, 60.0, "saw", 0.12, 0.04)
	_add("swing3", s)
	s = Synth.new(0.3, 4)
	s.noise(0.0, 0.28, 0.5, 1200.0, 4200.0, 1.0, false, 0.03)
	_add("swing_air", s)
	s = Synth.new(0.16, 5)
	s.tone(0.0, 0.13, 170.0, 45.0, "sine", 0.85, 0.001, 2.0)
	s.noise(0.0, 0.05, 0.55, 4500.0, 1500.0, 2.0)
	_add("hit", s)
	s = Synth.new(0.32, 6)
	s.tone(0.0, 0.28, 130.0, 32.0, "sine", 0.95, 0.001, 1.6)
	s.noise(0.0, 0.16, 0.75, 2600.0, 300.0, 1.4)
	s.tone(0.0, 0.1, 90.0, 60.0, "square", 0.2)
	_add("hit_heavy", s)
	s = Synth.new(0.3, 7)
	for i in 7:
		s.noise(i * 0.034, 0.014, 0.45, 7000.0, 7000.0, 2.0, true)
		s.tone(i * 0.034, 0.012, 2000.0 + i * 140.0, 1900.0, "square", 0.12)
	_add("keys", s)
	s = Synth.new(0.4, 8)
	s.tone(0.0, 0.36, 1760.0, 1740.0, "sine", 0.45, 0.001, 3.0)
	s.tone(0.0, 0.26, 2640.0, 2600.0, "sine", 0.25, 0.001, 3.0)
	s.noise(0.0, 0.02, 0.35, 8000.0, 8000.0, 1.0, true)
	_add("deflect", s)
	s = Synth.new(0.1, 9)
	s.noise(0.0, 0.08, 0.35, 7000.0, 5000.0, 1.2, true)
	_add("paper", s)
	s = Synth.new(0.2, 10)
	s.tone(0.0, 0.06, 1400.0, 1400.0, "square", 0.22, 0.002, 0.3)
	s.tone(0.09, 0.06, 1400.0, 1400.0, "square", 0.22, 0.002, 0.3)
	_add("printer_beep", s)
	s = Synth.new(0.45, 11)
	s.noise(0.0, 0.4, 0.7, 3200.0, 250.0, 1.2)
	s.tone(0.0, 0.32, 900.0, 90.0, "square", 0.22)
	_add("printer_die", s)
	s = Synth.new(0.1, 12)
	s.tone(0.0, 0.08, 260.0, 540.0, "square", 0.16, 0.002, 1.0, 0.25)
	_add("jump", s)
	s = Synth.new(0.08, 13)
	s.tone(0.0, 0.06, 120.0, 60.0, "sine", 0.45, 0.001, 2.0)
	s.noise(0.0, 0.03, 0.25, 900.0, 400.0, 2.0)
	_add("land", s)
	s = Synth.new(0.2, 14)
	s.noise(0.0, 0.17, 0.5, 800.0, 6500.0, 1.0, false, 0.01)
	s.tone(0.0, 0.1, 300.0, 900.0, "sine", 0.1)
	_add("dash", s)
	s = Synth.new(0.25, 15)
	s.tone(0.0, 0.22, 520.0, 120.0, "square", 0.28)
	s.noise(0.0, 0.1, 0.45, 3000.0, 800.0, 1.5)
	_add("hurt", s)
	s = Synth.new(0.7, 16)
	s.tone(0.0, 0.65, 110.0, 108.0, "square", 0.16, 0.002, 0.3)
	s.tone(0.0, 0.65, 55.0, 55.0, "square", 0.16, 0.002, 0.3)
	s.noise(0.0, 0.65, 0.12, 500.0, 500.0, 0.3)
	_add("bsod", s)
	s = Synth.new(0.8, 17)
	s.tone(0.0, 0.75, 70.0, 64.0, "square", 0.2, 0.01, 0.5, 0.3, 0.02)
	s.noise(0.0, 0.75, 0.3, 380.0, 300.0, 0.6)
	_add("door", s)
	s = Synth.new(0.03, 18)
	s.tone(0.0, 0.012, 2100.0, 2100.0, "square", 0.14)
	_add("tick", s)
	s = Synth.new(0.4, 19)
	for i in 4:
		var n: float = [72.0, 76.0, 79.0, 84.0][i]
		s.tone(i * 0.07, 0.16, Synth.midi(n), Synth.midi(n), "tri", 0.32, 0.002, 1.5)
	_add("mission", s)
	s = Synth.new(0.35, 20)
	s.tone(0.0, 0.12, Synth.midi(81), Synth.midi(81), "sine", 0.3)
	s.tone(0.12, 0.2, Synth.midi(86), Synth.midi(86), "sine", 0.3)
	_add("checkpoint", s)
	s = Synth.new(0.9, 21)
	s.tone(0.0, 0.85, 95.0, 52.0, "saw", 0.32, 0.03, 0.8, 0.5, 0.05)
	s.noise(0.0, 0.85, 0.35, 700.0, 300.0, 0.8, false, 0.05)
	_add("roar", s)
	s = Synth.new(0.75, 22)
	s.tone(0.0, 0.72, 70.0, 420.0, "saw", 0.22, 0.02, 0.3)
	s.noise(0.0, 0.72, 0.15, 400.0, 2400.0, 0.3)
	_add("charge", s)
	s = Synth.new(0.5, 23)
	s.noise(0.0, 0.45, 0.85, 2600.0, 180.0, 1.0)
	s.tone(0.0, 0.32, 75.0, 30.0, "sine", 0.7, 0.001, 1.5)
	_add("crash", s)
	s = Synth.new(0.1, 24)
	s.tone(0.0, 0.08, 950.0, 240.0, "sine", 0.32)
	_add("ink", s)
	s = Synth.new(0.9, 25)
	s.noise(0.0, 0.85, 0.95, 3200.0, 90.0, 0.9)
	s.tone(0.0, 0.7, 62.0, 24.0, "sine", 0.85, 0.001, 1.2)
	_add("explode", s)
	s = Synth.new(0.04, 26)
	s.tone(0.0, 0.025, 1000.0, 900.0, "square", 0.15)
	_add("ui", s)
	s = Synth.new(0.5, 27)
	s.tone(0.0, 0.05, 1200.0, 1200.0, "square", 0.18)
	s.tone(0.08, 0.05, 900.0, 900.0, "square", 0.18)
	s.tone(0.16, 0.25, 600.0, 580.0, "square", 0.18, 0.002, 0.8)
	_add("locked", s)
