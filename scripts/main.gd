extends Node
## Fluxo do jogo: tela de título (menu) > fase (com menu de pausa) > relatório do chamado (resultado).

const W := 640
const H := 360

var state := "title"
var level: Level
var hud: Hud
var _post: ColorRect
var _screen: Node2D
var _t := 0.0
var _city: Texture2D
## página aberta sobre o título ou a pausa: "menu", "pause", "options", "controls" ou "scores"
var page := "menu"
var _page_back := "menu"
var score_phase := 0   # fase mostrada no placar (índice em Scoreboard.PHASES)
var title_menu := PixelMenu.new([
	{"id": "play", "label": "ATENDER O CHAMADO"},
	{"id": "scores", "label": "PLACAR"},
	{"id": "controls", "label": "CONTROLES"},
	{"id": "options", "label": "OPÇÕES"},
	{"id": "quit", "label": "SAIR"},
])
var pause_menu := PixelMenu.new([
	{"id": "resume", "label": "CONTINUAR"},
	{"id": "restart", "label": "REINICIAR CHAMADO"},
	{"id": "controls", "label": "CONTROLES"},
	{"id": "options", "label": "OPÇÕES"},
	{"id": "title", "label": "MENU PRINCIPAL"},
])
var options_menu := PixelMenu.new([
	{"id": "music", "label": "MÚSICA", "slider": func() -> int: return Game.music_volume},
	{"id": "sfx", "label": "EFEITOS", "slider": func() -> int: return Game.sfx_volume},
	{"id": "screen_fx", "label": "TREMOR E FLASH", "toggle": func() -> bool: return Game.screen_fx},
	{"id": "fullscreen", "label": "TELA CHEIA", "toggle": func() -> bool: return Game.is_fullscreen()},
	{"id": "back", "label": "VOLTAR"},
])

const CONTROLS := [
	["MOVER", "A / D OU SETAS"],
	["PULAR", "ESPAÇO / W"],
	["NOTEBOOK (3 GOLPES)", "J OU CLIQUE"],
	["ESQUIVA", "SHIFT OU BOTÃO DIREITO"],
	["INTERAGIR", "E"],
	["PAUSAR", "ESC OU P"],
	["TELA CHEIA", "F11 OU ALT+ENTER"],
]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_city = ImageTexture.create_from_image(WorldArt.city())
	var post_layer := CanvasLayer.new()
	post_layer.layer = 20
	_post = ColorRect.new()
	_post.size = Vector2(W, H)
	_post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/post.gdshader")
	_post.material = mat
	post_layer.add_child(_post)
	add_child(post_layer)
	var screen_layer := CanvasLayer.new()
	screen_layer.layer = 15
	_screen = Node2D.new()
	_screen.draw.connect(_draw_screen)
	screen_layer.add_child(_screen)
	add_child(screen_layer)
	Game.run_finished.connect(_on_finished)
	Sfx.request_track("stage")
	Sfx.request_track("boss")
	show_title()


func show_title() -> void:
	state = "title"
	page = "menu"
	title_menu.index = 0
	_t = 0.0
	_clear_level()
	get_tree().paused = false
	Sfx.music("")


func start_game() -> void:
	_clear_level()
	Game.reset_run()
	level = Level.new()
	level.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(level)
	hud = Hud.new()
	add_child(hud)
	level.bsod.connect(hud.set_bsod)
	state = "play"
	_t = 0.0
	Game.running = true
	Sfx.play("ui")
	Sfx.music("stage")
	Game.banner.emit("CHAMADO #0001", "A IMPRESSORA DO 3º ANDAR ESTÁ POSSUÍDA", Pal.NEON_C)
	await get_tree().create_timer(3.2).timeout
	if state == "play":
		Game.toast.emit("DESLIGUE AS 4 IMPRESSORAS E REINICIE O SERVIDOR", Pal.NEON_Y)


func _clear_level() -> void:
	Game.running = false
	if level:
		level.queue_free()
		level = null
	if hud:
		hud.queue_free()
		hud = null


func _on_finished() -> void:
	state = "result"
	_t = 0.0
	Sfx.music("")
	Sfx.play("mission")


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.001)
	_t += real
	var mat := _post.material as ShaderMaterial
	mat.set_shader_parameter("aberration", 0.6 + Game.aberration)
	mat.set_shader_parameter("flash", Game.flash)
	mat.set_shader_parameter("flash_color", Game.flash_color)
	mat.set_shader_parameter("glitch", clampf(Game.aberration / 6.0, 0.0, 1.0))
	match state:
		"title":
			if _t > 0.4:
				_title_input()
		"play":
			if get_tree().paused:
				_pause_input()
			elif Input.is_action_just_pressed("pause") and level and not level.hero.is_dead():
				pause_game()
		"result":
			if _t > 1.2 and _accept():
				show_title()
	_screen.queue_redraw()


