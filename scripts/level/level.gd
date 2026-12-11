class_name Level
extends Node2D
## Fase 1 (protótipo): "CHAMADO #0001: A IMPRESSORA POSSUÍDA".
## Escritório à noite > sala do servidor > sala de impressão (arena do chefe).
## O mapa é montado em código, numa grade de 112 x 18 blocos de 24 px (tela de 640x360).

signal bsod(on: bool)

const T := 24
const COLS := 112
const ROWS := 18
const FLOOR_ROW := 15
const PIT := Vector2i(30, 34)
const DOOR_COL := 78
const ARENA := Vector2i(80, 110)

## Mesas (plataformas de mão única): [coluna inicial, coluna final, linha]
const DESKS := [[19, 22, 12], [31, 33, 12], [38, 41, 12], [43, 47, 10], [49, 51, 13], [63, 66, 12], [86, 89, 12], [102, 105, 12]]
## Impressoras: [coluna, linha do chão, patrulha]
const PRINTERS := [[26, 15, 40.0], [45, 10, 22.0], [55, 11, 0.0], [68, 15, 50.0]]
const COFFEE := [46, 75]
const SERVER_COL := 72

var solid: Array[PackedByteArray] = []
var hero: Hero
var boss: PrinterBoss
var cam: Camera2D
var checkpoint := Vector2.ZERO
var server_progress := 0.0
var door_open := false
var arena_locked := false
var finished := false

var _cam_pos := Vector2.ZERO
var _safe := Vector2.ZERO
var _door: StaticBody2D
var _door_vis: Node2D
var _barrier: StaticBody2D
var _barrier_vis: Node2D
var _rack: Sprite2D
var _coffee_used: Dictionary = {}
var _tick := 0.0
var _respawning := false
var _view := Vector2(640, 360)


func _ready() -> void:
	Game.level = self
	Game.fx_parent = self
	_build_grid()
	_build_backgrounds()
	_build_tiles()
	_build_collision()
	_build_props()
	_build_signs()
	_build_door()
	_build_barrier()
	for p: Array in PRINTERS:
		spawn_printer(_cell(p[0], p[1]), true, p[2])
	boss = PrinterBoss.new()
	boss.position = _cell(100, FLOOR_ROW)
	boss.arena_left = ARENA.x * T
	boss.arena_right = (ARENA.y + 1) * T
	boss.floor_y = FLOOR_ROW * T
	boss.defeated.connect(_on_boss_defeated)
	add_child(boss)
	hero = Hero.new()
	hero.position = _cell(4, FLOOR_ROW)
	add_child(hero)
	Game.hero = hero
	checkpoint = hero.position
	_safe = hero.position
	cam = Camera2D.new()
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = COLS * T
	cam.limit_bottom = ROWS * T
	add_child(cam)
	cam.make_current()
	_cam_pos = _cam_target()
	cam.global_position = _cam_pos
	Game.mission_changed.connect(_on_mission)
	Game.player_died.connect(_on_player_died)
	Game.hp_changed.emit(hero.hp, Hero.MAX_HP)


func _exit_tree() -> void:
	if Game.level == self:
		Game.level = null
		Game.hero = null
		Game.fx_parent = null


func _cell(col: int, row: int) -> Vector2:
	return Vector2(col * T + T / 2.0, row * T)


func spawn_printer(at: Vector2, counts: bool, patrol: float = 40.0) -> PrinterEnemy:
	var e := PrinterEnemy.new()
	e.position = at
	e.counts = counts
	e.patrol = patrol
	add_child(e)
	return e


# ------------------------------------------------------------------ grade

func _fill(c0: int, r0: int, c1: int, r1: int, v: int = 1) -> void:
	for r in range(r0, r1 + 1):
		for c in range(c0, c1 + 1):
			solid[r][c] = v


func is_solid(c: int, r: int) -> bool:
	if c < 0 or c >= COLS or r < 0 or r >= ROWS:
		return false
	return solid[r][c] == 1


func _build_grid() -> void:
	solid.clear()
	for r in ROWS:
		var row := PackedByteArray()
		row.resize(COLS)
		solid.append(row)
	_fill(0, 0, COLS - 1, 1)                        # teto
	_fill(0, FLOOR_ROW, COLS - 1, ROWS - 1)         # chão
	_fill(PIT.x, FLOOR_ROW, PIT.y, ROWS - 1, 0)     # vão no piso (manutenção do cabeamento)
	_fill(0, 0, 0, ROWS - 1)                        # paredes externas
	_fill(COLS - 1, 0, COLS - 1, ROWS - 1)
	_fill(52, 11, 57, 14)                           # bloco de arquivos (posto da atiradora)
	_fill(60, 2, 76, 5)                             # teto rebaixado da sala do servidor
	_fill(77, 2, 79, 5)                             # batente da porta


