class_name Debris
extends Node2D
## Partículas em pixel (quadradinhos nítidos), com gravidade e esmaecimento.

var parts: Array = []


func _ready() -> void:
	z_index = 40


func _process(delta: float) -> void:
	for i in range(parts.size() - 1, -1, -1):
		var p: Dictionary = parts[i]
		p["life"] = float(p["life"]) - delta
		if float(p["life"]) <= 0.0:
			parts.remove_at(i)
			continue
		var v: Vector2 = p["v"]
		v.y += float(p["g"]) * delta
		v *= 1.0 - 1.5 * delta
		p["v"] = v
		p["p"] = (p["p"] as Vector2) + v * delta
	if parts.is_empty():
		queue_free()
	queue_redraw()


func _draw() -> void:
	for p: Dictionary in parts:
		var c: Color = p["c"]
		var k := clampf(float(p["life"]) / float(p["max"]) * 1.6, 0.0, 1.0)
		var s: int = p["s"]
		draw_rect(Rect2((p["p"] as Vector2).round(), Vector2(s, s)), Color(c, c.a * k))
