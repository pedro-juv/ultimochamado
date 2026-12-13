extends Node
## Testes automáticos (rodam sem janela):
## godot --headless --path . res://tests/test_runner.tscn

var fails := 0
var passes := 0
var level: Level


func _ready() -> void:
	Game.fx_enabled = false
	Scoreboard.path = "user://placar_teste.json"   # nunca mexe no placar de verdade
	Scoreboard.clear()
	await _run()
	Scoreboard.clear()
	print("\n==== RESULTADO: %d ok, %d falhas ====" % [passes, fails])
	get_tree().quit(1 if fails > 0 else 0)


func check(cond: bool, what: String) -> void:
	if cond:
		passes += 1
		print("  ok   ", what)
	else:
		fails += 1
		printerr("  FALHA ", what)


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func wait_until(cond: Callable, max_frames: int) -> bool:
	for i in max_frames:
		if cond.call():
			return true
		await get_tree().physics_frame
	return cond.call()


func _run() -> void:
	print("== arte")
	var hf := ProtagonistArt.frames()
	for a: String in ["idle", "run", "jump", "fall", "dash", "hurt", "hurt_air", "dead", "atk1", "atk2", "atk3", "air"]:
		check(hf.has_animation(a) and hf.get_frame_count(a) > 0, "protagonista tem animação " + a)
	check(hf.get_frame_count("atk1") >= 3 and hf.get_frame_count("atk2") >= 3 and hf.get_frame_count("atk3") >= 3, "3 golpes com 3+ quadros cada")
	var img := hf.get_frame_texture("idle", 0).get_image()
	var anc: Array = ProtagonistArt.info()["ancora"]
	check(img.get_size() == Vector2i(ProtagonistArt.info()["tamanho"][0], ProtagonistArt.info()["tamanho"][1]), "quadros no tamanho do info.json")
	check(img.get_pixel(int(anc[0]), int(anc[1]) - 20).a > 0.0, "protagonista desenhado sobre a âncora")
	check(PrinterArt.small_frames().has_animation("shoot"), "impressora tem animação de tiro")
	check(PrinterArt.boss_frames().get_frame_count("charge") == 2, "chefe tem animação de investida")
	check(PixelFont.width("AÇÃO") == 4 * PixelFont.ADV - 1 or PixelFont.width("AÇÃO") > 0, "fonte com acentos")
	check(SpriteLib.image("paper/paper") != null, "sprites/ tem o papel exportado")
	check(SpriteLib.anim_images("protagonista", "atk3").size() == int(ProtagonistArt.info()["animacoes"]["atk3"]["quadros"]), "sprites/protagonista/atk3 confere com o info.json")
	check(SpriteLib.anim_images("boss", "charge").size() == 2, "sprites/boss/charge tem 2 quadros")

	print("== áudio")
	check(Sfx.sounds.size() >= 25, "efeitos sintetizados: %d" % Sfx.sounds.size())
	var mini_track := Synth.track(140.0, [45], 1, true)
	check(mini_track.data.size() > 1000 and mini_track.loop_mode == AudioStreamWAV.LOOP_FORWARD, "gerador de música funciona")

	print("== fase")
	level = Level.new()
	add_child(level)
	await frames(3)
	var hero := level.hero
	check(hero != null and Game.hero == hero, "herói criado")
	var printers := _printers()
	check(printers.size() == 4, "4 impressoras no chamado (achei %d)" % printers.size())
	check(level.is_solid(10, Level.FLOOR_ROW) and not level.is_solid(32, Level.FLOOR_ROW), "piso e vão no piso")
	await frames(20)
	check(hero.is_on_floor(), "herói pousa no chão")
	var isf := hero.sprite.sprite_frames
	var idle_ms := 0.0
	for i in isf.get_frame_count("idle"):
		idle_ms += isf.get_frame_duration("idle", i) / isf.get_animation_speed("idle") * 1000.0
	print("   idle: %d quadros, ciclo de %d ms" % [isf.get_frame_count("idle"), roundi(idle_ms)])
	if hero.sprite.sprite_frames.has_animation("idle_loop"):
		# idle com introdução: toca "idle" uma vez e depois fica só em "idle_loop"
		var seq: Array[String] = []
		for i in 240:
			await get_tree().physics_frame
			var cur := "%s:%d" % [hero.sprite.animation, hero.sprite.frame]
			if seq.is_empty() or seq[-1] != cur:
				seq.append(cur)
		print("   sequência parada: ", " > ".join(seq))
		check(hero.sprite.animation == "idle_loop" and not seq.slice(seq.find("idle_loop:0")).any(func(s: String) -> bool: return s.begins_with("idle:")), "idle emenda no trecho em loop e não volta à introdução")
		# ao se mexer e parar de novo, a idle recomeça pela introdução
		hero.velocity.x = Hero.RUN
		await wait_until(func() -> bool: return hero.sprite.animation == "run", 30)
		await wait_until(func() -> bool: return hero.sprite.animation.begins_with("idle"), 120)
		check(hero.sprite.animation == "idle" and hero.sprite.frame == 0, "depois de se mexer a idle recomeça do 1º quadro")

	print("== combo de notebook")
	var p0: PrinterEnemy = printers[0]
	p0.patrol = 0.0
	p0.set_physics_process(true)
	hero._inv = 999.0
	hero.global_position = p0.global_position + Vector2(-24, 0)
	hero.facing = 1
	await frames(2)
	hero.start_attack("atk1")
	var killed := await wait_until(func() -> bool:
		if hero.state == Hero.S.ATTACK:
			hero._queued = true
		elif hero.state == Hero.S.NORMAL and is_instance_valid(p0) and p0.state != PrinterEnemy.S.DEAD:
			hero.facing = 1 if p0.global_position.x > hero.global_position.x else -1
			hero.start_attack("atk1")
		return int(Game.mission["printers_down"]) >= 1, 300)
	check(killed, "combo derruba a impressora")
	check(hero.anims_seen.has("atk1") and hero.anims_seen.has("atk2") and hero.anims_seen.has("atk3"), "combo passou por CTRL > ALT > DEL")
	check(int(Game.stats["max_combo"]) >= 3, "combo contado (%d)" % int(Game.stats["max_combo"]))

	print("== golpe aéreo e esquiva")
	hero.velocity.y = Hero.JUMP_V
	await frames(6)
	hero.start_attack("air")
	await frames(2)
	check(hero.attack == "air", "golpe aéreo começa no ar")
	await wait_until(func() -> bool: return hero.state == Hero.S.NORMAL, 120)
	await wait_until(func() -> bool: return hero.is_on_floor(), 120)
	var x0 := hero.global_position.x
	hero._inv = 0.0
	hero.start_dash()
	check(hero.is_invulnerable(), "esquiva deixa invencível")
	await frames(12)
	check(absf(hero.global_position.x - x0) > 45.0, "esquiva desloca o herói")
	hero._inv = 999.0

	print("== rebater papel")
	var p1: PrinterEnemy = _printers()[0]
	hero.global_position = p1.global_position + Vector2(-90, 0)
	if not p1.is_on_floor():
		hero.global_position.y = Level.FLOOR_ROW * Level.T
	await frames(10)
	var paper := PaperShot.new()
	paper.position = hero.global_position + Vector2(27, -25)
	paper.velocity = Vector2(-PaperShot.SPEED, 0)
	paper.shooter = p1
	level.add_child(paper)
	hero.facing = 1
	hero.start_attack("atk1")
	var deflected := await wait_until(func() -> bool: return int(Game.stats["deflects"]) >= 1, 60)
	check(deflected, "golpe rebate a folha de papel")
	var down_before := int(Game.mission["printers_down"])
	var p1_dead := await wait_until(func() -> bool: return int(Game.mission["printers_down"]) > down_before, 180)
	check(p1_dead, "papel rebatido derruba a impressora que atirou")

	print("== servidor e porta")
	check(not level.door_open, "porta trancada antes do chamado")
	hero.global_position = level._cell(Level.SERVER_COL, Level.FLOOR_ROW)
	for i in 20:
		level.hold_server(0.1)
	check(bool(Game.mission["server"]), "servidor reiniciado")
	for e in _printers():
		e.take_hit(99, Vector2.ZERO, "teste", self)
	await frames(5)
	check(int(Game.mission["printers_down"]) == Game.PRINTERS_TOTAL, "todas as impressoras desligadas")
	check(level.door_open, "porta da sala de impressão abriu")

	print("== tela azul e renascer")
	hero._inv = 0.0
	hero.global_position = level._cell(60, Level.FLOOR_ROW)
	await frames(4)
	for i in 6:
		hero._inv = 0.0
		hero.state = Hero.S.NORMAL if not hero.is_dead() else hero.state
		hero.hurt(1, hero.global_position.x + 15)
	check(hero.is_dead() and int(Game.stats["deaths"]) == 1, "herói morre com bateria zerada")
	var back := await wait_until(func() -> bool: return not hero.is_dead(), 400)
	check(back and hero.hp == Hero.MAX_HP, "herói renasce no checkpoint com bateria cheia")
	hero._inv = 999.0

	print("== chefe")
	hero.global_position = level._cell(Level.ARENA.x + 5, Level.FLOOR_ROW)
	await frames(4)
	check(level.arena_locked and level.boss.active, "arena trancou e o chefe acordou")
	var boss := level.boss
	await wait_until(func() -> bool: return boss.state != "intro", 200)
	var saw: Dictionary = {}
	var finished := {"v": false}
	Game.run_finished.connect(func() -> void: finished["v"] = true)
	for i in 900:
		saw[boss.state] = true
		if i % 25 == 0 and boss.hp > 4:
			boss.take_hit(1, Vector2.ZERO, "teste", self)
		if boss.hp <= 4 and i > 500:
			boss.take_hit(4, Vector2.ZERO, "teste", self)
		await get_tree().physics_frame
		if not is_instance_valid(boss) or boss.state == "dead":
			break
	check(saw.has("fan_tell") and saw.has("charge"), "chefe usa leque de papel e investida (%s)" % str(saw.keys()))
	check(boss.phase == 2 or not is_instance_valid(boss), "chefe entrou na fase 2")
	var done := await wait_until(func() -> bool: return finished["v"], 600)
	check(bool(Game.mission["boss"]), "chefe derrotado")
	check(done, "relatório final disparado")
	check(Game.last_place == 1 and Scoreboard.entries("fase1").size() == 1, "chamado resolvido entra no placar da fase 1")
	level.queue_free()
	level = null
	await frames(2)
	_scoreboard_tests()
	await _menu_tests()


