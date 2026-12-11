class_name PrinterBoss
extends CharacterBody2D
## Chefe da fase: a multifuncional MX-9000.
## Ataques: leque de papel ("ATOLAMENTO!"), chuva de toner, investida e impressão de reforços.
## A investida termina batendo na parede: atordoada, ela leva dano em dobro.
## Abaixo de 50% de vida entra no "MODO FRENTE E VERSO" (mais rápida e agressiva).

signal defeated

const MAX_HP := 40
const BOSS_NAME := "MULTIFUNCIONAL MX-9000"
const GRAVITY := 1425.0
const ORDER_1 := ["fan", "rain", "charge", "fan", "summon", "charge"]
const ORDER_2 := ["charge", "fan", "rain", "charge", "summon", "fan", "rain"]

var hp := MAX_HP
var active := false
var phase := 1
var facing := -1
var state := "sleep"
var arena_left := 0.0
var arena_right := 0.0
var floor_y := 360.0
var minions: Array = []
var _t := 0.0
var _next := 1.0
var _order_i := 0
var _volleys := 0
var _charge_t := 0.0
var sprite: AnimatedSprite2D
var _mat: ShaderMaterial


func _ready() -> void:
	add_to_group("enemy")
	add_to_group("hittable")
	collision_layer = 8
	collision_mask = 1
	var shape := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(84, 60)
	shape.shape = r
	shape.position = Vector2(0, -30)
	add_child(shape)
	sprite = AnimatedSprite2D.new()
	sprite.sprite_frames = PrinterArt.boss_frames()
	sprite.centered = false
	sprite.offset = Vector2(-60, -96)
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://shaders/flash.gdshader")
	_mat.set_shader_parameter("flash", 0.0)
	sprite.material = _mat
	add_child(sprite)
	sprite.play("idle")
	sprite.flip_h = true
	sprite.modulate = Color(0.55, 0.55, 0.7)
	z_index = 7


func activate() -> void:
	if active:
		return
	active = true
	state = "intro"
	_t = 1.8
	sprite.modulate = Color.WHITE
	Sfx.play("roar")
	Game.shake(5.0, 0.6)
	Game.pulse(6.0)
	Game.banner.emit(BOSS_NAME, "IMPRIME, ESCANEIA E ODEIA VOCÊ", Pal.NEON_R)
	Game.boss_bar.emit(BOSS_NAME, hp, MAX_HP)
	Sfx.music("boss")


func _hero() -> Hero:
	var h := Game.hero
	if h == null or not is_instance_valid(h) or h.is_dead():
		return null
	return h


func _physics_process(delta: float) -> void:
	velocity.y = minf(velocity.y + GRAVITY * delta, 750.0)
	var h := _hero()
	_t -= delta
	match state:
		"sleep", "dead":
			velocity.x = 0.0
		"intro":
			velocity.x = 0.0
			if _t <= 0.0:
				_to_idle(0.6)
		"idle":
			if h:
				var dx := h.global_position.x - global_position.x
				facing = 1 if dx > 0.0 else -1
				var want := 0.0
				if absf(dx) > 165.0:
					want = facing * (42.0 if phase == 1 else 68.0)
				elif absf(dx) < 90.0:
					want = -facing * 45.0
				velocity.x = move_toward(velocity.x, want, 300.0 * delta)
			_next -= delta
			if _next <= 0.0:
				_choose()
		"fan_tell":
			velocity.x = move_toward(velocity.x, 0.0, 600.0 * delta)
			_blink(Pal.NEON_C)
			if _t <= 0.0:
				_fire_fan(h)
				_volleys -= 1
				if _volleys > 0:
					state = "fan_tell"
					_t = 0.45
				else:
					_recover(0.7)
		"charge_tell":
			velocity.x = 0.0
			_blink(Pal.NEON_R)
			sprite.position.x = randf_range(-1.5, 1.5)
			if _t <= 0.0:
				sprite.position.x = 0.0
				state = "charge"
				_charge_t = 0.0
				Game.shake(3.0, 0.2)
		"charge":
			_charge_t += delta
			velocity.x = facing * (405.0 if phase == 1 else 480.0)
			if int(_charge_t * 30.0) % 2 == 0:
				Fx.ghost(sprite, Pal.NEON_R)
			var hit_wall := is_on_wall() or (facing > 0 and global_position.x > arena_right - 45.0) or (facing < 0 and global_position.x < arena_left + 45.0)
			if hit_wall or _charge_t > 2.5:
				_crash()
		"stun":
			velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
			if _t <= 0.0:
				_to_idle(0.5)
		"recover":
			velocity.x = move_toward(velocity.x, 0.0, 600.0 * delta)
			if _t <= 0.0:
				_to_idle(1.0 if phase == 1 else 0.55)
	move_and_slide()
	global_position.x = clampf(global_position.x, arena_left + 42.0, arena_right - 42.0) if active else global_position.x
	_touch(h)
	_animate(delta)


