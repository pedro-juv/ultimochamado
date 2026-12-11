class_name Hud
extends CanvasLayer
## HUD em pixel art: bateria (vida), combo, painel do chamado, avisos, faixa de título,
## barra do chefe, tela azul (morte) e pausa.

const W := 640
const H := 360

var hp := Hero.MAX_HP
var max_hp := Hero.MAX_HP
var combo := 0
var _combo_pop := 0.0
var _toasts: Array = []
var _banner: Dictionary = {}
var _boss: Dictionary = {}
var _bsod := false
var _bsod_t := 0.0
var _hp_flash := 0.0
var _t := 0.0
var _c: Node2D


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_c = Node2D.new()
	add_child(_c)
	_c.draw.connect(_draw_hud)
	Game.hp_changed.connect(func(v: int, m: int) -> void:
		if v < hp:
			_hp_flash = 0.5
		hp = v
		max_hp = m)
	Game.combo_changed.connect(func(n: int) -> void:
		combo = n
		if n >= 2:
			_combo_pop = 0.15)
	Game.toast.connect(func(text: String, color: Color) -> void:
		_toasts.append({"text": text, "color": color, "t": 3.0})
		if _toasts.size() > 3:
			_toasts.pop_front())
	Game.banner.connect(func(title: String, sub: String, color: Color) -> void:
		_banner = {"title": title, "sub": sub, "color": color, "t": 2.8})
	Game.boss_bar.connect(func(n: String, v: int, m: int) -> void:
		var prev: int = _boss.get("hp", m)
		_boss = {"name": n, "hp": v, "max": m, "shown": float(_boss.get("shown", float(m))), "hit": 0.25 if v < prev else 0.0})
	Game.mission_changed.connect(_c.queue_redraw)


func set_bsod(on: bool) -> void:
	_bsod = on
	_bsod_t = 0.0


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.001)
	_t += real
	_combo_pop = maxf(_combo_pop - real, 0.0)
	_hp_flash = maxf(_hp_flash - real, 0.0)
	_bsod_t += real
	for i in range(_toasts.size() - 1, -1, -1):
		_toasts[i]["t"] = float(_toasts[i]["t"]) - real
		if float(_toasts[i]["t"]) <= 0.0:
			_toasts.remove_at(i)
	if not _banner.is_empty():
		_banner["t"] = float(_banner["t"]) - real
		if float(_banner["t"]) <= 0.0:
			_banner = {}
	if not _boss.is_empty():
		_boss["shown"] = move_toward(float(_boss["shown"]), float(_boss["hp"]), real * 12.0)
		_boss["hit"] = maxf(float(_boss["hit"]) - real, 0.0)
	_c.queue_redraw()


func _txt(text: String, pos: Vector2, color: Color, s: int = 1, align: int = 0) -> void:
	var x := pos.x
	var w := PixelFont.width(text, s)
	if align == 1:
		x -= floorf(w / 2.0)
	elif align == 2:
		x -= w
	PixelFont.draw(_c, text, Vector2(x, pos.y).round(), color, s, Color(0, 0, 0, 0.9))


func _panel(r: Rect2, border: Color) -> void:
	_c.draw_rect(r, Color(0.03, 0.02, 0.07, 0.78))
	_c.draw_rect(r, Color(border, 0.7), false, 1.0)
	_c.draw_rect(Rect2(r.position + Vector2(0, -1), Vector2(6, 1)), border)


func _draw_hud() -> void:
	if _bsod:
		_draw_bsod()
		return
	_draw_battery()
	_draw_combo()
	_draw_ticket()
	_draw_boss()
	_draw_prompt()
	_draw_toasts()
	_draw_banner()
	if get_tree().paused:
		_c.draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, 0.6))
		_txt("PAUSADO", Vector2(W / 2.0, 146), Pal.NEON_C, 4, 1)
		_txt("ESC: VOLTAR AO JOGO", Vector2(W / 2.0, 190), Pal.WHITE, 1, 1)