func _scoreboard_tests() -> void:
	print("== placar")
	Scoreboard.clear()
	check(Scoreboard.entries("fase1").is_empty(), "placar começa vazio")
	Scoreboard.add("fase1", {"rank": "A", "time": 100.0})
	Scoreboard.add("fase1", {"rank": "S", "time": 300.0})
	var pos := Scoreboard.add("fase1", {"rank": "S", "time": 200.0})
	var l := Scoreboard.entries("fase1")
	check(pos == 1 and str(l[0]["rank"]) == "S" and float(l[0]["time"]) == 200.0 and float(l[1]["time"]) == 300.0 and str(l[2]["rank"]) == "A", "ordem: nota primeiro, depois menor tempo")
	for i in 10:
		Scoreboard.add("fase1", {"rank": "B", "time": 50.0 + i})
	check(Scoreboard.entries("fase1").size() == 10, "guarda só os 10 melhores")
	check(Scoreboard.add("fase1", {"rank": "C", "time": 999.0}) == 0, "resultado pior que o 10º não entra")
	check(Scoreboard.add("fase1", {"rank": "S", "time": 10.0}) == 1, "resultado melhor vira o 1º")
	check(Scoreboard.entries("fase2").is_empty(), "cada fase tem o seu placar")
	Scoreboard.clear()


