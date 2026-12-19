class_name Hero
extends CharacterBody2D
## O técnico de TI. Sem armas: bate com o notebook.
## Combo no chão: CTRL (pancada lateral) > ALT (gancho que abre e fecha a tampa) > DEL (golpe
## com as duas mãos de cima para baixo). No ar: giro de 360 graus. Esquiva com invencibilidade.
## Acertar uma folha de papel com o golpe rebate a folha de volta.
## Segurando baixo no chão, sem direção, ele para e agacha (só visual: a hitbox não muda).

const RUN := 202.0
const ACCEL := 1650.0
const FRICTION := 2100.0
const AIR_ACCEL := 1275.0
const GRAVITY := 1425.0
const JUMP_V := -495.0
const MAX_FALL := 570.0
const COYOTE := 0.1
const BUFFER := 0.12
const DASH_SPEED := 495.0
const DASH_TIME := 0.17
const DASH_CD := 0.38
const MAX_HP := 5
const INV_TIME := 1.0

enum S { NORMAL, ATTACK, DASH, HURT, DEAD }

## Cada golpe tem animação, janela ativa (on/off), caixa de acerto, empurrão e peso próprios.
## Caixas medidas nos quadros da folha v4 (sprites/protagonista); a janela do DEL cai no quadro da rajada.
const ATTACKS := {
	"atk1": {"dur": 0.27, "on": 0.07, "off": 0.17, "box": Rect2(-4, -56, 60, 54), "dmg": 1, "kb": Vector2(225, -60), "stop": 0.05, "shake": 2.0, "frames": 5, "sfx": "swing1", "word": "CTRL", "color": Color("2de2e6")},
	"atk2": {"dur": 0.31, "on": 0.09, "off": 0.21, "box": Rect2(0, -62, 38, 60), "dmg": 1, "kb": Vector2(135, -315), "stop": 0.06, "shake": 2.5, "frames": 5, "sfx": "swing2", "word": "ALT", "color": Color("ff3caa")},
	"atk3": {"dur": 0.44, "on": 0.27, "off": 0.38, "box": Rect2(4, -62, 50, 62), "dmg": 2, "kb": Vector2(420, -195), "lunge": 70.0, "stop": 0.11, "shake": 5.0, "frames": 5, "sfx": "swing3", "word": "DEL", "color": Color("ffd23f")},
	"air": {"dur": 0.3, "on": 0.03, "off": 0.24, "box": Rect2(-30, -54, 74, 54), "dmg": 1, "kb": Vector2(210, -120), "stop": 0.05, "shake": 2.0, "frames": 4, "sfx": "swing_air", "word": "", "color": Color("b388ff")},
}
const NEXT := {"atk1": "atk2", "atk2": "atk3"}

var hp := MAX_HP
var state := S.NORMAL
var facing := 1
var input_enabled := true
var attack := ""
var atk_t := 0.0
var combo := 0
var crouching := false
var anims_seen: Dictionary = {}   # usado pelos testes

var _queued := false
var _hit_list: Array = []
var _landed := false
var _slash_done := false
var _dash_t := 0.0
var _dash_cd := 0.0
var _air_dash := true
var _air_hop := true
var _coyote := 0.0
var _buffer := 0.0
var _inv := 0.0
var invincible := false   ## modo de teste: não leva dano e não pisca
var _hurt_t := 0.0
var _drop_t := 0.0
var _ghost_t := 0.0
var _combo_t := 0.0
var _was_floor := true
var sprite: AnimatedSprite2D
var _mat: ShaderMaterial


func _ready() -> void:
	add_to_group("hero")
	collision_layer = 4
	collision_mask = 1 | 2
	floor_snap_length = 5.0
	var shape := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(14, 40)
	shape.shape = r
	shape.position = Vector2(0, -20)
	add_child(shape)
	sprite = AnimatedSprite2D.new()
	sprite.centered = false
	# sprites em PNG (sprites/protagonista); os quadros dos golpes já trazem o rastro desenhado
	sprite.sprite_frames = ProtagonistArt.frames()
	sprite.offset = ProtagonistArt.offset()
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://shaders/flash.gdshader")
	_mat.set_shader_parameter("flash", 0.0)
	sprite.material = _mat
	add_child(sprite)
	sprite.play("idle")
	z_index = 10


# ------------------------------------------------------------------ entrada

func _axis() -> float:
	return Input.get_axis("left", "right") if input_enabled else 0.0


func _pressed(action: String) -> bool:
	return input_enabled and Input.is_action_just_pressed(action)


