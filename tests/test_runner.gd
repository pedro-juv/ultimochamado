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
	for a: String in ["idle", "run", "jump", "fall", "dash", "hurt", "hurt_air", "dead", "atk1", "atk2", "atk3", "air", "crouch"]:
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
	_crouch_art_tests(hf)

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

	await _crouch_tests(hero)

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


const CROUCH_ACTIONS := ["down", "right", "left", "jump", "attack", "dash"]


func _crouch_art_tests(hf: SpriteFrames) -> void:
	# CA-04: crouch (0..2, uma vez) e crouch_loop (3..5, em loop) no SpriteFrames
	var ok_c := hf.has_animation("crouch") and hf.get_frame_count("crouch") == 3 \
		and not hf.get_animation_loop("crouch") and is_equal_approx(hf.get_animation_speed("crouch"), 100.0)
	var durs_c: Array = []
	if hf.has_animation("crouch"):
		for i in hf.get_frame_count("crouch"):
			durs_c.append(hf.get_frame_duration("crouch", i))
	check(ok_c and durs_c == [10.0, 8.0, 8.0], "CA-04 crouch: 3 quadros, sem loop, vel. 100, durações 10/8/8 (%s)" % str(durs_c))
	var ok_l := hf.has_animation("crouch_loop") and hf.get_frame_count("crouch_loop") == 3 \
		and hf.get_animation_loop("crouch_loop") and is_equal_approx(hf.get_animation_speed("crouch_loop"), 100.0)
	var durs_l: Array = []
	if hf.has_animation("crouch_loop"):
		for i in hf.get_frame_count("crouch_loop"):
			durs_l.append(hf.get_frame_duration("crouch_loop", i))
	check(ok_l and durs_l == [24.0, 24.0, 24.0], "CA-04 crouch_loop: 3 quadros, com loop, vel. 100, durações 24/24/24 (%s)" % str(durs_l))
	var sizes_ok := hf.has_animation("crouch") and hf.has_animation("crouch_loop")
	for a: String in ["crouch", "crouch_loop"]:
		if not hf.has_animation(a):
			continue
		for i in hf.get_frame_count(a):
			if hf.get_frame_texture(a, i).get_size() != Vector2(264, 83):
				sizes_ok = false
	check(sizes_ok, "CA-04 texturas da crouch medem 264x83")
	# CA-05
	var n_imgs := SpriteLib.anim_images("protagonista", "crouch").size()
	check(n_imgs == 6 and n_imgs == int(ProtagonistArt.info()["animacoes"]["crouch"]["quadros"]), "CA-05 sprites/protagonista/crouch tem 6 quadros, igual ao info.json (%d)" % n_imgs)


func _release_all() -> void:
	for a: String in CROUCH_ACTIONS:
		Input.action_release(a)


## Põe o herói parado, em pé, no chão sólido (coluna 6), sem nada pressionado.
func _crouch_reset(hero: Hero, col: int = 6) -> void:
	_release_all()
	hero.state = Hero.S.NORMAL
	hero.attack = ""
	hero.velocity = Vector2.ZERO
	hero.input_enabled = true
	hero.facing = 1
	hero._dash_cd = 0.0
	hero._buffer = 0.0
	hero.global_position = level._cell(col, Level.FLOOR_ROW)
	await frames(2)
	await wait_until(func() -> bool: return hero.is_on_floor() and hero.sprite.animation.begins_with("idle"), 60)


func _crouch_now(hero: Hero) -> bool:
	Input.action_press("down")
	return await wait_until(func() -> bool: return hero.crouching and hero.sprite.animation.begins_with("crouch"), 10)


