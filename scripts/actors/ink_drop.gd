class_name InkDrop
extends Node2D
## Gota de toner que cai do teto (ataque do chefe). Antes de cair, pisca uma marca no chão;
## depois vira uma poça que machuca por um tempo.

const CEIL := 51.0

var floor_y := 360.0
var delay := 0.6
var state := 0          # 0 aviso, 1 caindo, 2 poça
var _y := CEIL
var _vy := 0.0
var _t := 0.0


func _ready() -> void:
	z_index = 15


func _physics_process(delta: float) -> void:
	_t += delta
	var h := Game.hero
	match state:
		0:
			if _t >= delay:
				state = 1
				_t = 0.0
		1:
			_vy += 1350.0 * delta
			_y += _vy * delta
			if h and is_instance_valid(h) and h.hurt_rect().has_point(Vector2(global_position.x, _y)):
				h.hurt(1, global_position.x)
			if _y >= floor_y:
				_y = floor_y
				state = 2
				_t = 0.0
				Sfx.play("ink", 0.15, -6.0)
				Fx.toner(Vector2(global_position.x, floor_y - 3), 10)
		2:
			if h and is_instance_valid(h) and absf(h.global_position.x - global_position.x) < 12.0 and absf(h.global_position.y - floor_y) < 5.0:
				h.hurt(1, global_position.x)
			if _t > 1.8:
				queue_free()
	queue_redraw()


func _draw() -> void:
	match state:
		0:
			var blink := int(_t * 14.0) % 2 == 0
			var col := Color(Pal.NEON_R, 0.9 if blink else 0.35)
			draw_rect(Rect2(-9, floor_y - 2, 18, 2), col)
			draw_rect(Rect2(-2, floor_y - 7, 4, 3), col)
			var grow := clampf(_t / delay, 0.0, 1.0) * 5.0
			draw_rect(Rect2(-2, CEIL, 4, 1 + grow), Pal.INK)
		1:
			draw_rect(Rect2(-2, _y - 9, 5, 9), Pal.INK)
			draw_rect(Rect2(-1, _y - 14, 3, 5), Color(Pal.INK, 0.5))
			draw_rect(Rect2(0, _y - 7, 1, 2), Color("4ad0ff"))
		2:
			var a := clampf((1.8 - _t) / 0.4, 0.0, 1.0)
			draw_rect(Rect2(-11, floor_y - 3, 22, 3), Color(Pal.INK, a))
			draw_rect(Rect2(-6, floor_y - 4, 12, 1), Color(Pal.INK, a))
			draw_rect(Rect2(-4, floor_y - 4, 3, 1), Color(Color("4ad0ff"), a * 0.8))