# ------------------------------------------------------------------ menus

func pause_game() -> void:
	get_tree().paused = true
	page = "pause"
	pause_menu.index = 0
	Sfx.play("ui")


func resume_game() -> void:
	get_tree().paused = false
	Sfx.play("ui")


func _open(next: String) -> void:
	_page_back = page
	page = next
	if next == "options":
		options_menu.index = 0
	if next == "scores":
		score_phase = maxi(_phase_index(Game.phase_id), 0)
	Sfx.play("ui")


func _close_sub() -> void:
	if page == "options":
		Game.save_settings()
	page = _page_back
	Sfx.play("ui")


func _title_input() -> void:
	match page:
		"menu":
			var r := title_menu.poll(_screen)
			match r.get("id", ""):
				"play":
					start_game()
				"controls", "options", "scores":
					_open(r["id"])
				"quit":
					get_tree().quit()
		_:
			_sub_input()


func _pause_input() -> void:
	match page:
		"pause":
			if Input.is_action_just_pressed("pause") or Input.is_action_just_pressed("back"):
				resume_game()
				return
			var r := pause_menu.poll(_screen)
			match r.get("id", ""):
				"resume":
					resume_game()
				"restart":
					get_tree().paused = false
					start_game()
				"controls", "options":
					_open(r["id"])
				"title":
					show_title()
		_:
			_sub_input()


## Páginas de opções e controles (iguais no título e na pausa).
func _sub_input() -> void:
	if Input.is_action_just_pressed("back") or Input.is_action_just_pressed("pause"):
		_close_sub()
		return
	if page == "controls" or page == "scores":
		if _accept():
			_close_sub()
		elif page == "scores" and Scoreboard.PHASES.size() > 1:
			var step := int(Input.is_action_just_pressed("right")) - int(Input.is_action_just_pressed("left"))
			if step != 0:
				score_phase = wrapi(score_phase + step, 0, Scoreboard.PHASES.size())
				Sfx.play("ui")
		return
	var r := options_menu.poll(_screen)
	if r.is_empty():
		return
	var dir: int = r["dir"]
	match r["id"]:
		"music":
			Game.music_volume = clampi(Game.music_volume + dir, 0, 10)
			Sfx.apply_volume()
			Sfx.play("ui", 0.0, -6.0)
		"sfx":
			Game.sfx_volume = clampi(Game.sfx_volume + dir, 0, 10)
			Sfx.play("hit", 0.0, -4.0)
		"screen_fx":
			Game.screen_fx = not Game.screen_fx
			Sfx.play("ui")
			if Game.screen_fx:
				Game.shake(3.0, 0.2)
		"fullscreen":
			Game.toggle_fullscreen()
			Sfx.play("ui")
		"back":
			_close_sub()


func _txt(text: String, pos: Vector2, color: Color, s: int = 1, align: int = 1) -> void:
	var x := pos.x
	var w := PixelFont.width(text, s)
	if align == 1:
		x -= floorf(w / 2.0)
	PixelFont.draw(_screen, text, Vector2(x, pos.y).round(), color, s, Color(0, 0, 0, 0.9))


func _draw_screen() -> void:
	match state:
		"title":
			_draw_title()
		"play":
			if get_tree().paused:
				_draw_pause()
		"result":
			_draw_result()


func _draw_title() -> void:
	_screen.draw_texture(_city, Vector2.ZERO)
	_screen.draw_rect(Rect2(0, 0, W, H), Color(0.02, 0.01, 0.06, 0.45))
	if page != "menu":
		_draw_sub()
		return
	# letreiro com tremidinha de néon
	var flick := 1.0 if fmod(_t, 3.1) > 0.12 else 0.4
	var y := 78.0
	_txt("CTRL+ALT+DEL", Vector2(W / 2.0 + 3, y + 3), Color(Pal.NEON_P, 0.6 * flick), 7)
	_txt("CTRL+ALT+DEL", Vector2(W / 2.0, y), Color(Pal.NEON_C, flick), 7)
	_txt("UM TÉCNICO. UM NOTEBOOK. NENHUMA PACIÊNCIA.", Vector2(W / 2.0, y + 64), Pal.WHITE)
	_txt("FASE 1: A IMPRESSORA POSSUÍDA", Vector2(W / 2.0, y + 80), Pal.NEON_Y, 2)
	title_menu.draw(_screen, W / 2.0, 196, _t)
	_draw_hint("SETAS: ESCOLHER    ENTER: CONFIRMAR")
	_txt("PROTÓTIPO 0.2", Vector2(W - 44, H - 12), Color(1, 1, 1, 0.35))