# ------------------------------------------------------------------ visual

func _build_backgrounds() -> void:
	var far := Parallax2D.new()
	far.scroll_scale = Vector2(0.12, 1.0)
	far.repeat_size = Vector2(WorldArt.SW, 0)
	far.repeat_times = 3
	far.z_index = -30
	var city := Sprite2D.new()
	city.texture = ImageTexture.create_from_image(WorldArt.city())
	city.centered = false
	far.add_child(city)
	var rain := Rain.new()
	far.add_child(rain)
	add_child(far)
	var mid := Parallax2D.new()
	mid.scroll_scale = Vector2(0.45, 1.0)
	mid.repeat_size = Vector2(WorldArt.SW, 0)
	mid.repeat_times = 3
	mid.z_index = -20
	var wall := Sprite2D.new()
	wall.texture = ImageTexture.create_from_image(WorldArt.office_wall())
	wall.centered = false
	wall.position.y = 27
	mid.add_child(wall)
	add_child(mid)


func _build_tiles() -> void:
	var img := Image.create(COLS * T, ROWS * T, false, Image.FORMAT_RGBA8)
	var cache := {}
	for r in ROWS:
		for c in COLS:
			if not is_solid(c, r):
				continue
			var kind := "fill"
			if not is_solid(c, r - 1) and r > 0:
				kind = "top"
			elif not is_solid(c, r + 1) and r < ROWS - 1:
				kind = "under"
			var ol := not is_solid(c - 1, r) and c > 0
			var orr := not is_solid(c + 1, r) and c < COLS - 1
			var key := "%s%d%d%d" % [kind, int(ol), int(orr), (c * 7 + r * 13) % 5]
			if not cache.has(key):
				cache[key] = WorldArt.tile(kind, c, r, ol, orr)
			var tile: Image = cache[key]
			img.blit_rect(tile, Rect2i(0, 0, T, T), Vector2i(c * T, r * T))
	# mesas com pés
	for d: Array in DESKS:
		for c in range(int(d[0]), int(d[1]) + 1):
			var desk := WorldArt.desk(c == d[0], c == d[1])
			img.blend_rect(desk, Rect2i(0, 0, T, 9), Vector2i(c * T, int(d[2]) * T))
		var leg_top := int(d[2]) * T + 9
		var bottom := leg_top
		while bottom < ROWS * T and not is_solid(int(d[0]), bottom / T):
			bottom += 1
		for lx: int in [int(d[0]) * T + 3, (int(d[1]) + 1) * T - 6]:
			img.fill_rect(Rect2i(lx, leg_top, 3, bottom - leg_top), Color("2a2548"))
			img.fill_rect(Rect2i(lx, leg_top, 1, bottom - leg_top), Color("3b3566"))
	var s := Sprite2D.new()
	s.texture = ImageTexture.create_from_image(img)
	s.centered = false
	s.z_index = -5
	add_child(s)


func _build_collision() -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	for r in ROWS:
		var c := 0
		while c < COLS:
			if is_solid(c, r):
				var start := c
				while c < COLS and is_solid(c, r):
					c += 1
				_rect_shape(body, Rect2(start * T, r * T, (c - start) * T, T))
			else:
				c += 1
	add_child(body)
	var plat := StaticBody2D.new()
	plat.collision_layer = 2
	plat.collision_mask = 0
	for d: Array in DESKS:
		var cs := _rect_shape(plat, Rect2(int(d[0]) * T, int(d[2]) * T, (int(d[1]) - int(d[0]) + 1) * T, 4))
		cs.one_way_collision = true
	add_child(plat)


func _rect_shape(body: StaticBody2D, r: Rect2) -> CollisionShape2D:
	var cs := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = r.size
	cs.shape = shape
	cs.position = r.get_center()
	body.add_child(cs)
	return cs


func _prop(kind: String, at: Vector2, v: int = 0, z: int = -4) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = ImageTexture.create_from_image(WorldArt.prop(kind, v))
	s.centered = false
	s.position = (at - Vector2(s.texture.get_width() / 2.0, s.texture.get_height())).round()
	s.z_index = z
	add_child(s)
	return s