func _to_idle(wait: float) -> void:
	state = "idle"
	_next = wait
	_mat.set_shader_parameter("flash", 0.0)


func _recover(wait: float) -> void:
	state = "recover"
	_t = wait


func _choose() -> void:
	var order: Array = ORDER_1 if phase == 1 else ORDER_2
	var pick: String = order[_order_i % order.size()]
	_order_i += 1
	match pick:
		"fan":
			state = "fan_tell"
			_t = 0.6 if phase == 1 else 0.45
			_volleys = 1 if phase == 1 else 2
			Sfx.play("printer_beep", 0.0, 2.0)
			Fx.word(global_position + Vector2(0, -117), "ATOLAMENTO!", Pal.NEON_Y)
		"rain":
			_rain()
			_recover(1.5 if phase == 1 else 1.1)
		"charge":
			state = "charge_tell"
			_t = 0.75 if phase == 1 else 0.55
			Sfx.play("charge")
			Fx.word(global_position + Vector2(0, -117), "ALIMENTAÇÃO MANUAL!", Pal.NEON_R)
		"summon":
			_summon()
			_recover(0.9)


func _blink(color: Color) -> void:
	_mat.set_shader_parameter("flash_color", color)
	_mat.set_shader_parameter("flash", 0.45 if int(_t * 16.0) % 2 == 0 else 0.0)


func _mouth() -> Vector2:
	return global_position + Vector2(facing * 48, -48)


func _fire_fan(h: Hero) -> void:
	_mat.set_shader_parameter("flash", 0.0)
	var n := 5 if phase == 1 else 7
	var base := Vector2(facing, 0)
	if h:
		base = (h.global_position + Vector2(0, -22) - _mouth()).normalized()
		if signf(base.x) != facing:
			base = Vector2(facing, 0)
	for i in n:
		var a := lerpf(-0.55, 0.45, float(i) / (n - 1))
		var p := PaperShot.new()
		p.position = _mouth()
		p.velocity = base.rotated(a * facing) * (PaperShot.SPEED * (0.9 + 0.1 * (i % 2)))
		p.shooter = self
		get_parent().add_child(p)
	Sfx.play("paper", 0.05, 2.0)
	Sfx.play("swing_air", 0.1)
	Game.shake(2.0)


func _rain() -> void:
	sprite.play("attack")
	Sfx.play("roar", 0.1, -6.0)
	Fx.word(global_position + Vector2(0, -117), "TONER VAZANDO!", Pal.NEON_V)
	var h := _hero()
	var n := 6 if phase == 1 else 9
	var xs: Array = []
	if h:
		xs.append(h.global_position.x)
	var width := arena_right - arena_left - 60.0
	for i in n:
		xs.append(arena_left + 30.0 + width * (float(i) + randf_range(0.2, 0.8)) / n)
	for i in xs.size():
		var d := InkDrop.new()
		d.position = Vector2(float(xs[i]), 0.0)
		d.floor_y = floor_y
		d.delay = 0.6 + i * 0.1
		get_parent().add_child(d)


func _summon() -> void:
	minions = minions.filter(func(m: Variant) -> bool: return is_instance_valid(m))
	var n := mini(1 if phase == 1 else 2, 2 - minions.size())
	if n <= 0:
		_rain()
		return
	Fx.word(global_position + Vector2(0, -117), "IMPRIMINDO REFORÇOS...", Pal.NEON_O)
	Sfx.play("printer_beep", 0.0, 3.0)
	for i in n:
		var e := PrinterEnemy.new()
		e.counts = false
		e.patrol = 75.0
		e.hp = 2
		e.position = _mouth() + Vector2(facing * (9 + i * 24), 12)
		e.velocity = Vector2(facing * 180.0, -240.0)
		e.facing = facing
		get_parent().add_child(e)
		minions.append(e)
		Fx.paper_bits(e.position, 8)


