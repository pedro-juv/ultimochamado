class_name Smear
extends Node2D
## Estrelas de impacto e anel de onda. (O rastro dos golpes vem desenhado nos quadros do protagonista.)

var kind := "impact"
var color := Color.WHITE
var dur := 0.08
var t := 0.0


func _ready() -> void:
	z_index = 30


func _process(delta: float) -> void:
	t += delta
	if t >= dur:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var k := t / dur
	match kind:
		"impact", "impact_big":
			var r := (9.0 if kind == "impact" else 16.0) * (0.6 + k)
			var a := 1.0 - k
			draw_line(Vector2(-r, 0), Vector2(r, 0), Color(Pal.WHITE, a), 3.0)
			draw_line(Vector2(0, -r), Vector2(0, r), Color(Pal.WHITE, a), 3.0)
			draw_line(Vector2(-r, -r) * 0.6, Vector2(r, r) * 0.6, Color(color, a), 2.0)
			draw_line(Vector2(r, -r) * 0.6, Vector2(-r, r) * 0.6, Color(color, a), 2.0)
			draw_circle(Vector2.ZERO, r * 0.35 * (1.0 - k), Color(Pal.WHITE, a))
		"ring":
			draw_arc(Vector2.ZERO, 6.0 + k * 39.0, 0.0, TAU, 32, Color(color, 1.0 - k), 3.0)