## Objeto pendurado: `at` é o ponto de cima, no centro.
func _prop_top(kind: String, at: Vector2, z: int = -4) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = ImageTexture.create_from_image(WorldArt.prop(kind))
	s.centered = false
	s.position = (at - Vector2(s.texture.get_width() / 2.0, 0)).round()
	s.z_index = z
	add_child(s)
	return s


func _build_props() -> void:
	var fy := FLOOR_ROW * T
	# luminárias no teto, com cone de luz (teto normal na linha 1, rebaixado no servidor)
	for col: int in [6, 16, 27, 39, 50, 84, 95, 106]:
		_prop_top("light_cone", Vector2(col * T, 2 * T + 42), -7)
		_prop_top("lamp", Vector2(col * T, 2 * T), -4)
	for col: int in [63, 70]:
		_prop_top("light_cone", Vector2(col * T, 6 * T + 11), -7)
		_prop_top("lamp_short", Vector2(col * T, 6 * T), -4)
	for d: Array in DESKS:
		if int(d[1]) - int(d[0]) >= 3:
			_prop("monitor", Vector2(int(d[0]) * T + 21, int(d[2]) * T), int(d[0]))
	_prop("plant", Vector2(9 * T, fy))
	_prop("cooler", Vector2(14 * T, fy))
	_prop("chair", Vector2(12 * T, fy))
	_prop("bin", Vector2(17 * T, fy))
	_prop("chair", Vector2(24 * T, fy))
	_prop("cabinet", Vector2(28 * T, fy))
	_prop("plant", Vector2(36 * T, fy))
	_prop("bin", Vector2(40 * T, fy))
	_prop("cabinet", Vector2(58 * T + 6, fy))
	_prop("plant", Vector2(84 * T, fy))
	_prop("bin", Vector2(88 * T, fy))
	_prop("cabinet", Vector2(108 * T, fy))
	for i in 4:
		_prop("rack", Vector2((61 + i * 3) * T, fy), i, -6)
	_rack = _prop("rack", Vector2(SERVER_COL * T + 12, fy), 7, -3)
	_rack.modulate = Color(1.0, 0.45, 0.45)
	for c: int in COFFEE:
		_prop("coffee", Vector2(c * T + 12, fy))
	# fios no vão do piso
	var wires := Wires.new()
	wires.position = Vector2(PIT.x * T, FLOOR_ROW * T)
	wires.width = (PIT.y - PIT.x + 1) * T
	add_child(wires)


func _sign(text: String, at: Vector2, color: Color, s: int = 1) -> PixelLabel:
	var l := PixelLabel.make(text, color, s, 1)
	l.glow = Color(color, 0.3)
	l.position = at
	l.z_index = -3
	add_child(l)
	return l


func _build_signs() -> void:
	_sign("A/D: MOVER   ESPAÇO: PULAR", Vector2(8 * T, 176), Pal.NEON_C)
	_sign("J: BATER COM O NOTEBOOK", Vector2(17 * T, 150), Pal.NEON_P)
	_sign("J J J = CTRL > ALT > DEL", Vector2(17 * T, 166), Pal.NEON_Y)
	_sign("SHIFT: ESQUIVA (INVENCÍVEL)", Vector2(32 * T, 176), Pal.NEON_C)
	_sign("REBATA O PAPEL COM UM GOLPE!", Vector2(41 * T, 136), Pal.NEON_G)
	_sign("SALA DO SERVIDOR", Vector2(67 * T, 164), Pal.NEON_V, 2)
	_sign("SALA DE IMPRESSÃO", Vector2(DOOR_COL * T - 40, 112), Pal.NEON_R, 2)
	_sign("SEGURE BAIXO + PULO: DESCER DA MESA", Vector2(45 * T, 76), Color(Pal.GREY, 0.9))


# ------------------------------------------------------------------ porta e barreira

func _build_door() -> void:
	_door = StaticBody2D.new()
	_door.collision_layer = 1
	_rect_shape(_door, Rect2(DOOR_COL * T, 6 * T, T, 9 * T))
	add_child(_door)
	_door_vis = DoorVis.new()
	_door_vis.position = Vector2(DOOR_COL * T, 6 * T)
	add_child(_door_vis)