func _draw_battery() -> void:
	_txt("BATERIA", Vector2(10, 9), Pal.NEON_G if hp > 2 else Pal.NEON_R)
	var x := 10.0
	var y := 19.0
	var shake := Vector2(randf_range(-1, 1), randf_range(-1, 1)).round() if _hp_flash > 0.0 else Vector2.ZERO
	var body := Rect2(Vector2(x, y) + shake, Vector2(8 + max_hp * 7, 11))
	_c.draw_rect(body.grow(1), Pal.OUT)
	_c.draw_rect(body, Color("1b1830"))
	_c.draw_rect(body, Pal.WHITE if _hp_flash > 0.0 else Color("8b84c0"), false, 1.0)
	_c.draw_rect(Rect2(body.end.x, y + 3 + shake.y, 3, 5), Color("8b84c0"))
	var col := Pal.NEON_G if hp > 2 else (Pal.NEON_Y if hp == 2 else Pal.NEON_R)
	for i in max_hp:
		var cell := Rect2(body.position + Vector2(3 + i * 7, 2), Vector2(5, 7))
		if i < hp:
			var blink := hp == 1 and int(_t * 6.0) % 2 == 0
			_c.draw_rect(cell, Color(col, 0.5) if blink else col)
			_c.draw_rect(Rect2(cell.position, Vector2(5, 1)), Color(1, 1, 1, 0.45))
		else:
			_c.draw_rect(cell, Color("29253f"))
	_txt("%d%%" % int(100.0 * hp / max_hp), Vector2(body.end.x + 8, y + 2), Color(col, 0.9))


func _draw_combo() -> void:
	if combo < 2:
		return
	var s := 2
	var y := 38.0 - (2.0 if _combo_pop > 0.0 else 0.0)
	var col := Pal.NEON_Y if combo < 6 else Pal.NEON_P
	_txt("%dX" % combo, Vector2(10, y), col, s)
	_txt("COMBO", Vector2(12 + PixelFont.width("%dX" % combo, 2), y + 6), Color(col, 0.8))


func _draw_ticket() -> void:
	var m: Dictionary = Game.mission
	var lines: Array = []
	var pd := int(m.get("printers_down", 0))
	lines.append([pd >= Game.PRINTERS_TOTAL, "DESLIGAR IMPRESSORAS %d/%d" % [mini(pd, Game.PRINTERS_TOTAL), Game.PRINTERS_TOTAL]])
	lines.append([bool(m.get("server", false)), "REINICIAR SERVIDOR"])
	if bool(m.get("door", false)):
		lines.append([bool(m.get("boss", false)), "DESLIGAR A MX-9000"])
	else:
		lines.append([false, "ABRIR SALA DE IMPRESSÃO"])
	var w := 160.0
	var r := Rect2(W - w - 8, 8, w, 18 + lines.size() * 10)
	_panel(r, Pal.NEON_P)
	_txt("CHAMADO #0001", r.position + Vector2(5, 4), Pal.NEON_P)
	_c.draw_rect(Rect2(r.end.x - 9, r.position.y + 4, 4, 4), Color(Pal.NEON_R, 0.5 + 0.5 * sin(_t * 6.0)))
	for i in lines.size():
		var done: bool = lines[i][0]
		var y := r.position.y + 15 + i * 10
		var col := Pal.NEON_G if done else Pal.WHITE
		_c.draw_rect(Rect2(r.position.x + 5, y, 6, 6), Color(col, 0.9), false, 1.0)
		if done:
			_c.draw_rect(Rect2(r.position.x + 7, y + 2, 2, 2), col)
		_txt(str(lines[i][1]), Vector2(r.position.x + 15, y), col if done else Color(0.85, 0.85, 0.95))


func _draw_boss() -> void:
	if _boss.is_empty() or int(_boss["hp"]) <= 0 and float(_boss["shown"]) <= 0.01:
		return
	var w := 340.0
	var x := (W - w) / 2.0
	var y := H - 22.0
	var mx := float(_boss["max"])
	_txt(str(_boss["name"]), Vector2(x, y - 11), Pal.NEON_R)
	_c.draw_rect(Rect2(x - 1, y - 1, w + 2, 8), Pal.OUT)
	_c.draw_rect(Rect2(x, y, w, 6), Color("2a1023"))
	_c.draw_rect(Rect2(x, y, w * float(_boss["shown"]) / mx, 6), Pal.WHITE)
	_c.draw_rect(Rect2(x, y, w * float(_boss["hp"]) / mx, 6), Pal.WHITE if float(_boss["hit"]) > 0.0 else Pal.NEON_R)
	_c.draw_rect(Rect2(x, y, w * float(_boss["hp"]) / mx, 1), Color(1, 1, 1, 0.5))
	_c.draw_rect(Rect2(x + w / 2.0, y - 1, 1, 8), Pal.OUT)