func _draw_pause() -> void:
	_screen.draw_rect(Rect2(0, 0, W, H), Color(0.02, 0.01, 0.06, 0.88))
	if page == "pause":
		_txt("PAUSADO", Vector2(W / 2.0, 70), Pal.NEON_C, 4)
		_txt("CHAMADO #0001 EM ANDAMENTO", Vector2(W / 2.0, 108), Color(0.75, 0.75, 0.9))
		pause_menu.draw(_screen, W / 2.0, 140, _t)
		_draw_hint("SETAS: ESCOLHER    ENTER: CONFIRMAR    ESC: VOLTAR AO JOGO")
	else:
		_draw_sub()


## Página de opções ou de controles, desenhada sobre o título ou a pausa.
func _draw_sub() -> void:
	_screen.draw_rect(Rect2(0, 0, W, H), Color(0.02, 0.01, 0.06, 0.55))
	if page == "scores":
		_draw_scores()
		return
	if page == "options":
		_txt("OPÇÕES", Vector2(W / 2.0, 62), Pal.NEON_C, 4)
		options_menu.draw(_screen, W / 2.0, 120, _t)
		_draw_hint("A/D: AJUSTAR    ENTER: CONFIRMAR    ESC: VOLTAR")
		return
	_txt("CONTROLES", Vector2(W / 2.0, 54), Pal.NEON_C, 4)
	for i in CONTROLS.size():
		var y := 104.0 + i * 24
		PixelFont.draw(_screen, str(CONTROLS[i][0]), Vector2(W / 2.0 - 220, y), Color(0.75, 0.75, 0.9), 2, Color(0, 0, 0, 0.9))
		var v := str(CONTROLS[i][1])
		PixelFont.draw(_screen, v, Vector2(W / 2.0 + 220 - PixelFont.width(v, 2), y), Pal.WHITE, 2, Color(0, 0, 0, 0.9))
		_screen.draw_rect(Rect2(W / 2.0 - 220, y + 18, 440, 1), Color(1, 1, 1, 0.08))
	_draw_hint("CONTROLE: ANALÓGICO, A PULA, X BATE, B ESQUIVA, START PAUSA    ESC: VOLTAR")


## Placar da fase escolhida: os 10 melhores por nota e tempo.
func _draw_scores() -> void:
	var ph: Dictionary = Scoreboard.PHASES[score_phase]
	_txt("PLACAR", Vector2(W / 2.0, 34), Pal.NEON_C, 4)
	var head := "%s: %s" % [ph["title"], ph["name"]]
	_txt(head, Vector2(W / 2.0, 76), Pal.NEON_Y, 2)
	var many := Scoreboard.PHASES.size() > 1
	if many:
		var hw := PixelFont.width(head, 2) / 2.0 + 20
		_txt("<", Vector2(W / 2.0 - hw, 76), Pal.NEON_C, 2)
		_txt(">", Vector2(W / 2.0 + hw, 76), Pal.NEON_C, 2)
	var list := Scoreboard.entries(str(ph["id"]))
	var cols := [[-250, "#"], [-214, "NOTA"], [-160, "TEMPO"], [-96, "COMBO"], [-34, "PAPÉIS"], [36, "TELAS AZUIS"], [144, "DATA"]]
	var x0 := W / 2.0
	var top := 108.0
	for c: Array in cols:
		PixelFont.draw(_screen, str(c[1]), Vector2(x0 + c[0], top), Color(0.6, 0.6, 0.78), 1, Color(0, 0, 0, 0.9))
	_screen.draw_rect(Rect2(x0 - 254, top + 11, 508, 1), Color(Pal.NEON_C, 0.4))
	if list.is_empty():
		_txt("NENHUM CHAMADO RESOLVIDO AINDA.", Vector2(W / 2.0, top + 60), Pal.WHITE, 2)
		_txt("TERMINE A FASE PARA ENTRAR NO PLACAR.", Vector2(W / 2.0, top + 84), Color(0.7, 0.7, 0.85))
	var mine := Game.last_place - 1 if str(ph["id"]) == Game.phase_id else -1
	for i in list.size():
		var e: Dictionary = list[i]
		var y := top + 18 + i * 17
		if i == mine:
			_screen.draw_rect(Rect2(x0 - 256, y - 4, 512, 16), Color(Pal.NEON_Y, 0.14 + 0.06 * sin(_t * 6.0)))
		var rk := str(e.get("rank", "C"))
		var rc: Color = {"S": Pal.NEON_Y, "A": Pal.NEON_G, "B": Pal.NEON_C, "C": Pal.NEON_O}.get(rk, Pal.WHITE)
		var col := Pal.WHITE if i < 3 else Color(0.8, 0.8, 0.92)
		var date := str(e.get("date", "")).split("-")
		var vals := [
			str(i + 1),
			"",
			Scoreboard.format_time(float(e.get("time", 0.0))),
			"%dX" % int(e.get("max_combo", 0)),
			str(int(e.get("deflects", 0))),
			str(int(e.get("deaths", 0))),
			"%s/%s/%s" % [date[2], date[1], date[0]] if date.size() == 3 else "",
		]
		for k in cols.size():
			PixelFont.draw(_screen, str(vals[k]), Vector2(x0 + cols[k][0], y), col, 1, Color(0, 0, 0, 0.9))
		PixelFont.draw(_screen, rk, Vector2(x0 - 208, y - 4), rc, 2, Color(0, 0, 0, 0.9))
		_screen.draw_rect(Rect2(x0 - 254, y + 12, 508, 1), Color(1, 1, 1, 0.06))
	_draw_hint(("A/D: TROCAR DE FASE    " if many else "") + "ORDEM: NOTA E DEPOIS TEMPO    ESC: VOLTAR")


