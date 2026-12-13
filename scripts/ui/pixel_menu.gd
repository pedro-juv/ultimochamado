class_name PixelMenu
extends RefCounted
## Lista de opções em pixel art, usada na tela de título e na pausa.
## Setas/W/S ou D-pad escolhem, Enter/J/A confirma, A/D (ou setas) mudam valores, e o mouse
## também funciona (passar por cima escolhe, clicar confirma).
##
## Cada item é um dicionário:
##   {"id": "play", "label": "JOGAR"}                                   botão
##   {"id": "music", "label": "MÚSICA", "slider": Callable}             valor 0..10 (Callable devolve int)
##   {"id": "fx", "label": "TREMOR DE TELA", "toggle": Callable}        sim/não (Callable devolve bool)

const ROW := 24
const SCALE := 2

var items: Array = []
var index := 0
var _rects: Array[Rect2] = []
var _last_mouse := Vector2(-1, -1)
var _mouse_was_down := false


func _init(list: Array) -> void:
	items = list


func selected_id() -> String:
	return str(items[index]["id"])


func select(id: String) -> void:
	for i in items.size():
		if items[i]["id"] == id:
			index = i


## Lê a entrada deste quadro. Devolve {} ou {"id": ..., "dir": 0 (confirmar) | -1 | 1 (mudar valor)}.
func poll(canvas: CanvasItem) -> Dictionary:
	if Input.is_action_just_pressed("menu_up"):
		_move(-1)
	elif Input.is_action_just_pressed("menu_down"):
		_move(1)
	var it: Dictionary = items[index]
	var adjustable := it.has("slider") or it.has("toggle")
	if adjustable and Input.is_action_just_pressed("left"):
		return {"id": it["id"], "dir": -1}
	if adjustable and Input.is_action_just_pressed("right"):
		return {"id": it["id"], "dir": 1}
	if Input.is_action_just_pressed("accept") and not Input.is_key_pressed(KEY_ALT):
		return {"id": it["id"], "dir": 1 if adjustable else 0}
	# mouse: só troca a seleção quando ele realmente se mexe, para não brigar com o teclado
	var m := canvas.get_local_mouse_position()
	var hover := -1
	for i in _rects.size():
		if _rects[i].has_point(m):
			hover = i
	if m != _last_mouse and hover >= 0 and hover != index:
		index = hover
		Sfx.play("ui", 0.02, -8.0)
	_last_mouse = m
	var down := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	var clicked := down and not _mouse_was_down
	_mouse_was_down = down
	if clicked and hover >= 0:
		index = hover
		it = items[index]
		return {"id": it["id"], "dir": 1 if (it.has("slider") or it.has("toggle")) else 0}
	return {}


func _move(step: int) -> void:
	index = wrapi(index + step, 0, items.size())
	Sfx.play("ui", 0.02, -8.0)


## Desenha a lista centralizada em `center_x`, começando em `top`. Itens com valor ficam em duas
## colunas (nome à esquerda, valor à direita); botões ficam centralizados.
func draw(ci: CanvasItem, center_x: float, top: float, t: float, accent: Color = Pal.NEON_C) -> void:
	_rects.clear()
	var widest := 0
	var two_cols := false
	for it: Dictionary in items:
		widest = maxi(widest, _row_width(it))
		two_cols = two_cols or it.has("slider") or it.has("toggle")
	var box_w := float(widest + 72)
	if two_cols:
		box_w = maxf(box_w, 380.0)
	var shadow := Color(0, 0, 0, 0.9)
	for i in items.size():
		var it: Dictionary = items[i]
		var y := top + i * ROW
		var sel := i == index
		var r := Rect2(roundf(center_x - box_w / 2.0), y - 5, box_w, ROW - 3)
		_rects.append(r)
		if sel:
			var pulse := 0.5 + 0.5 * sin(t * 6.0)
			ci.draw_rect(r, Color(accent, 0.12 + 0.06 * pulse))
			ci.draw_rect(r, Color(accent, 0.55), false, 1.0)
			var nudge := 1.0 if pulse > 0.5 else 0.0
			PixelFont.draw(ci, ">", Vector2(r.position.x + 8 + nudge, y), accent, SCALE, shadow)
			PixelFont.draw(ci, "<", Vector2(r.end.x - 20 - nudge, y), accent, SCALE, shadow)
		var col := Pal.WHITE if sel else Color(0.62, 0.62, 0.78)
		var label := str(it["label"])
		var value_right := r.end.x - 32
		if it.has("slider"):
			PixelFont.draw(ci, label, Vector2(r.position.x + 32, y), col, SCALE, shadow)
			var v: int = (it["slider"] as Callable).call()
			var x0 := value_right - 78
			for k in 10:
				var cell := Rect2(x0 + k * 8, y + 2, 6, 10)
				ci.draw_rect(cell, (accent if sel else Pal.GREY) if k < v else Color(1, 1, 1, 0.12))
		elif it.has("toggle"):
			PixelFont.draw(ci, label, Vector2(r.position.x + 32, y), col, SCALE, shadow)
			var b: bool = (it["toggle"] as Callable).call()
			var word := "SIM" if b else "NÃO"
			var wc := (Pal.NEON_G if b else Pal.NEON_R) if sel else col
			PixelFont.draw(ci, word, Vector2(value_right - PixelFont.width(word, SCALE), y), wc, SCALE, shadow)
		else:
			PixelFont.draw(ci, label, Vector2(roundf(center_x - PixelFont.width(label, SCALE) / 2.0), y), col, SCALE, shadow)


func _row_width(it: Dictionary) -> int:
	var w := PixelFont.width(str(it["label"]), SCALE)
	if it.has("slider"):
		w += 16 + 78
	elif it.has("toggle"):
		w += 16 + PixelFont.width("NÃO", SCALE)
	return w
