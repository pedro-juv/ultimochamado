extends Node
## Fluxo do jogo: tela de título > fase > relatório do chamado (resultado).

const W := 480
const H := 270

var state := "title"
var level: Level
var hud: Hud
var _post: ColorRect
var _screen: Node2D
var _t := 0.0
var _city: Texture2D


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
			if _t > 0.4 and Input.is_action_just_pressed("accept"):
				start_game()
		"play":
			if Input.is_action_just_pressed("pause") and level and not level.hero.is_dead():
				get_tree().paused = not get_tree().paused
				Sfx.play("ui")
		"result":
			if _t > 1.2 and Input.is_action_just_pressed("accept"):
				show_title()
	_screen.queue_redraw()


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
		"result":
			_draw_result()


func _draw_title() -> void:
	_screen.draw_texture(_city, Vector2.ZERO)
	_screen.draw_rect(Rect2(0, 0, W, H), Color(0.02, 0.01, 0.06, 0.45))
	# letreiro com tremidinha de néon
	var flick := 1.0 if fmod(_t, 3.1) > 0.12 else 0.4
	var y := 58.0
	_txt("CTRL+ALT+DEL", Vector2(W / 2.0 + 2, y + 2), Color(Pal.NEON_P, 0.6 * flick), 5)
	_txt("CTRL+ALT+DEL", Vector2(W / 2.0, y), Color(Pal.NEON_C, flick), 5)
	_txt("UM TÉCNICO. UM NOTEBOOK. NENHUMA PACIÊNCIA.", Vector2(W / 2.0, y + 46), Pal.WHITE)
	_txt("FASE 1: A IMPRESSORA POSSUÍDA", Vector2(W / 2.0, y + 60), Pal.NEON_Y)
	if int(_t * 2.0) % 2 == 0:
		_txt("APERTE ENTER PARA ATENDER O CHAMADO", Vector2(W / 2.0, 176), Pal.NEON_G)
	var help := [
		"A/D OU SETAS: MOVER    ESPAÇO/W: PULAR",
		"J OU CLIQUE: NOTEBOOK (3 GOLPES SEGUIDOS)",
		"SHIFT OU BOTÃO DIREITO: ESQUIVA    E: INTERAGIR",
	]
	for i in help.size():
		_txt(help[i], Vector2(W / 2.0, 204 + i * 11), Color(0.75, 0.75, 0.9))
	_txt("PROTÓTIPO 0.1", Vector2(W - 44, H - 12), Color(1, 1, 1, 0.35))


func _draw_result() -> void:
	var a := clampf(_t / 0.5, 0.0, 1.0)
	_screen.draw_rect(Rect2(0, 0, W, H), Color(0.02, 0.01, 0.06, 0.92 * a))
	if _t < 0.4:
		return
	var s: Dictionary = Game.stats
	_txt("RELATÓRIO DO CHAMADO #0001", Vector2(W / 2.0, 34), Pal.NEON_C, 2)
	_txt("STATUS: RESOLVIDO", Vector2(W / 2.0, 58), Pal.NEON_G)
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
		var y := 84.0 + i * 14
		PixelFont.draw(_screen, str(rows[i][0]), Vector2(110, y), Color(0.8, 0.8, 0.95), 1, Color(0, 0, 0, 0.9))
		var v := str(rows[i][1])
		PixelFont.draw(_screen, v, Vector2(370 - PixelFont.width(v), y), Pal.WHITE, 1, Color(0, 0, 0, 0.9))
		_screen.draw_rect(Rect2(110, y + 9, 260, 1), Color(1, 1, 1, 0.08))
	if _t > 1.4:
		var rk := Game.rank()
		var col: Color = {"S": Pal.NEON_Y, "A": Pal.NEON_G, "B": Pal.NEON_C, "C": Pal.NEON_O}[rk]
		_txt("AVALIAÇÃO DO USUÁRIO", Vector2(W / 2.0, 178), Color(0.8, 0.8, 0.95))
		_txt(rk, Vector2(W / 2.0, 192), col, 4)
	if _t > 1.8 and int(_t * 2.0) % 2 == 0:
		_txt("ENTER: VOLTAR AO MENU", Vector2(W / 2.0, 246), Pal.NEON_G)
