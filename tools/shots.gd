extends Node
## Tira capturas de tela do jogo rodando (precisa de janela, não use --headless).
## godot --path . res://tools/shots.tscn

const OUT := "res://docs/screens/"

var main: Node
var _out := OUT   ## outra pasta: passe "-- out=C:/caminho/" na linha de comando


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			_out = arg.substr(4).trim_suffix("/") + "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	if "nofx" in OS.get_cmdline_user_args():
		Game.fx_enabled = false
	Scoreboard.path = "user://placar_capturas.json"   # não mexe no placar de verdade
	Scoreboard.clear()
	_heartbeat()
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _wait(0.8)
	await _shot("01_titulo")
	main.page = "options"
	await _wait(0.2)
	await _shot("16_opcoes")
	main.page = "menu"
	main.start_game()
	await _wait(1.2)
	await _shot("02_inicio_fase")
	main.pause_game()
	main.pause_menu.index = 0
	await _wait(0.2)
	await _shot("17_pausa")
	main.resume_game()
	var lv: Level = main.level
	var hero := lv.hero
	hero.invincible = true
	# combo na primeira impressora
	var p: PrinterEnemy = _first_printer()
	hero.global_position = p.global_position + Vector2(-30, 0)
	hero.facing = 1
	await _wait(0.6)
	hero.start_attack("atk1")
	await _wait(0.12)
	await _shot("03_golpe_ctrl")
	hero._queued = true
	await _wait(0.22)
	await _shot("04_golpe_alt")
	hero._queued = true
	await _wait(0.33)
	await _shot("05_golpe_del")
	await _wait(1.0)
	# atiradora e papel
	hero.global_position = lv._cell(47, Level.FLOOR_ROW)
	hero.facing = 1
	await _wait(1.6)
	await _shot("06_atiradora")
	hero.start_dash()
	await _wait(0.08)
	await _shot("07_esquiva")
	# sala do servidor
	hero.global_position = lv._cell(Level.SERVER_COL - 1, Level.FLOOR_ROW)
	await _wait(0.8)
	await _shot("08_servidor")
	for e in get_tree().get_nodes_in_group("enemy"):
		if e is PrinterEnemy:
			e.take_hit(99, Vector2.ZERO, "shot", self)
	for i in 15:
		lv.hold_server(0.1)
	await _wait(1.5)
	hero.global_position = lv._cell(Level.ARENA.x + 4, Level.FLOOR_ROW)
	await _wait(0.6)
	await _shot("09_chefe_intro")
	await _wait(3.0)
	await _shot("10_chefe_luta")
	await _wait(2.0)
	await _shot("11_chefe_luta_2")
	for i in 30:
		if is_instance_valid(lv.boss) and lv.boss.state != "dead":
			lv.boss.take_hit(1, Vector2.ZERO, "shot", self)
		await _wait(0.03)
	await _wait(0.6)
	await _shot("12_chefe_fase2")
	hero.invincible = false
	for i in 6:
		hero._inv = 0.0
		hero.hurt(1, hero.global_position.x + 5)
	await _wait(2.0)
	await _shot("13_tela_azul")
	await _wait(2.0)
	hero.invincible = true
	while is_instance_valid(lv.boss) and lv.boss.state != "dead":
		lv.boss.take_hit(2, Vector2.ZERO, "shot", self)
		await _wait(0.05)
	await _wait(1.0)
	await _shot("14_chefe_derrotado")
	await _wait(7.5)   # espera a nota e o aviso de placar aparecerem
	await _shot("15_relatorio")
	main.show_title()
	main.page = "scores"
	await _wait(0.3)
	await _shot("18_placar")
	Scoreboard.clear()
	get_tree().quit()


func _heartbeat() -> void:
	while true:
		await _wait(0.5)
		var b := "-"
		if main.level and is_instance_valid(main.level.boss):
			b = main.level.boss.state
		print("  pulso t=%d ts=%.2f chefe=%s nos=%d" % [Time.get_ticks_msec(), Engine.time_scale, b, get_tree().get_node_count()])


func _first_printer() -> PrinterEnemy:
	var best: PrinterEnemy = null
	for e in get_tree().get_nodes_in_group("enemy"):
		if e is PrinterEnemy and (best == null or e.global_position.x < best.global_position.x):
			best = e
	return best


func _wait(sec: float) -> void:
	var end := Time.get_ticks_msec() + int(sec * 1000.0)
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame


func _shot(file_name: String) -> void:
	if DisplayServer.get_name() == "headless":
		print("captura (sem janela) ", file_name)
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.resize(img.get_width() * 2, img.get_height() * 2, Image.INTERPOLATE_NEAREST)
	img.save_png(_out + file_name + ".png")
	print("captura ", file_name)
