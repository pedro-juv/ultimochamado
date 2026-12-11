class_name Smear
extends Node2D
## Rastro do golpe do notebook (um formato por golpe) e estrelas de impacto.

var kind := "atk1"
var color := Color.WHITE
var dur := 0.16
var t := 0.0

# centro, raio, ângulo inicial, ângulo final (graus), largura
const ARCS := {
	"atk1": [Vector2(9, -24), 26.0, -120.0, 35.0, 6.0],
	"atk2": [Vector2(15, -24), 28.0, 70.0, -105.0, 6.0],
	"atk3": [Vector2(15, -21), 34.0, -150.0, 75.0, 9.0],
	"air": [Vector2(0, -24), 27.0, -20.0, 340.0, 5.0],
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
			var r := (9.0 if kind == "impact" else 16.0) * (0.6 + k)
			var a := 1.0 - k
			draw_line(Vector2(-r, 0), Vector2(r, 0), Color(Pal.WHITE, a), 3.0)
			draw_line(Vector2(0, -r), Vector2(0, r), Color(Pal.WHITE, a), 3.0)
			draw_line(Vector2(-r, -r) * 0.6, Vector2(r, r) * 0.6, Color(color, a), 2.0)
			draw_line(Vector2(r, -r) * 0.6, Vector2(-r, r) * 0.6, Color(color, a), 2.0)
			draw_circle(Vector2.ZERO, r * 0.35 * (1.0 - k), Color(Pal.WHITE, a))
		"ring":
			draw_arc(Vector2.ZERO, 6.0 + k * 39.0, 0.0, TAU, 32, Color(color, 1.0 - k), 3.0)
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
				var gw := 15.0 + (k - 0.4) * 90.0
				draw_line(Vector2(21, 0), Vector2(21 + gw, 0), Color(color, 1.0 - k), 3.0)
				draw_line(Vector2(21, -1), Vector2(21 + gw * 0.6, -1), Color(Pal.WHITE, 1.0 - k), 1.0)
