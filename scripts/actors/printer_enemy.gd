class_name PrinterEnemy
extends CharacterBody2D
## Impressora possuída: patrulha, mira, levanta a tampa (aviso) e cospe uma folha de papel.
## A folha pode ser rebatida com um golpe do notebook.

signal died

const GRAVITY := 1425.0
const SPEED := 57.0
const SIGHT := 315.0
const TELEGRAPH := 0.45
const COOLDOWN := 1.5

enum S { PATROL, AIM, SHOOT, STAGGER, DEAD }

var hp := 3
var counts := true          ## conta para o chamado (as do chefe não contam)
var patrol := 40.0          ## meia distância de patrulha; 0 = fica parada (atiradora)
var facing := -1
var state := S.PATROL
var _home := 0.0
var _t := 0.0
var _cd := 0.9
var sprite: AnimatedSprite2D
var _mat: ShaderMaterial


func _ready() -> void:
	add_to_group("enemy")
	add_to_group("hittable")
	collision_layer = 8
	collision_mask = 1 | 2
	floor_snap_length = 6.0
	var shape := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(30, 21)
	shape.shape = r
	shape.position = Vector2(0, -10.5)
	add_child(shape)
	sprite = AnimatedSprite2D.new()
	sprite.sprite_frames = PrinterArt.small_frames()
	sprite.centered = false
	sprite.offset = Vector2(-24, -39)
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://shaders/flash.gdshader")
	_mat.set_shader_parameter("flash", 0.0)
	sprite.material = _mat
	add_child(sprite)
	sprite.play("idle")
	_home = position.x
	z_index = 8


func _hero() -> Hero:
	var h := Game.hero
	if h == null or not is_instance_valid(h) or h.is_dead():
		return null
	return h


func _physics_process(delta: float) -> void:
	velocity.y = minf(velocity.y + GRAVITY * delta, 600.0)
	var h := _hero()
	match state:
		S.PATROL:
			_cd -= delta
			if patrol > 0.0:
				velocity.x = facing * SPEED
				var off := position.x - _home
				if (off > patrol and facing > 0) or (off < -patrol and facing < 0) or is_on_wall() or (is_on_floor() and not _ground_ahead()):
					facing = -facing
			else:
				velocity.x = 0.0
				if h:
					facing = 1 if h.global_position.x > global_position.x else -1
			if h and _cd <= 0.0 and _sees(h):
				state = S.AIM
				_t = TELEGRAPH
				facing = 1 if h.global_position.x > global_position.x else -1
				velocity.x = 0.0
				sprite.play("shoot")
				Sfx.play("printer_beep", 0.04, -4.0)
		S.AIM:
			velocity.x = 0.0
			_t -= delta
			_mat.set_shader_parameter("flash_color", Pal.NEON_R)
			_mat.set_shader_parameter("flash", 0.35 if int(_t * 20.0) % 2 == 0 else 0.0)
			if _t <= 0.0:
				_fire(h)
				state = S.SHOOT
				_t = 0.3
		S.SHOOT:
			velocity.x = 0.0
			_t -= delta
			if _t <= 0.0:
				state = S.PATROL
				_cd = COOLDOWN + randf() * 0.7
		S.STAGGER:
			velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
			_t -= delta
			if _t <= 0.0:
				state = S.PATROL
				_cd = maxf(_cd, 0.5)
		S.DEAD:
			velocity.x = 0.0
	move_and_slide()
	_touch(h)
	_animate(delta)


func _sees(h: Hero) -> bool:
	var d := h.global_position - global_position
	return absf(d.x) < SIGHT and absf(d.y) < 150.0 and absf(d.x) > 9.0


func _ground_ahead() -> bool:
	var from := global_position + Vector2(facing * 18, -6)
	var q := PhysicsRayQueryParameters2D.create(from, from + Vector2(0, 21), 1 | 2)
	return not get_world_2d().direct_space_state.intersect_ray(q).is_empty()


func _fire(h: Hero) -> void:
	var mouth := global_position + Vector2(facing * 21, -16)
	var dir := Vector2(facing, 0)
	if h:
		dir = (h.global_position + Vector2(0, -22) - mouth).normalized()
		if signf(dir.x) != facing:
			dir = Vector2(facing, 0)
		# limita o ângulo para não atirar "para trás"
		var ang := clampf(dir.angle_to(Vector2(facing, 0)), -0.7, 0.7)
		dir = Vector2(facing, 0).rotated(-ang)
	var p := PaperShot.new()
	p.position = mouth
	p.velocity = dir * PaperShot.SPEED
	p.shooter = self
	get_parent().add_child(p)
	Sfx.play("paper", 0.1)
	_mat.set_shader_parameter("flash", 0.0)


func _touch(h: Hero) -> void:
	if h == null or state == S.DEAD:
		return
	if h.hurt_rect().intersects(hurt_rect().grow(-2)):
		h.hurt(1, global_position.x)


func hurt_rect() -> Rect2:
	return Rect2(global_position + Vector2(-16, -27), Vector2(33, 27))


func take_hit(dmg: int, kb: Vector2, _kind: String, _source: Node) -> bool:
	if state == S.DEAD:
		return false
	hp -= dmg
	_mat.set_shader_parameter("flash_color", Pal.WHITE)
	_mat.set_shader_parameter("flash", 1.0)
	Fx.paper_bits(global_position + Vector2(0, -18), 5)
	if hp <= 0:
		_die(kb)
		return true
	state = S.STAGGER
	_t = 0.32
	velocity = Vector2(kb.x * 0.7, minf(kb.y * 0.5, -90.0))
	if kb.x != 0.0:
		facing = -int(signf(kb.x))
	return true


func _die(kb: Vector2) -> void:
	state = S.DEAD
	remove_from_group("hittable")
	remove_from_group("enemy")
	velocity = Vector2(kb.x * 0.6, -225.0)
	Sfx.play("printer_die", 0.05)
	Game.shake(4.0, 0.2)
	Fx.paper_bits(global_position + Vector2(0, -18), 26)
	Fx.toner(global_position + Vector2(0, -15), 16)
	Fx.word(global_position + Vector2(0, -51), "OFFLINE", Pal.NEON_G)
	if counts:
		Game.printer_down()
	else:
		Game.stats["kills"] = int(Game.stats["kills"]) + 1
	died.emit()
	var tw := create_tween()
	tw.tween_interval(0.35)
	tw.tween_property(self, "modulate:a", 0.0, 0.25)
	tw.tween_callback(queue_free)


func _animate(delta: float) -> void:
	sprite.flip_h = facing < 0
	var f := float(_mat.get_shader_parameter("flash"))
	if state != S.AIM and f > 0.0:
		_mat.set_shader_parameter("flash", maxf(f - delta * 8.0, 0.0))
	match state:
		S.STAGGER, S.DEAD:
			if sprite.animation != "hurt":
				sprite.play("hurt")
		S.AIM, S.SHOOT:
			pass
		_:
			var a := "walk" if absf(velocity.x) > 5.0 else "idle"
			if sprite.animation != a:
				sprite.play(a)