func _held(action: String) -> bool:
	return input_enabled and Input.is_action_pressed(action)


# ------------------------------------------------------------------ física

func _physics_process(delta: float) -> void:
	_tick(delta)
	crouching = false
	match state:
		S.DEAD:
			_gravity(delta)
			velocity.x = move_toward(velocity.x, 0.0, 600.0 * delta)
		S.HURT:
			_gravity(delta)
			velocity.x = move_toward(velocity.x, 0.0, 750.0 * delta)
			if _hurt_t <= 0.0:
				state = S.NORMAL
		S.DASH:
			_dash_process(delta)
		S.ATTACK:
			_attack_process(delta)
		_:
			_normal_process(delta)
	move_and_slide()
	_after_move()
	_animate()


func _gravity(delta: float, mult: float = 1.0) -> void:
	velocity.y = minf(velocity.y + GRAVITY * mult * delta, MAX_FALL)


func _normal_process(delta: float) -> void:
	var on_floor := is_on_floor()
	var ax := _axis()
	crouching = on_floor and _held("down") and absf(ax) < 0.2
	if crouching:
		velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
	else:
		if absf(ax) > 0.2:
			facing = 1 if ax > 0.0 else -1
		var acc := ACCEL if on_floor else AIR_ACCEL
		if absf(ax) < 0.2 and on_floor:
			acc = FRICTION
		velocity.x = move_toward(velocity.x, ax * RUN, acc * delta)
	_gravity(delta)
	_jump_logic(on_floor, delta)
	if _pressed("attack"):
		start_attack("atk1" if on_floor else "air")
	elif _pressed("dash"):
		start_dash()
	# pulo, golpe ou esquiva cancelam o agachar no mesmo quadro
	if state != S.NORMAL or velocity.y < 0.0:
		crouching = false


func _jump_logic(on_floor: bool, delta: float) -> void:
	if _pressed("jump"):
		_buffer = BUFFER
	if on_floor:
		_coyote = COYOTE
		_air_dash = true
		_air_hop = true
	if _buffer > 0.0:
		if _held("down") and on_floor and _on_platform():
			_buffer = 0.0
			set_collision_mask_value(2, false)
			_drop_t = 0.22
			position.y += 3.0
		elif _coyote > 0.0:
			_buffer = 0.0
			_coyote = 0.0
			velocity.y = JUMP_V
			Sfx.play("jump", 0.08)
			Fx.dust(global_position, 4)
			sprite.scale = Vector2(0.8, 1.2)
	if velocity.y < 0.0 and not _held("jump"):
		velocity.y += GRAVITY * 1.3 * delta


func _on_platform() -> bool:
	var q := PhysicsRayQueryParameters2D.create(global_position + Vector2(0, -3), global_position + Vector2(0, 9), 2)
	return not get_world_2d().direct_space_state.intersect_ray(q).is_empty()


func _after_move() -> void:
	var on_floor := is_on_floor()
	if on_floor and not _was_floor and state != S.DEAD:
		Sfx.play("land", 0.1, -4.0)
		Fx.dust(global_position, 5)
		sprite.scale = Vector2(1.25, 0.8)
	_was_floor = on_floor


func _tick(delta: float) -> void:
	_coyote = maxf(_coyote - delta, 0.0)
	_buffer = maxf(_buffer - delta, 0.0)
	_dash_cd = maxf(_dash_cd - delta, 0.0)
	_hurt_t = maxf(_hurt_t - delta, 0.0)
	if _drop_t > 0.0:
		_drop_t -= delta
		if _drop_t <= 0.0:
			set_collision_mask_value(2, true)
	if _inv > 0.0:
		_inv -= delta
		sprite.visible = int(_inv * 18.0) % 2 == 0 or _inv <= 0.0
	else:
		sprite.visible = true
	if _combo_t > 0.0:
		_combo_t -= delta
		if _combo_t <= 0.0 and combo > 0:
			combo = 0
			Game.combo_changed.emit(0)
	_mat.set_shader_parameter("flash", maxf(float(_mat.get_shader_parameter("flash")) - delta * 8.0, 0.0))


# ------------------------------------------------------------------ golpes

func start_attack(name: String) -> void:
	state = S.ATTACK
	attack = name
	atk_t = 0.0
	_queued = false
	_hit_list.clear()
	_landed = false
	_slash_done = false
	anims_seen[name] = true
	var ax := _axis()
	if absf(ax) > 0.2:
		facing = 1 if ax > 0.0 else -1
	Sfx.play(str(ATTACKS[name]["sfx"]), 0.07)
	if name == "air" and _air_hop:
		_air_hop = false
		velocity.y = minf(velocity.y, -165.0)