func _crash() -> void:
	state = "stun"
	_t = 1.9 if phase == 1 else 1.5
	velocity.x = -facing * 120.0
	velocity.y = -180.0
	Sfx.play("crash")
	Game.shake(8.0, 0.35)
	Game.pulse(6.0)
	Game.hitstop(0.08)
	var wall := global_position + Vector2(facing * 45, -45)
	Fx.impact(wall, Pal.NEON_Y, true)
	Fx.paper_bits(wall, 20)
	Fx.word(global_position + Vector2(0, -117), "PAPEL ATOLADO! (DANO x2)", Pal.NEON_Y)
	_mat.set_shader_parameter("flash", 0.0)


func _touch(h: Hero) -> void:
	if h == null or not active or state == "dead" or state == "intro":
		return
	if h.hurt_rect().intersects(hurt_rect().grow(-4)):
		h.hurt(2 if state == "charge" else 1, global_position.x)


func hurt_rect() -> Rect2:
	return Rect2(global_position + Vector2(-45, -72), Vector2(90, 72))


func take_hit(dmg: int, _kb: Vector2, kind: String, _source: Node) -> bool:
	if not active or state in ["dead", "intro", "sleep"]:
		return false
	var mult := 2 if state == "stun" else 1
	hp = maxi(hp - dmg * mult, 0)
	_mat.set_shader_parameter("flash_color", Pal.WHITE)
	_mat.set_shader_parameter("flash", 1.0)
	Game.boss_bar.emit(BOSS_NAME, hp, MAX_HP)
	if kind == "paper":
		Fx.word(global_position + Vector2(0, -105), "-%d" % (dmg * mult), Pal.NEON_C)
	if hp <= 0:
		_die()
	elif phase == 1 and hp <= MAX_HP / 2:
		phase = 2
		Game.banner.emit("MODO FRENTE E VERSO!", "A MX-9000 FICOU FURIOSA", Pal.NEON_P)
		Game.flash_screen(Pal.NEON_P, 0.35)
		Sfx.play("roar", 0.0, 2.0)
		Game.shake(5.0, 0.4)
	return true


func _die() -> void:
	state = "dead"
	velocity = Vector2.ZERO
	remove_from_group("hittable")
	remove_from_group("enemy")
	for m in minions:
		if is_instance_valid(m) and m.has_method("take_hit"):
			m.take_hit(99, Vector2.ZERO, "boss", self)
	Game.hitstop(0.25)
	Game.flash_screen(Pal.WHITE, 0.6)
	Game.shake(10.0, 1.2)
	Sfx.music("")
	var tw := create_tween()
	for i in 9:
		tw.tween_callback(func() -> void:
			var at := global_position + Vector2(randf_range(-45, 45), randf_range(-75, -9))
			Fx.impact(at, [Pal.NEON_Y, Pal.NEON_P, Pal.NEON_C][i % 3], true)
			Fx.paper_bits(at, 10)
			Fx.toner(at, 6)
			Sfx.play("explode", 0.15, -4.0)
		)
		tw.tween_interval(0.16)
	tw.tween_callback(func() -> void:
		Fx.paper_bits(global_position + Vector2(0, -45), 70)
		Game.flash_screen(Pal.WHITE, 0.8)
		Sfx.play("explode")
		Game.stats["kills"] = int(Game.stats["kills"]) + 1
		Game.boss_done()
		defeated.emit()
	)
	tw.tween_property(self, "modulate:a", 0.0, 0.4)
	tw.tween_callback(queue_free)


func _animate(delta: float) -> void:
	sprite.flip_h = facing < 0
	var f := float(_mat.get_shader_parameter("flash"))
	if state not in ["fan_tell", "charge_tell"] and f > 0.0:
		_mat.set_shader_parameter("flash", maxf(f - delta * 7.0, 0.0))
	var a := "idle"
	match state:
		"fan_tell", "recover":
			a = "attack"
		"charge_tell", "charge":
			a = "charge"
		"stun", "dead":
			a = "stun"
	if state == "recover" and sprite.animation != "attack":
		a = "idle"
	if sprite.animation != a:
		sprite.play(a)
