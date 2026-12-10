class_name PaperShot
extends Node2D
## Folha de papel cuspida pelas impressoras. Um golpe do notebook rebate a folha
## na direção do inimigo mais próximo, e aí ela causa 3 de dano.

const SPEED := 150.0
const DEFLECT_SPEED := 330.0

var velocity := Vector2.ZERO
var friendly := false
var shooter: Node = null
var life := 3.0
var _sprite: Sprite2D
var _spin := 0.0


func _ready() -> void:
	add_to_group("hittable")
	add_to_group("paper")
	_sprite = Sprite2D.new()
	_sprite.texture = PrinterArt.paper_tex()
	add_child(_sprite)
	z_index = 20


func _physics_process(delta: float) -> void:
	position += velocity * delta
	life -= delta
	_spin += delta
	if _spin > 0.07:
		_spin = 0.0
		_sprite.flip_v = not _sprite.flip_v
		_sprite.flip_h = _sprite.flip_v != (velocity.x < 0.0)
	if life <= 0.0 or _in_wall():
		Fx.paper_bits(global_position, 5)
		queue_free()
		return
	if friendly:
		if int(life * 30.0) % 2 == 0:
			Fx.ghost_sprite(_sprite, Pal.NEON_C)
		for e in get_tree().get_nodes_in_group("enemy"):
			if is_instance_valid(e) and e.has_method("hurt_rect") and (e.hurt_rect() as Rect2).intersects(hurt_rect()):
				if e.take_hit(3, velocity.normalized() * 120.0, "paper", self):
					Fx.impact(global_position, Pal.NEON_C, true)
					Sfx.play("hit_heavy", 0.05)
					Game.hitstop(0.06)
					Game.shake(3.0)
				queue_free()
				return
	else:
		var h := Game.hero
		if h and is_instance_valid(h) and h.hurt_rect().intersects(hurt_rect()):
			if h.hurt(1, global_position.x - velocity.x):
				Fx.paper_bits(global_position, 6)
				queue_free()


func _in_wall() -> bool:
	var q := PhysicsPointQueryParameters2D.new()
	q.position = global_position
	q.collision_mask = 1
	return not get_world_2d().direct_space_state.intersect_point(q, 1).is_empty()


func hurt_rect() -> Rect2:
	return Rect2(global_position - Vector2(6, 5), Vector2(12, 10))


func take_hit(_dmg: int, kb: Vector2, _kind: String, _source: Node) -> bool:
	if friendly:
		return false
	friendly = true
	remove_from_group("hittable")
	_sprite.texture = PrinterArt.paper_tex(true)
	var target: Node2D = null
	if is_instance_valid(shooter) and shooter.is_in_group("enemy"):
		target = shooter
	if target == null:
		var best := 400.0
		for e in get_tree().get_nodes_in_group("enemy"):
			var d := (e as Node2D).global_position.distance_to(global_position)
			if d < best:
				best = d
				target = e
	var dir := Vector2(signf(kb.x) if kb.x != 0.0 else -signf(velocity.x), 0.0)
	if target:
		var tr: Rect2 = target.hurt_rect()
		dir = (tr.get_center() - global_position).normalized()
	velocity = dir * DEFLECT_SPEED
	life = 2.0
	Game.stats["deflects"] = int(Game.stats["deflects"]) + 1
	Sfx.play("deflect", 0.04)
	Fx.ring(global_position, Pal.NEON_C)
	Fx.word(global_position + Vector2(0, -12), "REBATIDO!", Pal.NEON_C)
	Game.hitstop(0.08)
	Game.pulse(3.0)
	return true