func _attack_process(delta: float) -> void:
	var a: Dictionary = ATTACKS[attack]
	var dur: float = a["dur"]
	var on: float = a["on"]
	var off: float = a["off"]
	atk_t += delta
	if attack == "air":
		_gravity(delta, 0.55)
		velocity.x = move_toward(velocity.x, _axis() * RUN * 0.85, AIR_ACCEL * delta)
		if is_on_floor() and atk_t > off:
			_end_attack()
			return
	else:
		# no chão o herói fica parado enquanto golpeia; só o DEL tem um avanço sutil (~13 px)
		var lunge: float = a.get("lunge", 0.0)
		velocity.x = facing * lunge * (1.0 - atk_t / off) if atk_t < off else 0.0
		_gravity(delta)
	if atk_t >= on and not _slash_done:
		_slash_done = true
	if atk_t >= on and atk_t <= off:
		_do_hits(a)
	if _pressed("attack") and atk_t > on * 0.5:
		_queued = true
	if _pressed("dash") and atk_t > off:
		start_dash()
		return
	# encadeia o próximo golpe assim que o atual sai da janela ativa
	if _queued and atk_t >= off + 0.03:
		if NEXT.has(attack) and is_on_floor():
			start_attack(NEXT[attack])
			return
		if attack == "air" and atk_t >= dur:
			start_attack("atk1" if is_on_floor() else "air")
			return
	if atk_t >= dur:
		_end_attack()


func _end_attack() -> void:
	state = S.NORMAL
	attack = ""


func hit_box(a: Dictionary) -> Rect2:
	var r: Rect2 = a["box"]
	var x := r.position.x if facing > 0 else -r.position.x - r.size.x
	return Rect2(global_position + Vector2(x, r.position.y), r.size)


func _do_hits(a: Dictionary) -> void:
	var box := hit_box(a)
	for n in get_tree().get_nodes_in_group("hittable"):
		if _hit_list.has(n) or not is_instance_valid(n) or not n.has_method("hurt_rect"):
			continue
		var r: Rect2 = n.hurt_rect()
		if not box.intersects(r):
			continue
		_hit_list.append(n)
		var kb: Vector2 = a["kb"]
		kb.x *= facing
		if n.take_hit(int(a["dmg"]), kb, attack, self):
			_on_landed(a, r.get_center().lerp(box.get_center(), 0.4))


func _on_landed(a: Dictionary, at: Vector2) -> void:
	var heavy := attack == "atk3"
	Game.hitstop(float(a["stop"]))
	Game.shake(float(a["shake"]), 0.16 if heavy else 0.1)
	Game.pulse(4.0 if heavy else 2.0)
	Sfx.play("hit_heavy" if heavy else "hit", 0.08)
	Fx.impact(at, a["color"], heavy)
	combo += 1
	_combo_t = 1.6
	Game.register_hit(combo)
	if not _landed and str(a["word"]) != "":
		Fx.word(at + Vector2(0, -24), str(a["word"]), a["color"], heavy)
	if heavy and not _landed:
		Fx.keycaps(at)
		Sfx.play("keys", 0.05)
	_landed = true


# ------------------------------------------------------------------ esquiva

func start_dash() -> void:
	if _dash_cd > 0.0:
		return
	if not is_on_floor():
		if not _air_dash:
			return
		_air_dash = false
	var ax := _axis()
	if absf(ax) > 0.2:
		facing = 1 if ax > 0.0 else -1
	state = S.DASH
	attack = ""
	_dash_t = DASH_TIME
	_dash_cd = DASH_CD
	_ghost_t = 0.0
	velocity = Vector2(facing * DASH_SPEED, 0.0)
	anims_seen["dash"] = true
	Sfx.play("dash", 0.08)
	Fx.dust(global_position, 6)


func _dash_process(delta: float) -> void:
	_dash_t -= delta
	velocity = Vector2(facing * DASH_SPEED, 0.0)
	_ghost_t -= delta
	if _ghost_t <= 0.0:
		_ghost_t = 0.025
		Fx.ghost(sprite, Pal.NEON_C if int(_dash_t * 100.0) % 2 == 0 else Pal.NEON_P)
	if _pressed("attack") and _dash_t < DASH_TIME * 0.6:
		velocity.x = facing * RUN
		start_attack("atk1" if is_on_floor() else "air")
		return
	if _dash_t <= 0.0:
		state = S.NORMAL
		velocity.x = facing * RUN


