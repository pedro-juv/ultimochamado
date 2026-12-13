extends Node
## Estado global da partida: controles, chamado (missão), estatísticas e "suco" de impacto
## (hit-stop, tremor de tela, aberração cromática e flash).

signal hp_changed(hp: int, max_hp: int)
signal mission_changed
signal combo_changed(count: int)
signal boss_bar(boss_name: String, hp: int, max_hp: int)
signal toast(text: String, color: Color)
signal banner(title: String, subtitle: String, color: Color)
signal player_died
signal run_finished

const PRINTERS_TOTAL := 4

var hero: Hero = null
var level: Node2D = null
var fx_parent: Node = null
var prompt := ""
var shake_amount := 0.0
var shake_time := 0.0
var aberration := 0.0
var flash := 0.0
var flash_color := Color.WHITE
var fx_enabled := true
var settings_path := "user://opcoes.cfg"   # os testes trocam por um arquivo próprio
# opções do menu (salvas em settings_path)
var music_volume := 8     # 0 a 10
var sfx_volume := 8       # 0 a 10
var screen_fx := true     # tremor, flash e aberração de tela
var running := false
var stats: Dictionary = {}
var phase_id := "fase1"     # fase em jogo (chave do placar)
var last_place := 0         # posição da última partida no placar (0 = não entrou)
var mission: Dictionary = {}
var _stop_until := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_input()
	load_settings()
	reset_run()
	get_window().size_changed.connect(_fit_screen)
	_fit_screen()


func reset_run() -> void:
	last_place = 0
	stats = {"time": 0.0, "hits": 0, "max_combo": 0, "deflects": 0, "deaths": 0, "kills": 0}
	mission = {"printers_down": 0, "server": false, "door": false, "boss": false}
	prompt = ""
	Engine.time_scale = 1.0
	_stop_until = 0


func _process(delta: float) -> void:
	if Input.is_action_just_pressed("fullscreen"):
		toggle_fullscreen()
	if _stop_until > 0 and Time.get_ticks_msec() >= _stop_until:
		Engine.time_scale = 1.0
		_stop_until = 0
	var real := delta / maxf(Engine.time_scale, 0.001)
	aberration = move_toward(aberration, 0.0, real * 14.0)
	flash = move_toward(flash, 0.0, real * 3.0)
	if running and not get_tree().paused:
		stats["time"] = float(stats["time"]) + delta


# ------------------------------------------------------------------ impacto

func hitstop(seconds: float) -> void:
	if not fx_enabled or seconds <= 0.0:
		return
	Engine.time_scale = 0.05
	_stop_until = maxi(_stop_until, Time.get_ticks_msec() + int(seconds * 1000.0))


func shake(amount: float, duration: float = 0.15) -> void:
	if not screen_fx:
		return
	shake_amount = maxf(shake_amount, amount)
	shake_time = maxf(shake_time, duration)


func pulse(amount: float) -> void:
	if not screen_fx:
		return
	aberration = maxf(aberration, amount)


func flash_screen(color: Color, amount: float) -> void:
	if not screen_fx:
		return
	flash_color = color
	flash = maxf(flash, amount)


# ------------------------------------------------------------------ chamado

func register_hit(combo: int) -> void:
	stats["hits"] = int(stats["hits"]) + 1
	stats["max_combo"] = maxi(int(stats["max_combo"]), combo)
	combo_changed.emit(combo)


func printer_down() -> void:
	mission["printers_down"] = int(mission["printers_down"]) + 1
	stats["kills"] = int(stats["kills"]) + 1
	mission_changed.emit()
	if int(mission["printers_down"]) == PRINTERS_TOTAL:
		toast.emit("TODAS AS IMPRESSORAS DESLIGADAS", Pal.NEON_G)
		Sfx.play("mission")
	_check_door()


func server_done() -> void:
	mission["server"] = true
	mission_changed.emit()
	toast.emit("SERVIDOR DE IMPRESSÃO REINICIADO", Pal.NEON_G)
	Sfx.play("mission")
	_check_door()


func door_ready() -> bool:
	return int(mission["printers_down"]) >= PRINTERS_TOTAL and bool(mission["server"])


func _check_door() -> void:
	if door_ready() and not bool(mission["door"]):
		mission["door"] = true
		mission_changed.emit()


func boss_done() -> void:
	mission["boss"] = true
	mission_changed.emit()


func hero_died() -> void:
	stats["deaths"] = int(stats["deaths"]) + 1
	player_died.emit()


func finish_run() -> void:
	running = false
	last_place = Scoreboard.add(phase_id, {
		"rank": rank(),
		"time": float(stats["time"]),
		"max_combo": int(stats["max_combo"]),
		"deflects": int(stats["deflects"]),
		"deaths": int(stats["deaths"]),
		"date": Time.get_date_string_from_system(),
	})
	run_finished.emit()