func _phase_index(id: String) -> int:
	for i in Scoreboard.PHASES.size():
		if Scoreboard.PHASES[i]["id"] == id:
			return i
	return -1


func _draw_hint(text: String) -> void:
	_txt(text, Vector2(W / 2.0, H - 26), Color(0.7, 0.7, 0.85))


func _draw_result() -> void:
	var a := clampf(_t / 0.5, 0.0, 1.0)
	_screen.draw_rect(Rect2(0, 0, W, H), Color(0.02, 0.01, 0.06, 0.92 * a))
	if _t < 0.4:
		return
	var s: Dictionary = Game.stats
	_txt("RELATÓRIO DO CHAMADO #0001", Vector2(W / 2.0, 44), Pal.NEON_C, 3)
	_txt("STATUS: RESOLVIDO", Vector2(W / 2.0, 78), Pal.NEON_G, 2)
	var t := float(s["time"])
	var rows := [
		["TEMPO DE ATENDIMENTO", "%d:%02d" % [int(t) / 60, int(t) % 60]],
		["GOLPES DE NOTEBOOK", str(s["hits"])],
		["MAIOR COMBO", "%dX" % int(s["max_combo"])],
		["PAPÉIS REBATIDOS", str(s["deflects"])],
		["IMPRESSORAS DESLIGADAS", str(s["kills"])],
		["TELAS AZUIS", str(s["deaths"])],
	]
	for i in rows.size():
		if _t < 0.5 + i * 0.12:
			break
		var y := 112.0 + i * 18
		PixelFont.draw(_screen, str(rows[i][0]), Vector2(W / 2.0 - 160, y), Color(0.8, 0.8, 0.95), 1, Color(0, 0, 0, 0.9))
		var v := str(rows[i][1])
		PixelFont.draw(_screen, v, Vector2(W / 2.0 + 160 - PixelFont.width(v), y), Pal.WHITE, 1, Color(0, 0, 0, 0.9))
		_screen.draw_rect(Rect2(W / 2.0 - 160, y + 10, 320, 1), Color(1, 1, 1, 0.08))
	if _t > 1.4:
		var rk := Game.rank()
		var col: Color = {"S": Pal.NEON_Y, "A": Pal.NEON_G, "B": Pal.NEON_C, "C": Pal.NEON_O}[rk]
		_txt("AVALIAÇÃO DO USUÁRIO", Vector2(W / 2.0, 234), Color(0.8, 0.8, 0.95))
		_txt(rk, Vector2(W / 2.0, 250), col, 6)
	if _t > 1.8 and Game.last_place > 0:
		var a2 := 1.0 if int(_t * 3.0) % 3 != 0 else 0.55
		var msg := "NOVO RECORDE! #1 NO PLACAR" if Game.last_place == 1 else "ENTROU NO PLACAR: #%d" % Game.last_place
		_txt(msg, Vector2(W / 2.0, 306), Color(Pal.NEON_Y, a2), 2)
	if _t > 1.8 and int(_t * 2.0) % 2 == 0:
		_txt("ENTER: VOLTAR AO MENU", Vector2(W / 2.0, 334), Pal.NEON_G)


## Enter confirma, mas Alt+Enter é só para alternar a tela cheia.
func _accept() -> bool:
	return Input.is_action_just_pressed("accept") and not Input.is_key_pressed(KEY_ALT)