# ------------------------------------------------------------------ dano

func hurt_rect() -> Rect2:
	return Rect2(global_position + Vector2(-8, -42), Vector2(16, 42))


func is_invulnerable() -> bool:
	return invincible or state == S.DASH or state == S.DEAD or _inv > 0.0


func hurt(dmg: int, from_x: float) -> bool:
	if is_invulnerable():
		return false
	hp = maxi(hp - dmg, 0)
	Game.hp_changed.emit(hp, MAX_HP)
	if combo > 0:
		combo = 0
		Game.combo_changed.emit(0)
	Sfx.play("hurt")
	Game.shake(4.0, 0.25)
	Game.pulse(6.0)
	Game.hitstop(0.08)
	Game.flash_screen(Pal.NEON_R, 0.25)
	_mat.set_shader_parameter("flash", 1.0)
	Fx.sparks(global_position + Vector2(0, -28), Pal.NEON_R, 10)
	attack = ""
	if hp <= 0:
		die()
		return true
	state = S.HURT
	_hurt_t = 0.3
	_inv = INV_TIME
	var dir := signf(global_position.x - from_x)
	if dir == 0.0:
		dir = -facing
	velocity = Vector2(dir * 210.0, -255.0)
	return true


func die() -> void:
	if state == S.DEAD:
		return
	state = S.DEAD
	attack = ""
	velocity = Vector2(-facing * 90.0, -300.0)
	Sfx.play("bsod")
	Game.hero_died()


func is_dead() -> bool:
	return state == S.DEAD


func respawn(at: Vector2) -> void:
	global_position = at
	velocity = Vector2.ZERO
	hp = MAX_HP
	state = S.NORMAL
	attack = ""
	_inv = 1.2
	combo = 0
	Game.hp_changed.emit(hp, MAX_HP)
	Game.combo_changed.emit(0)


func heal_full() -> void:
	hp = MAX_HP
	Game.hp_changed.emit(hp, MAX_HP)


## Caiu no buraco: perde 1 de bateria e volta ao último ponto seguro.
func fall_out(at: Vector2) -> void:
	if state == S.DEAD:
		return
	hp = maxi(hp - 1, 0)
	Game.hp_changed.emit(hp, MAX_HP)
	Sfx.play("hurt")
	if hp <= 0:
		die()
		return
	global_position = at
	velocity = Vector2.ZERO
	state = S.NORMAL
	_inv = 1.0


# ------------------------------------------------------------------ animação

func _animate() -> void:
	sprite.flip_h = facing < 0
	var anim := "idle"
	var manual := -1
	match state:
		S.ATTACK:
			anim = attack
			var a: Dictionary = ATTACKS[attack]
			var n: int = sprite.sprite_frames.get_frame_count(anim)
			manual = mini(int(atk_t / float(a["dur"]) * n), n - 1)
		S.DASH:
			anim = "dash"
		S.HURT, S.DEAD:
			anim = "hurt"
			var sf := sprite.sprite_frames
			if state == S.DEAD and sf.has_animation("dead"):
				anim = "dead"
			elif not is_on_floor() and sf.has_animation("hurt_air"):
				anim = "hurt_air"
		_:
			if not is_on_floor():
				anim = "jump" if velocity.y < -30.0 else "fall"
			elif crouching:
				anim = "crouch"
			elif absf(velocity.x) > 22.0:
				anim = "run"
	if manual >= 0:
		if sprite.animation != anim:
			sprite.animation = anim
		sprite.frame = manual
		sprite.pause()
	else:
		# animação que não repete (pulo, dano, morte) para no último quadro;
		# com <anim>_loop (ex.: idle), a introdução toca uma vez e emenda no trecho que se repete
		var loop_name := anim + "_loop"
		if sprite.sprite_frames.has_animation(loop_name):
			if sprite.animation == anim and not sprite.is_playing():
				sprite.play(loop_name)
			elif sprite.animation != anim and sprite.animation != loop_name:
				sprite.play(anim)
		elif sprite.animation != anim or (not sprite.is_playing() and sprite.sprite_frames.get_animation_loop(anim)):
			sprite.play(anim)
		sprite.speed_scale = clampf(absf(velocity.x) / RUN, 0.6, 1.4) if anim == "run" else 1.0
	sprite.scale = sprite.scale.lerp(Vector2.ONE, 0.25)