func _build_barrier() -> void:
	_barrier = StaticBody2D.new()
	_barrier.collision_layer = 0
	_rect_shape(_barrier, Rect2((ARENA.x - 1) * T, 2 * T, T, 13 * T))
	add_child(_barrier)
	_barrier_vis = BarrierVis.new()
	_barrier_vis.position = Vector2((ARENA.x - 1) * T, 2 * T)
	_barrier_vis.visible = false
	add_child(_barrier_vis)


func open_door() -> void:
	if door_open:
		return
	door_open = true
	_door.collision_layer = 0
	(_door_vis as DoorVis).open = true
	Sfx.play("door")
	Game.shake(3.0, 0.5)
	Game.toast.emit("PORTA LIBERADA: SALA DE IMPRESSÃO", Pal.NEON_G)


func lock_arena() -> void:
	if arena_locked:
		return
	arena_locked = true
	_barrier.collision_layer = 1
	_barrier_vis.visible = true
	cam.limit_left = (ARENA.x - 1) * T
	checkpoint = _cell(ARENA.x + 1, FLOOR_ROW)
	Sfx.play("locked")
	boss.activate()


# ------------------------------------------------------------------ loop

func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.001)
	_update_camera(real)
	if hero == null or finished:
		return
	_tick += delta
	Game.prompt = ""
	if hero.is_dead():
		return
	if hero.is_on_floor() and (hero.global_position.x < (PIT.x - 2) * T or hero.global_position.x > (PIT.y + 2) * T):
		_safe = hero.global_position
	if hero.global_position.y > ROWS * T + 36:
		hero.fall_out(_safe + Vector2(0, -2))
		Game.toast.emit("CUIDADO COM O VÃO DO PISO!", Pal.NEON_O)
	_check_coffee()
	_check_server(delta)
	_check_door()
	if not arena_locked and hero.global_position.x > (ARENA.x + 3) * T:
		lock_arena()


func _check_coffee() -> void:
	for c: int in COFFEE:
		var at := _cell(c, FLOOR_ROW)
		if absf(hero.global_position.x - at.x) < 21.0 and absf(hero.global_position.y - at.y) < 6.0:
			if not _coffee_used.has(c):
				_coffee_used[c] = true
				checkpoint = at
				hero.heal_full()
				Sfx.play("checkpoint")
				Fx.ring(at + Vector2(0, -21), Pal.NEON_O)
				Game.toast.emit("CAFEZINHO! BATERIA 100% (CHECKPOINT)", Pal.NEON_O)


func _check_server(delta: float) -> void:
	if bool(Game.mission["server"]):
		return
	var at := _cell(SERVER_COL, FLOOR_ROW)
	var near := absf(hero.global_position.x - at.x) < 33.0 and absf(hero.global_position.y - at.y) < 9.0
	if not near:
		server_progress = maxf(server_progress - delta * 2.0, 0.0)
		return
	Game.prompt = "SEGURE [E] PARA REINICIAR O SERVIDOR"
	if Input.is_action_pressed("interact"):
		hold_server(delta)
	else:
		server_progress = maxf(server_progress - delta, 0.0)


func hold_server(delta: float) -> void:
	server_progress += delta / 1.4
	if fmod(_tick, 0.12) < delta:
		Sfx.play("tick", 0.1)
	if server_progress >= 1.0:
		server_progress = 1.0
		_rack.modulate = Color.WHITE
		Fx.ring(_rack.position + Vector2(17, 33), Pal.NEON_G)
		Game.server_done()


func _check_door() -> void:
	if door_open:
		return
	if absf(hero.global_position.x - DOOR_COL * T) < 45.0:
		Game.prompt = "ACESSO NEGADO: FECHE O CHAMADO PRIMEIRO"


func _on_mission() -> void:
	if bool(Game.mission["door"]):
		open_door()


func _on_boss_defeated() -> void:
	finished = true
	_barrier.collision_layer = 0
	_barrier_vis.visible = false
	Game.banner.emit("CHAMADO #0001 FECHADO", "IMPRESSORA... DESLIGADA E RETIRADA DA TOMADA", Pal.NEON_G)
	Sfx.play("mission")
	await get_tree().create_timer(3.2).timeout
	Game.finish_run()


func _on_player_died() -> void:
	if _respawning:
		return
	_respawning = true
	Game.flash_screen(Color("1f5fd0"), 0.6)
	await get_tree().create_timer(0.7).timeout
	bsod.emit(true)
	await get_tree().create_timer(2.3).timeout
	if not is_inside_tree():
		return
	hero.respawn(checkpoint + Vector2(0, -2))
	_cam_pos = _cam_target()
	bsod.emit(false)
	_respawning = false


