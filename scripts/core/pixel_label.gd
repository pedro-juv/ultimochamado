class_name PixelLabel
extends Node2D
## Texto em pixel art (fonte 5x7) com sombra e brilho opcional de néon.

var text := "":
	set(value):
		text = value
		queue_redraw()
var color := Color.WHITE:
	set(value):
		color = value
		queue_redraw()
var shadow := Color(0, 0, 0, 0.85)
var glow := Color(0, 0, 0, 0)
var px_scale := 1
var align := 0   # 0 esquerda, 1 centro, 2 direita


static func make(t: String, c: Color, s: int = 1, a: int = 0) -> PixelLabel:
	var label := PixelLabel.new()
	label.text = t
	label.color = c
	label.px_scale = s
	label.align = a
	return label


func _draw() -> void:
	var w := PixelFont.width(text, px_scale)
	var x := 0.0
	if align == 1:
		x = -floorf(w / 2.0)
	elif align == 2:
		x = -w
	if glow.a > 0.0:
		for d: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
			PixelFont.draw(self, text, Vector2(x, 0) + d, glow, px_scale)
	PixelFont.draw(self, text, Vector2(x, 0), color, px_scale, shadow)