func tap(action: String) -> void:
	Input.action_press(action)
	await get_tree().process_frame
	Input.action_release(action)
	await get_tree().process_frame


func _menu_tests() -> void:
	print("== menu")
	Game.settings_path = "user://opcoes_teste.cfg"
	DirAccess.remove_absolute(Game.settings_path)
	var main: Node = load("res://scripts/main.gd").new()
	add_child(main)
	await get_tree().create_timer(0.6).timeout
	await get_tree().process_frame   # o timer dispara depois do _process; espera o próximo quadro
	check(main.state == "title" and main.page == "menu", "jogo abre no menu principal")
	await tap("menu_up")
	check(main.title_menu.selected_id() == "quit", "seta para cima dá a volta até SAIR")
	for i in 4:
		await tap("menu_down")
	check(main.title_menu.selected_id() == "options", "setas escolhem OPÇÕES")
	await tap("accept")
	check(main.page == "options", "ENTER abre as opções")
	var vol: int = Game.music_volume
	await tap("left")
	check(Game.music_volume == maxi(vol - 1, 0), "A/esquerda abaixa o volume da música")
	await tap("right")
	check(Game.music_volume == vol, "D/direita aumenta o volume da música")
	await tap("menu_down")
	await tap("menu_down")
	var fx: bool = Game.screen_fx
	await tap("accept")
	check(Game.screen_fx != fx, "liga/desliga tremor e flash")
	await tap("accept")
	await tap("back")
	check(main.page == "menu" and FileAccess.file_exists(Game.settings_path), "ESC volta ao menu e salva as opções")
	main.title_menu.select("controls")
	await tap("accept")
	check(main.page == "controls", "tela de controles abre")
	await tap("back")
	main.title_menu.select("scores")
	await tap("accept")
	check(main.page == "scores", "PLACAR abre pelo menu principal")
	await tap("back")
	check(main.page == "menu", "ESC volta do placar")
	main.title_menu.select("play")
	await tap("accept")
	await frames(3)
	check(main.state == "play" and main.level != null and main.page == "menu", "ATENDER O CHAMADO começa a fase")

	print("== pausa")
	await tap("pause")
	check(get_tree().paused and main.page == "pause", "ESC pausa e abre o menu de pausa")
	await tap("pause")
	check(not get_tree().paused, "ESC de novo volta ao jogo")
	await tap("pause")
	var old_level: Node = main.level
	main.pause_menu.select("restart")
	await tap("accept")
	await frames(3)
	check(not get_tree().paused and main.level != old_level and main.state == "play", "REINICIAR CHAMADO recomeça a fase")
	await tap("pause")
	main.pause_menu.select("options")
	await tap("accept")
	check(main.page == "options", "opções abrem pela pausa")
	await tap("back")
	check(main.page == "pause" and get_tree().paused, "ESC nas opções volta para a pausa")
	main.pause_menu.select("title")
	await tap("accept")
	await frames(2)
	check(main.state == "title" and main.level == null and not get_tree().paused, "MENU PRINCIPAL sai da fase")
	main.queue_free()
	DirAccess.remove_absolute(Game.settings_path)


func _printers() -> Array:
	var out: Array = []
	for e in get_tree().get_nodes_in_group("enemy"):
		if e is PrinterEnemy and (e as PrinterEnemy).counts:
			out.append(e)
	out.sort_custom(func(a: Node2D, b: Node2D) -> bool: return a.global_position.x < b.global_position.x)
	return out