# ------------------------------------------------------------------ câmera

func _cam_target() -> Vector2:
	if hero == null:
		return _view / 2.0
	var look := Vector2(hero.facing * 60.0, -54.0)
	return hero.global_position + look


func _update_camera(real: float) -> void:
	if cam == null:
		return
	_cam_pos = _cam_pos.lerp(_cam_target(), 1.0 - exp(-real * 5.0))
	var half := _view / 2.0
	_cam_pos.x = clampf(_cam_pos.x, cam.limit_left + half.x, cam.limit_right - half.x)
	_cam_pos.y = clampf(_cam_pos.y, cam.limit_top + half.y, cam.limit_bottom - half.y)
	var off := Vector2.ZERO
	if Game.shake_time > 0.0:
		Game.shake_time -= real
		off = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * Game.shake_amount
		if Game.shake_time <= 0.0:
			Game.shake_amount = 0.0
	else:
		Game.shake_amount = 0.0
	cam.global_position = _cam_pos.round()
	cam.offset = off.round()


# ------------------------------------------------------------------ peças visuais simples

class Rain extends Node2D:
	var drops: Array = []

	func _ready() -> void:
		for i in 110:
			drops.append(Vector2(randf() * 640.0, randf() * 360.0))

	func _process(delta: float) -> void:
		for i in drops.size():
			var d: Vector2 = drops[i]
			d += Vector2(-60.0, 390.0) * delta
			if d.y > 360.0:
				d = Vector2(randf() * 700.0, -8.0)
			drops[i] = d
		queue_redraw()

	func _draw() -> void:
		for d: Vector2 in drops:
			draw_line(d.round(), (d + Vector2(-1, 7)).round(), Color(0.6, 0.7, 1.0, 0.25), 1.0)


class Wires extends Node2D:
	var width := 120.0

	func _draw() -> void:
		draw_rect(Rect2(0, 0, width, 90), Color("07060d"))
		for i in 5:
			var col: Color = [Pal.NEON_P, Pal.NEON_C, Pal.NEON_Y, Pal.NEON_G, Pal.NEON_V][i]
			var pts := PackedVector2Array()
			for x in range(0, int(width) + 1, 4):
				pts.append(Vector2(x, 34 + i * 8 + sin(x * 0.09 + i) * 6.0).round())
			draw_polyline(pts, Color(col, 0.45), 2.0)
		for x in range(6, int(width), 14):
			draw_rect(Rect2(x, 3, 3, 3), Color(Pal.NEON_R, 0.7))


class DoorVis extends Node2D:
	const H := 216.0   # 9 blocos
	var open := false
	var lift := 0.0

	func _process(delta: float) -> void:
		if open and lift < H - 6.0:
			lift = minf(lift + 240.0 * delta, H - 6.0)
			queue_redraw()

	func _draw() -> void:
		var h := H - lift
		if h > 0.0:
			draw_rect(Rect2(1, 0, 22, h), Color("232041"))
			draw_rect(Rect2(4, 0, 16, h), Color(0.4, 0.55, 0.9, 0.35))
			draw_rect(Rect2(4, 0, 2, h), Color(1, 1, 1, 0.1))
			for y in range(9, int(h), 18):
				draw_rect(Rect2(4, y, 16, 1), Color(1, 1, 1, 0.12))
			draw_rect(Rect2(1, h - 3, 22, 3), Color("0d0a1c"))
			draw_rect(Rect2(8, h - 12, 8, 2), Color(Pal.NEON_R if not open else Pal.NEON_G, 0.6))
		var led := Pal.NEON_G if open else Pal.NEON_R
		draw_rect(Rect2(5, -15, 14, 6), Color("0d0a1c"))
		draw_rect(Rect2(6, -14, 12, 4), led)


class BarrierVis extends Node2D:
	var t := 0.0

	func _process(delta: float) -> void:
		t += delta
		queue_redraw()

	func _draw() -> void:
		for i in 3:
			var x := 6.0 + i * 6.0
			var a := 0.5 + 0.4 * sin(t * 18.0 + i * 2.0)
			draw_rect(Rect2(x, 0, 2, 312), Color(Pal.NEON_R, a))
		for y in range(0, 312, 39):
			draw_rect(Rect2(3, y + fmod(t * 90.0, 39.0), 18, 2), Color(Pal.NEON_R, 0.5))
