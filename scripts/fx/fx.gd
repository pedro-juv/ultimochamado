class_name Fx
extends RefCounted
## Efeitos visuais: rastro do golpe, faíscas, teclas voando, imagem residual da esquiva e textos.


static func parent() -> Node:
	return Game.fx_parent


static func debris(at: Vector2, colors: Array, n: int, speed: float, grav: float = 400.0, life: float = 0.5, dir: Vector2 = Vector2.UP, spread_deg: float = 180.0, size: int = 1) -> void:
	var p := parent()
	if p == null:
		return
	var d := Debris.new()
	d.position = at
	for i in n:
		var a := dir.angle() + deg_to_rad(randf_range(-spread_deg, spread_deg) * 0.5)
		var v := Vector2.RIGHT.rotated(a) * randf_range(speed * 0.35, speed)
		d.parts.append({"p": Vector2.ZERO, "v": v, "life": randf_range(life * 0.6, life), "max": life, "c": colors[i % colors.size()], "s": size, "g": grav})
	p.add_child(d)


static func sparks(at: Vector2, color: Color, n: int = 8, dir: Vector2 = Vector2.UP) -> void:
	debris(at, [Pal.WHITE, color, color], n, 255.0, 450.0, 0.3, dir, 140.0, 2)


static func dust(at: Vector2, n: int = 5) -> void:
	debris(at, [Color(0.75, 0.72, 0.85, 0.6)], n, 60.0, -15.0, 0.4, Vector2.UP, 160.0, 2)


static func keycaps(at: Vector2) -> void:
	debris(at, [Pal.WHITE, Pal.LAPTOP, Pal.LAPTOP_D, Pal.NEON_Y], 14, 210.0, 600.0, 0.8, Vector2.UP, 120.0, 2)


static func paper_bits(at: Vector2, n: int = 10) -> void:
	debris(at, [Pal.PAPER, Color("c9c6bb"), Pal.PAPER], n, 180.0, 240.0, 0.9, Vector2.UP, 200.0, 3)


static func toner(at: Vector2, n: int = 10) -> void:
	debris(at, [Pal.INK, Color("00a3e0"), Color("e6007e"), Color("ffd100")], n, 225.0, 750.0, 0.6, Vector2.UP, 160.0, 2)


static func slash(owner: Node2D, kind: String, facing: int, color: Color) -> void:
	var p := parent()
	if p == null:
		return
	var s := Smear.new()
	s.kind = kind
	s.color = color
	s.position = owner.global_position
	s.scale.x = facing
	p.add_child(s)


static func impact(at: Vector2, color: Color, big: bool = false) -> void:
	var p := parent()
	if p == null:
		return
	var s := Smear.new()
	s.kind = "impact_big" if big else "impact"
	s.color = color
	s.dur = 0.12 if big else 0.08
	s.position = at
	p.add_child(s)
	sparks(at, color, 10 if big else 6)


static func ring(at: Vector2, color: Color) -> void:
	var p := parent()
	if p == null:
		return
	var s := Smear.new()
	s.kind = "ring"
	s.color = color
	s.dur = 0.3
	s.position = at
	p.add_child(s)


static func word(at: Vector2, text: String, color: Color, big: bool = false) -> void:
	var p := parent()
	if p == null:
		return
	var label := PixelLabel.make(text, color, 2 if big else 1, 1)
	label.glow = Color(color, 0.35)
	label.position = at.round()
	label.z_index = 60
	p.add_child(label)
	var tw := label.create_tween()
	tw.tween_property(label, "position:y", label.position.y - 21.0, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(label, "modulate:a", 0.0, 0.3).set_delay(0.45)
	tw.tween_callback(label.queue_free)


static func ghost_sprite(sprite: Sprite2D, color: Color) -> void:
	var p := parent()
	if p == null or sprite == null:
		return
	var g := Sprite2D.new()
	g.texture = sprite.texture
	g.flip_h = sprite.flip_h
	g.flip_v = sprite.flip_v
	g.global_position = sprite.global_position
	g.modulate = Color(color, 0.5)
	p.add_child(g)
	var tw := g.create_tween()
	tw.tween_property(g, "modulate:a", 0.0, 0.15)
	tw.tween_callback(g.queue_free)


## Imagem residual (esquiva / investida), em ciano ou rosa.
static func ghost(sprite: AnimatedSprite2D, color: Color) -> void:
	var p := parent()
	if p == null or sprite == null:
		return
	var g := Sprite2D.new()
	g.texture = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	g.centered = false
	g.offset = sprite.offset
	g.flip_h = sprite.flip_h
	g.global_position = sprite.global_position
	g.modulate = Color(color, 0.55)
	g.z_index = 5
	p.add_child(g)
	var tw := g.create_tween()
	tw.tween_property(g, "modulate:a", 0.0, 0.22)
	tw.tween_callback(g.queue_free)
