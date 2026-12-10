class_name Smear
extends Node2D
## Rastro do golpe do notebook (um formato por golpe) e estrelas de impacto.

var kind := "atk1"
var color := Color.WHITE
var dur := 0.16
var t := 0.0

# centro, raio, ângulo inicial, ângulo final (graus), largura
const ARCS := {
	"atk1": [Vector2(6, -16), 17.0, -120.0, 35.0, 4.0],
	"atk2": [Vector2(10, -16), 19.0, 70.0, -105.0, 4.0],
	"atk3": [Vector2(10, -14), 23.0, -150.0, 75.0, 6.0],
	"air": [Vector2(0, -16), 18.0, -20.0, 340.0, 3.0],
}


func _ready() -> void:
	z_index = 30
	if kind == "atk3":
		dur = 0.2
	elif kind == "air":
		dur = 0.22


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
			var r := (6.0 if kind == "impact" else 11.0) * (0.6 + k)
			var a := 1.0 - k
			draw_line(Vector2(-r, 0), Vector2(r, 0), Color(Pal.WHITE, a), 2.0)
			draw_line(Vector2(0, -r), Vector2(0, r), Color(Pal.WHITE, a), 2.0)
			draw_line(Vector2(-r, -r) * 0.6, Vector2(r, r) * 0.6, Color(color, a), 1.0)
			draw_line(Vector2(r, -r) * 0.6, Vector2(-r, r) * 0.6, Color(color, a), 1.0)
			draw_circle(Vector2.ZERO, r * 0.35 * (1.0 - k), Color(Pal.WHITE, a))
		"ring":
			draw_arc(Vector2.ZERO, 4.0 + k * 26.0, 0.0, TAU, 24, Color(color, 1.0 - k), 2.0)
		_:
			var d: Array = ARCS.get(kind, ARCS["atk1"])
			var ctr: Vector2 = d[0]
			var r: float = d[1]
			var a0 := deg_to_rad(float(d[2]))
			var a1 := deg_to_rad(float(d[3]))
			var sweep := clampf(k / 0.35, 0.0, 1.0)
			var tail := clampf((k - 0.35) / 0.65, 0.0, 1.0)
			var start := lerpf(a0, a1, tail * 0.9)
			var stop := lerpf(a0, a1, sweep)
			var w: float = d[4] * (1.0 - tail * 0.7)
			draw_arc(ctr, r, start, stop, 20, Color(color, 0.85), w)
			draw_arc(ctr, r - w * 0.25, start, stop, 20, Color(Pal.WHITE, 0.9 * (1.0 - tail)), maxf(w * 0.35, 1.0))
			if kind == "atk3" and k > 0.4:
				# onda de choque no chão
				var gw := 10.0 + (k - 0.4) * 60.0
				draw_line(Vector2(14, 0), Vector2(14 + gw, 0), Color(color, 1.0 - k), 2.0)
				draw_line(Vector2(14, -1), Vector2(14 + gw * 0.6, -1), Color(Pal.WHITE, 1.0 - k), 1.0)