func rank() -> String:
	var t := float(stats["time"])
	var deaths := int(stats["deaths"])
	var score := 0
	score += 3 if t < 240.0 else (2 if t < 360.0 else 1)
	score += 3 if deaths == 0 else (2 if deaths <= 2 else 0)
	score += 2 if int(stats["max_combo"]) >= 6 else (1 if int(stats["max_combo"]) >= 3 else 0)
	score += 1 if int(stats["deflects"]) >= 3 else 0
	if score >= 8:
		return "S"
	if score >= 6:
		return "A"
	if score >= 4:
		return "B"
	return "C"


# ------------------------------------------------------------------ controles

func _setup_input() -> void:
	_bind("left", [KEY_A, KEY_LEFT], [JOY_BUTTON_DPAD_LEFT], [[JOY_AXIS_LEFT_X, -1.0]])
	_bind("right", [KEY_D, KEY_RIGHT], [JOY_BUTTON_DPAD_RIGHT], [[JOY_AXIS_LEFT_X, 1.0]])
	_bind("down", [KEY_S, KEY_DOWN], [JOY_BUTTON_DPAD_DOWN], [[JOY_AXIS_LEFT_Y, 1.0]])
	_bind("jump", [KEY_SPACE, KEY_W, KEY_UP, KEY_K], [JOY_BUTTON_A, JOY_BUTTON_DPAD_UP], [])
	_bind("attack", [KEY_J], [JOY_BUTTON_X], [], [MOUSE_BUTTON_LEFT])
	_bind("dash", [KEY_SHIFT, KEY_L], [JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_B], [], [MOUSE_BUTTON_RIGHT])
	_bind("interact", [KEY_E], [JOY_BUTTON_Y], [])
	_bind("pause", [KEY_ESCAPE, KEY_P], [JOY_BUTTON_START], [])
	_bind("accept", [KEY_ENTER, KEY_KP_ENTER, KEY_J], [JOY_BUTTON_A], [])
	_bind("fullscreen", [KEY_F11], [], [])
	_bind("menu_up", [KEY_UP, KEY_W], [JOY_BUTTON_DPAD_UP], [[JOY_AXIS_LEFT_Y, -1.0]])
	_bind("menu_down", [KEY_DOWN, KEY_S], [JOY_BUTTON_DPAD_DOWN], [[JOY_AXIS_LEFT_Y, 1.0]])
	_bind("back", [KEY_ESCAPE, KEY_BACKSPACE], [JOY_BUTTON_B], [])
	var alt_enter := InputEventKey.new()
	alt_enter.physical_keycode = KEY_ENTER
	alt_enter.alt_pressed = true
	InputMap.action_add_event("fullscreen", alt_enter)


func _bind(action: String, keys: Array, buttons: Array, axes: Array, mouse: Array = []) -> void:
	if InputMap.has_action(action):
		InputMap.erase_action(action)
	InputMap.add_action(action, 0.4)
	for k: int in keys:
		var e := InputEventKey.new()
		e.physical_keycode = k
		InputMap.action_add_event(action, e)
	for b: int in buttons:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		InputMap.action_add_event(action, e)
	for a: Array in axes:
		var e := InputEventJoypadMotion.new()
		e.axis = a[0]
		e.axis_value = a[1]
		InputMap.action_add_event(action, e)
	for m: int in mouse:
		var e := InputEventMouseButton.new()
		e.button_index = m
		InputMap.action_add_event(action, e)


# ------------------------------------------------------------------ opções

func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(settings_path) != OK:
		return
	music_volume = clampi(int(cfg.get_value("audio", "musica", music_volume)), 0, 10)
	sfx_volume = clampi(int(cfg.get_value("audio", "efeitos", sfx_volume)), 0, 10)
	screen_fx = bool(cfg.get_value("tela", "efeitos", screen_fx))


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "musica", music_volume)
	cfg.set_value("audio", "efeitos", sfx_volume)
	cfg.set_value("tela", "efeitos", screen_fx)
	cfg.save(settings_path)


func is_fullscreen() -> bool:
	var m := get_window().mode
	return m == Window.MODE_FULLSCREEN or m == Window.MODE_EXCLUSIVE_FULLSCREEN


# ------------------------------------------------------------------ tela

func toggle_fullscreen() -> void:
	get_window().mode = Window.MODE_WINDOWED if is_fullscreen() else Window.MODE_FULLSCREEN


## Escala inteira (pixel perfeito) quando ela ocupa quase toda a janela, como na tela cheia
## em 1920x1080 (3x). Se sobraria muita borda preta (janela maximizada, por exemplo), usa
## escala fracionária para preencher.
func _fit_screen() -> void:
	var w := get_window()
	var k := minf(w.size.x / 640.0, w.size.y / 360.0)
	var whole := maxf(floorf(k), 1.0)
	w.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_INTEGER if whole / k >= 0.9 else Window.CONTENT_SCALE_STRETCH_FRACTIONAL