func _draw_prompt() -> void:
	if Game.prompt == "":
		return
	var y := H - 46.0 if not _boss.is_empty() else H - 30.0
	var w := PixelFont.width(Game.prompt) + 12
	_panel(Rect2((W - w) / 2.0, y - 4, w, 15), Pal.NEON_C)
	_txt(Game.prompt, Vector2(W / 2.0, y), Pal.NEON_C, 1, 1)
	var lv := Game.level
	if lv and lv is Level and (lv as Level).server_progress > 0.0:
		var p := (lv as Level).server_progress
		_c.draw_rect(Rect2((W - w) / 2.0, y + 12, w * p, 2), Pal.NEON_G)


func _draw_toasts() -> void:
	for i in _toasts.size():
		var t: Dictionary = _toasts[i]
		var a := clampf(float(t["t"]) / 0.4, 0.0, 1.0)
		var slide := (1.0 - clampf((3.0 - float(t["t"])) / 0.15, 0.0, 1.0)) * 10.0
		var col: Color = t["color"]
		var y := 62.0 + i * 15
		var w := PixelFont.width(str(t["text"])) + 12
		var r := Rect2(10 - slide, y, w, 13)
		_c.draw_rect(r, Color(0.03, 0.02, 0.07, 0.8 * a))
		_c.draw_rect(Rect2(r.position, Vector2(2, 13)), Color(col, a))
		PixelFont.draw(_c, str(t["text"]), r.position + Vector2(7, 3), Color(col, a), 1, Color(0, 0, 0, 0.8 * a))


func _draw_banner() -> void:
	if _banner.is_empty():
		return
	var t := float(_banner["t"])
	var a := clampf(t / 0.4, 0.0, 1.0) * clampf((2.8 - t) / 0.12, 0.0, 1.0)
	var col: Color = _banner["color"]
	var open := clampf((2.8 - t) / 0.2, 0.0, 1.0)
	var bh := 46.0 * open
	var y := 118.0
	_c.draw_rect(Rect2(0, y + 23 - bh / 2.0, W, bh), Color(0.02, 0.01, 0.05, 0.85 * a))
	_c.draw_rect(Rect2(0, y + 23 - bh / 2.0, W, 1), Color(col, a))
	_c.draw_rect(Rect2(0, y + 22 + bh / 2.0, W, 1), Color(col, a))
	if open >= 1.0:
		var jitter := Vector2(randf_range(-1, 1), 0).round() if (2.8 - t) < 0.3 else Vector2.ZERO
		PixelFont.draw(_c, str(_banner["title"]), Vector2(W / 2.0 - floorf(PixelFont.width(str(_banner["title"]), 2) / 2.0), y + 8) + jitter + Vector2(1, 0), Color(Pal.NEON_C, 0.5 * a), 2)
		PixelFont.draw(_c, str(_banner["title"]), Vector2(W / 2.0 - floorf(PixelFont.width(str(_banner["title"]), 2) / 2.0), y + 8) + jitter, Color(col, a), 2, Color(0, 0, 0, a))
		_txt(str(_banner["sub"]), Vector2(W / 2.0, y + 29), Color(Pal.WHITE, a), 1, 1)


func _draw_bsod() -> void:
	_c.draw_rect(Rect2(0, 0, W, H), Color("1f5fd0"))
	PixelFont.draw(_c, ":(", Vector2(40, 48), Pal.WHITE, 8)
	_txt("SEU TÉCNICO TRAVOU E PRECISA SER REINICIADO.", Vector2(40, 128), Pal.WHITE)
	_txt("ESTAMOS COLETANDO INFORMAÇÕES SOBRE O ERRO.", Vector2(40, 142), Pal.WHITE)
	var pct := mini(int(_bsod_t / 2.0 * 100.0), 100)
	_txt("%d%% CONCLUÍDO" % pct, Vector2(40, 166), Pal.WHITE)
	_txt("CÓDIGO DE PARADA: IMPRESSORA_FORA_DE_CONTROLE", Vector2(40, H - 52), Color(1, 1, 1, 0.8))
	_txt("DICA: A ESQUIVA (SHIFT) DEIXA VOCÊ INVENCÍVEL.", Vector2(40, H - 40), Color(1, 1, 1, 0.8))
	# "QR code" de mentira
	for i in 49:
		if (i * 7 + i / 7) % 3 != 0:
			_c.draw_rect(Rect2(40 + (i % 7) * 6, 196 + (i / 7) * 6, 6, 6), Pal.WHITE)