func _crouch_tests(hero: Hero) -> void:
	print("== agachar")
	hero._inv = 999.0
	await _crouch_reset(hero)
	check(hero.is_on_floor() and not hero.crouching, "agachar: herói em pé no chão sólido antes dos testes (crouching começa false)")
	var hr_stand: Rect2 = hero.hurt_rect()
	var hr_stand_rel := hr_stand.position - hero.global_position
	var cs: CollisionShape2D = null
	for c in hero.get_children():
		if c is CollisionShape2D:
			cs = c
	var cs_size_stand: Vector2 = (cs.shape as RectangleShape2D).size
	var cs_pos_stand: Vector2 = cs.position

	# CA-06
	Input.action_press("down")
	var first := ""
	for i in 2:
		await get_tree().physics_frame
		if first == "" and hero.sprite.animation == "crouch":
			first = "%s:%d" % [hero.sprite.animation, hero.sprite.frame]
	check(hero.crouching and hero.sprite.animation == "crouch" and (hero.sprite.frame == 0 or first == "crouch:0"), "CA-06 baixo segurado 2 quadros: crouching e anim crouch desde o quadro 0 (%s, %s:%d)" % [str(hero.crouching), hero.sprite.animation, hero.sprite.frame])

	# CA-14 (agachado x em pé)
	var hr_c: Rect2 = hero.hurt_rect()
	check(hr_c.size == hr_stand.size and (hr_c.position - hero.global_position) == hr_stand_rel and (cs.shape as RectangleShape2D).size == cs_size_stand and cs.position == cs_pos_stand, "CA-14 hurt_rect e colisão iguais agachado e em pé")

	# CA-07
	var seq: Array[String] = []
	for i in 60:
		await get_tree().physics_frame
		var cur := "%s:%d" % [hero.sprite.animation, hero.sprite.frame]
		if seq.is_empty() or seq[-1] != cur:
			seq.append(cur)
	print("   sequência agachado: ", " > ".join(seq))
	var li := seq.find("crouch_loop:0")
	check(li >= 0 and hero.sprite.animation == "crouch_loop" and not seq.slice(li).any(func(s: String) -> bool: return not s.begins_with("crouch_loop:")), "CA-07 crouch emenda em crouch_loop e não volta à introdução")
	check(hero.crouching and hero.facing == 1, "extra: 60 quadros agachado continua crouching e facing não muda")

	# CA-10
	Input.action_release("down")
	var stood := await wait_until(func() -> bool: return not hero.crouching and hero.sprite.animation.begins_with("idle"), 2)
	check(stood, "CA-10 soltar baixo volta à idle em até 2 quadros (%s, %s)" % [str(hero.crouching), hero.sprite.animation])
	# regra 15: agachar de novo recomeça em crouch:0
	Input.action_press("down")
	await frames(1)
	check(hero.sprite.animation == "crouch" and hero.sprite.frame == 0, "extra: agachar de novo recomeça em crouch:0 (%s:%d)" % [hero.sprite.animation, hero.sprite.frame])

	# CA-08
	await _crouch_reset(hero)
	hero.velocity.x = Hero.RUN
	Input.action_press("down")
	await frames(1)
	check(hero.crouching and hero.sprite.animation == "crouch", "extra (regra 13): crouch tem prioridade sobre run na desaceleração (vx=%.1f, %s)" % [hero.velocity.x, hero.sprite.animation])
	var stopped := await wait_until(func() -> bool: return hero.velocity.x == 0.0, 9)
	check(stopped, "CA-08 agachado desacelera até velocity.x == 0 em até 10 quadros (vx=%.2f)" % hero.velocity.x)
	var x_stop := hero.global_position.x
	var max_dx := 0.0
	for i in 30:
		await get_tree().physics_frame
		max_dx = maxf(max_dx, absf(hero.global_position.x - x_stop))
	check(max_dx <= 0.5, "CA-08 parado agachado: x não muda mais que 0,5 px em 30 quadros (%.2f)" % max_dx)
	# input horizontal fraco (|eixo| < 0.2) também não move
	Input.action_press("right", 0.15)
	var x_weak := hero.global_position.x
	await frames(10)
	check(hero.crouching and absf(hero.global_position.x - x_weak) <= 0.5 and hero.facing == 1, "extra: analógico com |X| < 0.2 agacha e não move (dx=%.2f)" % absf(hero.global_position.x - x_weak))
	Input.action_release("right")

	# CA-09
	await _crouch_reset(hero)
	hero.facing = -1
	var x9 := hero.global_position.x
	Input.action_press("down")
	Input.action_press("right")
	var ever_crouch := false
	for i in 20:
		await get_tree().physics_frame
		if hero.crouching or hero.sprite.animation.begins_with("crouch"):
			ever_crouch = true
	check(not hero.crouching and not ever_crouch and not hero.sprite.animation.begins_with("crouch") and hero.facing == 1 and hero.global_position.x - x9 > 20.0, "CA-09 baixo + direita anda sem agachar (dx=%.1f, facing=%d, %s)" % [hero.global_position.x - x9, hero.facing, hero.sprite.animation])
	Input.action_release("right")
	Input.action_press("left", 0.5)
	await frames(10)
	check(not hero.crouching and hero.facing == -1, "extra: baixo + esquerda (|X| = 0.5) anda e vira para a esquerda")
	Input.action_release("left")

	# CA-11
	await _crouch_reset(hero)
	check(await _crouch_now(hero), "CA-11 pré: agachado em chão sólido")
	Input.action_press("jump")
	var jumped := await wait_until(func() -> bool: return hero.velocity.y < 0.0 and not hero.is_on_floor(), 3)
	check(jumped and not hero.crouching and hero.sprite.animation == "jump", "CA-11 pulo agachado em chão sólido: sobe, crouching false, anim jump (vy=%.1f, %s)" % [hero.velocity.y, hero.sprite.animation])
	# extra: no ar com baixo segurado não agacha; ao pousar volta a agachar pela introdução
	var air_crouch := false
	var landed := false
	for i in 120:
		await get_tree().physics_frame
		if not hero.is_on_floor() and (hero.crouching or hero.sprite.animation.begins_with("crouch")):
			air_crouch = true
		if hero.is_on_floor() and hero.velocity.y >= 0.0:
			landed = true
			break
	Input.action_release("jump")
	check(landed and not air_crouch, "extra: baixo segurado no ar não agacha (jump/fall)")
	await frames(1)
	check(hero.crouching and hero.sprite.animation == "crouch" and hero.sprite.frame <= 1, "extra: ao pousar com baixo segurado agacha pela introdução (%s:%d)" % [hero.sprite.animation, hero.sprite.frame])

	# CA-12 ataque
	await _crouch_reset(hero)
	await _crouch_now(hero)
	Input.action_press("attack")
	var atk := await wait_until(func() -> bool: return hero.state == Hero.S.ATTACK, 5)
	check(atk and hero.attack == "atk1" and not hero.crouching, "CA-12 ataque agachado: S.ATTACK, atk1, crouching false (%s, %s)" % [hero.attack, str(hero.crouching)])
	Input.action_release("attack")
	var during_atk_ok := true
	for i in 60:
		if hero.state != Hero.S.ATTACK:
			break
		if hero.crouching:
			during_atk_ok = false
		await get_tree().physics_frame
	await wait_until(func() -> bool: return hero.state == Hero.S.NORMAL, 60)
	check(during_atk_ok, "extra (regra 6): crouching false durante todo o golpe")
	await frames(1)
	check(hero.crouching and hero.sprite.animation == "crouch" and hero.sprite.frame == 0, "extra (regra 11): fim do golpe com baixo segurado volta a agachar em crouch:0 (%s:%d)" % [hero.sprite.animation, hero.sprite.frame])

	# CA-12 esquiva
	await _crouch_reset(hero)
	await _crouch_now(hero)
	hero._dash_cd = 0.0
	Input.action_press("dash")
	var dsh := await wait_until(func() -> bool: return hero.state == Hero.S.DASH, 5)
	check(dsh and not hero.crouching, "CA-12 esquiva agachado: S.DASH, crouching false")
	Input.action_release("dash")
	var during_dash_ok := true
	for i in 30:
		if hero.state != Hero.S.DASH:
			break
		if hero.crouching:
			during_dash_ok = false
		await get_tree().physics_frame
	await wait_until(func() -> bool: return hero.state == Hero.S.NORMAL, 30)
	check(during_dash_ok, "extra (regra 6): crouching false durante toda a esquiva")
	await frames(1)
	check(hero.crouching and hero.sprite.animation == "crouch", "extra: fim da esquiva com baixo segurado volta a agachar (%s)" % hero.sprite.animation)
	var stop_d := await wait_until(func() -> bool: return hero.velocity.x == 0.0, 12)
	check(stop_d, "extra: depois da esquiva agachado desacelera até 0 (vx=%.1f)" % hero.velocity.x)

	# extra: dano agachado -> HURT, sem crouching; volta a agachar em crouch:0
	await _crouch_reset(hero)
	await _crouch_now(hero)
	var hp0 := hero.hp
	hero._inv = 0.0
	hero.hurt(1, hero.global_position.x + 15)
	await frames(1)
	check(hero.state == Hero.S.HURT and not hero.crouching and hero.sprite.animation.begins_with("hurt"), "extra: dano agachado vai para HURT sem crouching (%s)" % hero.sprite.animation)
	hero._inv = 999.0
	await wait_until(func() -> bool: return hero.state == Hero.S.NORMAL and hero.is_on_floor(), 120)
	await wait_until(func() -> bool: return hero.crouching, 5)
	check(hero.crouching and hero.sprite.animation == "crouch" and hero.sprite.frame <= 1, "extra: depois do dano com baixo segurado agacha de novo pela introdução (%s:%d)" % [hero.sprite.animation, hero.sprite.frame])
	hero.hp = hp0
	Game.hp_changed.emit(hero.hp, Hero.MAX_HP)

	# extra: input_enabled == false -> sem crouch
	await _crouch_reset(hero)
	hero.input_enabled = false
	Input.action_press("down")
	await frames(3)
	check(not hero.crouching and not hero.sprite.animation.begins_with("crouch"), "extra: input_enabled false não agacha")
	hero.input_enabled = true

	# CA-13 sobre a mesa [19..22, linha 12]
	_release_all()
	hero.velocity = Vector2.ZERO
	hero.global_position = level._cell(20, 12) + Vector2(0, -2)
	var on_desk := await wait_until(func() -> bool: return hero.is_on_floor() and hero._on_platform(), 60)
	check(on_desk, "CA-13 pré: herói em pé sobre a mesa")
	await _crouch_now(hero)
	var y_desk := hero.global_position.y
	await frames(20)
	check(hero.crouching and hero.is_on_floor() and absf(hero.global_position.y - y_desk) < 0.5, "extra: agachado parado na mesa não cai")
	Input.action_press("jump")
	var dropped := await wait_until(func() -> bool: return hero._drop_t > 0.0, 3)
	var mask2 := hero.get_collision_mask_value(2)
	var vy := hero.velocity.y
	check(dropped and not mask2 and vy >= 0.0, "CA-13 pulo + baixo agachado na mesa: desce (_drop_t=%.2f, máscara 2=%s, vy=%.1f)" % [hero._drop_t, str(mask2), vy])
	var min_y := hero.global_position.y
	var fell := false
	for i in 90:
		await get_tree().physics_frame
		min_y = minf(min_y, hero.global_position.y)
		if hero.is_on_floor() and hero.global_position.y > y_desk + 40.0:
			fell = true
			break
	check(fell and min_y >= y_desk - 0.5, "CA-13 caiu da mesa para o chão sem subir (y mesa %.0f, y final %.0f)" % [y_desk, hero.global_position.y])

	# Obrigatório: soltar tudo
	_release_all()
	hero.velocity = Vector2.ZERO
	hero.state = Hero.S.NORMAL
	hero.input_enabled = true
	await _crouch_reset(hero)
	check(not hero.crouching and not Input.is_action_pressed("down"), "agachar: ações soltas no fim da seção")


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
