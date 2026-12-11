class_name HeroArt
extends RefCounted
## O técnico: jaleco azul aberto, camiseta preta, calça bege, sapatênis e franjinha.
## Cada quadro é pintado a partir de uma pose (quadril, pés, mãos, notebook) num canvas 48x40.
## O ponto (24, 39) do canvas fica sobre os pés do personagem.

const W := 48
const H := 40
const THIGH := 5.6
const SHIN := 5.6
const UPPER := 4.6
const FORE := 4.4
const LAPTOP_LEN := 11.0

const DEF := {
	"hip": Vector2(24, 27), "lean": 0.0, "bf": Vector2(22, 37), "ff": Vector2(27, 37),
	"bh": Vector2(21, 28), "fh": Vector2(28, 27), "tail": 0.0, "hem": 0.0, "head": Vector2.ZERO,
	"lap": 70.0, "open": 0.0, "eye": "n", "two_hands": false,
}

static var _frames: SpriteFrames


static func frames() -> SpriteFrames:
	if _frames == null:
		_frames = _build()
	return _frames


static func P(over: Dictionary) -> Dictionary:
	var p := DEF.duplicate()
	p.merge(over, true)
	return p


static func _build() -> SpriteFrames:
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	# parado: respira, a barra do jaleco balança
	var idle: Array = []
	for i in 4:
		var dy: int = [0, 0, 1, 1][i]
		idle.append(P({"hip": Vector2(24, 27 + dy), "fh": Vector2(28, 27 + dy), "bh": Vector2(21, 28 + dy), "tail": [0.0, -0.6, -1.0, -0.4][i]}))
	_add(sf, "idle", idle, 6.0)
	# corrida: 8 quadros
	var ff := [Vector2(31, 36), Vector2(29, 37), Vector2(25, 37), Vector2(20, 36), Vector2(17, 33), Vector2(20, 31), Vector2(25, 32), Vector2(29, 34)]
	var hy := [27, 28, 27, 26, 27, 28, 27, 26]
	var fh := [Vector2(20, 26), Vector2(21, 27), Vector2(24, 28), Vector2(28, 27), Vector2(30, 25), Vector2(29, 26), Vector2(26, 28), Vector2(22, 27)]
	var lap := [160.0, 150.0, 125.0, 100.0, 85.0, 95.0, 120.0, 150.0]
	var run: Array = []
	for i in 8:
		var j := (i + 4) % 8
		run.append(P({
			"hip": Vector2(24, hy[i]), "lean": 2.0, "ff": ff[i], "bf": ff[j],
			"fh": fh[i] + Vector2(0, hy[i] - 27), "bh": fh[j] + Vector2(-2, hy[i] - 27),
			"lap": lap[i], "tail": [-3.0, -4.0, -3.0, -2.0, -3.0, -4.0, -3.0, -2.0][i], "hem": -1.0,
		}))
	_add(sf, "run", run, 15.0)
	_add(sf, "jump", [P({"hip": Vector2(24, 26), "ff": Vector2(29, 33), "bf": Vector2(20, 35), "fh": Vector2(30, 21), "bh": Vector2(19, 22), "lap": 300.0, "hem": 1.0, "tail": -1.0})], 1.0, false)
	_add(sf, "fall", [P({"hip": Vector2(24, 27), "ff": Vector2(27, 37), "bf": Vector2(20, 36), "fh": Vector2(31, 22), "bh": Vector2(17, 22), "lap": 20.0, "hem": -3.0, "tail": -2.0})], 1.0, false)
	_add(sf, "dash", [P({"hip": Vector2(23, 30), "lean": 5.0, "ff": Vector2(31, 37), "bf": Vector2(14, 36), "fh": Vector2(27, 31), "bh": Vector2(16, 30), "lap": 175.0, "tail": -8.0, "hem": -4.0, "head": Vector2(1, 1)})], 1.0, false)
	_add(sf, "hurt", [P({"hip": Vector2(24, 27), "lean": -3.0, "ff": Vector2(26, 37), "bf": Vector2(20, 37), "fh": Vector2(30, 20), "bh": Vector2(17, 21), "lap": 235.0, "open": 0.4, "head": Vector2(-1, 0), "eye": "x", "tail": 2.0})], 1.0, false)
	# GOLPE 1 "CTRL": pancada lateral com o notebook fechado
	var st1 := {"ff": Vector2(30, 37), "bf": Vector2(18, 37), "hip": Vector2(24, 28)}
	_add(sf, "atk1", [
		P(st1.merged({"lean": -1.0, "fh": Vector2(18, 21), "bh": Vector2(20, 27), "lap": 215.0, "tail": 1.0})),
		P(st1.merged({"lean": 1.0, "fh": Vector2(24, 19), "bh": Vector2(19, 27), "lap": 275.0})),
		P(st1.merged({"lean": 3.0, "fh": Vector2(32, 24), "bh": Vector2(19, 27), "lap": 355.0, "tail": -2.0})),
		P(st1.merged({"lean": 3.0, "fh": Vector2(32, 28), "bh": Vector2(20, 28), "lap": 40.0, "tail": -3.0})),
		P(st1.merged({"lean": 1.0, "fh": Vector2(29, 28), "bh": Vector2(21, 28), "lap": 70.0, "tail": -1.0})),
	], 1.0, false)
	# GOLPE 2 "ALT": gancho para cima que abre a tampa e fecha com tudo
	var st2 := {"ff": Vector2(29, 37), "bf": Vector2(19, 37)}
	_add(sf, "atk2", [
		P(st2.merged({"hip": Vector2(24, 29), "lean": 2.0, "fh": Vector2(27, 32), "bh": Vector2(20, 29), "lap": 30.0})),
		P(st2.merged({"hip": Vector2(24, 27), "lean": 1.0, "fh": Vector2(31, 24), "bh": Vector2(20, 27), "lap": 330.0, "open": 0.45})),
		P(st2.merged({"hip": Vector2(24, 26), "fh": Vector2(30, 17), "bh": Vector2(20, 26), "lap": 285.0, "open": 0.9, "head": Vector2(0, -1)})),
		P(st2.merged({"hip": Vector2(24, 26), "fh": Vector2(29, 16), "bh": Vector2(20, 26), "lap": 280.0, "open": 0.0, "head": Vector2(0, -1)})),
		P(st2.merged({"hip": Vector2(24, 27), "fh": Vector2(28, 25), "bh": Vector2(21, 28), "lap": 40.0})),
	], 1.0, false)
	# GOLPE 3 "DEL": golpe de cima para baixo com as duas mãos, o notebook abre no impacto
	_add(sf, "atk3", [
		P({"hip": Vector2(24, 28), "lean": -2.0, "ff": Vector2(31, 37), "bf": Vector2(18, 37), "fh": Vector2(22, 14), "bh": Vector2(21, 15), "lap": 240.0, "two_hands": true, "tail": 2.0}),
		P({"hip": Vector2(24, 25), "lean": -1.0, "ff": Vector2(30, 35), "bf": Vector2(19, 36), "fh": Vector2(25, 11), "bh": Vector2(24, 12), "lap": 265.0, "open": 0.25, "two_hands": true, "hem": 1.0}),
		P({"hip": Vector2(24, 27), "lean": 3.0, "ff": Vector2(31, 37), "bf": Vector2(18, 37), "fh": Vector2(32, 21), "bh": Vector2(31, 22), "lap": 20.0, "open": 0.5, "two_hands": true, "tail": -3.0}),
		P({"hip": Vector2(24, 30), "lean": 5.0, "ff": Vector2(32, 37), "bf": Vector2(16, 37), "fh": Vector2(33, 29), "bh": Vector2(32, 29), "lap": 80.0, "open": 0.8, "two_hands": true, "tail": -4.0, "hem": -2.0, "head": Vector2(1, 1)}),
		P({"hip": Vector2(24, 28), "lean": 1.0, "ff": Vector2(30, 37), "bf": Vector2(18, 37), "fh": Vector2(29, 27), "bh": Vector2(27, 27), "lap": 60.0, "two_hands": true}),
	], 1.0, false)
	# GOLPE NO AR: giro de 360 graus com o notebook
	var air: Array = []
	for i in 4:
		var ang: float = [-20.0, 70.0, 160.0, 250.0][i]
		var hand := Vector2(24, 20) + Vector2.RIGHT.rotated(deg_to_rad(ang)) * 6.0
		air.append(P({"hip": Vector2(24, 26), "lean": 1.0, "ff": Vector2(28, 33), "bf": Vector2(21, 34), "fh": hand, "bh": Vector2(19, 24), "lap": ang, "open": 0.15, "tail": [-2.0, -3.0, 1.0, 2.0][i], "hem": -1.0}))
	_add(sf, "air", air, 1.0, false)
	SpriteLib.apply(sf, "hero")
	return sf


static func _add(sf: SpriteFrames, anim: String, poses: Array, fps: float, loop: bool = true) -> void:
	sf.add_animation(anim)
	sf.set_animation_speed(anim, fps)
	sf.set_animation_loop(anim, loop)
	for pose: Dictionary in poses:
		sf.add_frame(anim, ImageTexture.create_from_image(paint(pose)))


static func _joint(a: Vector2, b: Vector2, l1: float, l2: float, bend: float) -> Vector2:
	var d := clampf(a.distance_to(b), 0.01, l1 + l2 - 0.01)
	var dir := (b - a).normalized()
	var along := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var off := sqrt(maxf(l1 * l1 - along * along, 0.0))
	var perp := Vector2(-dir.y, dir.x)
	return a + dir * along - perp * off * bend


static func paint(p: Dictionary) -> Image:
	var c := PixCanvas.new(W, H)
	var hip: Vector2 = p["hip"]
	var lean: float = p["lean"]
	var neck := hip + Vector2(lean, -8)
	var shoulder := neck + Vector2(0, 1)
	var head: Vector2 = neck + Vector2(1, -5) + (p["head"] as Vector2)
	var tail: float = p["tail"]
	var hem: float = p["hem"]

	# braço de trás
	_arm(c, shoulder + Vector2(-1, 0), p["bh"], Pal.COAT_D, Pal.SKIN_D)
	# pernas
	_leg(c, hip + Vector2(-1, 0), p["bf"], Pal.PANTS_D, Pal.SHOE)
	_leg(c, hip + Vector2(1, 0), p["ff"], Pal.PANTS, Pal.SHOE_L)
	# jaleco (corpo e abas)
	var back_hem := hip + Vector2(-5 + tail, 6 + hem)
	var front_hem := hip + Vector2(4 + tail * 0.4, 6 + hem * 0.5)
	var coat := PackedVector2Array([
		shoulder + Vector2(-4, -1), shoulder + Vector2(3, -1), hip + Vector2(4, 0), front_hem,
		front_hem + Vector2(-2, 0), hip + Vector2(0, 3), back_hem + Vector2(2, 0), back_hem, hip + Vector2(-4, 0),
	])
	c.poly(coat, Pal.COAT)
	# sombra na metade de trás do jaleco e barra mais escura
	c.poly(PackedVector2Array([shoulder + Vector2(-4, -1), shoulder + Vector2(-2, -1), hip + Vector2(-2, 2), back_hem + Vector2(1, 0), back_hem, hip + Vector2(-4, 0)]), Pal.COAT_D)
	c.line(back_hem, back_hem + Vector2(2, 0), Pal.COAT_D)
	c.line(front_hem + Vector2(-2, 0), front_hem, Pal.COAT_D)
	# camiseta preta aparecendo no jaleco aberto
	c.poly(PackedVector2Array([neck + Vector2(-1, -1), neck + Vector2(4, -1), hip + Vector2(4, 1), hip + Vector2(0, 1)]), Pal.SHIRT)
	c.line(neck + Vector2(2, 2), hip + Vector2(2, -1), Pal.SHIRT_L)
	# lapelas claras e bolso
	c.line(neck + Vector2(-1, 0), hip + Vector2(-1, 0), Pal.COAT_L)
	c.line(neck + Vector2(4, 0), neck + Vector2(3, 3), Pal.COAT_L)
	c.px(roundi(hip.x - 2), roundi(hip.y - 2), Pal.COAT_L)
	c.px(roundi(hip.x - 3), roundi(hip.y - 2), Pal.COAT_L)
	# pescoço e cabeça
	c.rect(roundi(neck.x), roundi(neck.y - 2), 2, 2, Pal.SKIN_D)
	_head(c, head, str(p["eye"]))
	# braço da frente (ou os dois juntos no golpe com as duas mãos)
	var fh: Vector2 = p["fh"]
	if bool(p["two_hands"]):
		_arm(c, shoulder + Vector2(-1, 0), p["bh"], Pal.COAT_D, Pal.SKIN_D)
	_arm(c, shoulder + Vector2(1, 0), fh, Pal.COAT, Pal.SKIN)
	_laptop(c, fh, p["lap"], p["open"])
	c.disc(fh.x, fh.y, 0.8, Pal.SKIN)
	return c.finish()


static func _leg(c: PixCanvas, hip: Vector2, foot: Vector2, pants: Color, shoe: Color) -> void:
	var knee := _joint(hip, foot, THIGH, SHIN, 1.0)
	c.line(hip, knee, pants, 1.5)
	c.line(knee, foot, pants, 1.3)
	var fx := roundi(foot.x)
	var fy := roundi(foot.y)
	c.rect(fx - 1, fy, 5, 2, shoe)
	c.px(fx + 3, fy, Color(shoe, 1.0).lightened(0.25))
	c.rect(fx - 1, fy + 1, 5, 1, Color("0c0c12"))


static func _arm(c: PixCanvas, shoulder: Vector2, hand: Vector2, sleeve: Color, skin: Color) -> void:
	var elbow := _joint(shoulder, hand, UPPER, FORE, -1.0)
	c.line(shoulder, elbow, sleeve, 1.1)
	var wrist := elbow.lerp(hand, 0.75)
	c.line(elbow, wrist, sleeve, 1.0)
	c.px(roundi(wrist.x), roundi(wrist.y), Pal.COAT_L)
	c.disc(hand.x, hand.y, 0.8, skin)


static func _head(c: PixCanvas, ctr: Vector2, eye: String) -> void:
	var x := roundi(ctr.x) - 3
	var y := roundi(ctr.y) - 3
	# rosto (7x7 com cantos arredondados)
	c.rect(x, y, 7, 7, Pal.SKIN)
	c.rect(x, y + 5, 2, 2, Pal.SKIN_D)
	c.px(x + 7, y + 3, Pal.SKIN)                   # nariz
	c.px(x + 5, y + 6, Pal.SKIN_D)                 # queixo
	# cabelo: topo, nuca e a franjinha caindo na testa
	c.rect(x - 1, y - 1, 8, 2, Pal.HAIR)
	c.rect(x - 1, y + 1, 3, 4, Pal.HAIR)
	c.rect(x + 2, y + 1, 5, 1, Pal.HAIR)
	c.px(x + 3, y + 2, Pal.HAIR)
	c.px(x + 5, y + 2, Pal.HAIR)
	c.px(x + 7, y + 1, Pal.HAIR)
	c.px(x + 7, y, Pal.HAIR)
	c.rect(x, y - 1, 5, 1, Pal.HAIR_L)              # brilho do cabelo
	c.px(x + 4, y + 1, Pal.HAIR_L)
	c.px(x + 2, y + 3, Pal.SKIN_D)                 # orelha
	if eye == "x":
		c.px(x + 4, y + 2, Pal.OUT)
		c.px(x + 6, y + 2, Pal.OUT)
		c.px(x + 5, y + 3, Pal.OUT)
		c.px(x + 4, y + 4, Pal.OUT)
		c.px(x + 6, y + 4, Pal.OUT)
	else:
		c.rect(x + 5, y + 3, 1, 2, Pal.OUT)
		c.px(x + 6, y + 5, Pal.SKIN_D)


## Notebook segurado pela borda da frente: a dobradiça fica na outra ponta.
## open = 0 fechado, 1 aberto a 180 graus (vira um "martelo" quando abre a ~90).
static func _laptop(c: PixCanvas, hand: Vector2, ang_deg: float, open: float) -> void:
	var dir := Vector2.RIGHT.rotated(deg_to_rad(ang_deg))
	var nrm := Vector2(-dir.y, dir.x)
	var hinge := hand + dir * LAPTOP_LEN
	# base (teclado)
	c.line(hand + nrm * 0.8, hinge + nrm * 0.8, Pal.LAPTOP_D, 1.0)
	c.line(hand, hinge, Pal.LAPTOP, 0.9)
	# tampa
	var lid_dir := (-dir).rotated(deg_to_rad(open * 180.0))
	var screen_n := lid_dir.rotated(-PI / 2.0)
	var lid_end := hinge + lid_dir * LAPTOP_LEN
	c.line(hinge - screen_n * 1.0, lid_end - screen_n * 1.0, Pal.LAPTOP_D, 0.9)
	var mid := hinge.lerp(lid_end, 0.5) - screen_n * 1.0
	c.px(roundi(mid.x), roundi(mid.y), Pal.NEON_P)   # adesivo na tampa
	if open > 0.12:
		# tela acesa e teclado à mostra
		for i in range(1, int(LAPTOP_LEN)):
			var sp := hinge + lid_dir * i
			c.glow(roundi(sp.x), roundi(sp.y), Pal.SCREEN)
			var halo := sp + screen_n * 1.0
			c.glow(roundi(halo.x), roundi(halo.y), Color(Pal.SCREEN, 0.35))
		for i in range(2, int(LAPTOP_LEN) - 1, 2):
			var kp := hand + dir * i - nrm * 0.6
			c.px(roundi(kp.x), roundi(kp.y), Pal.LAPTOP_D)
	else:
		var edge := hand.lerp(hinge, 0.35)
		c.px(roundi(edge.x), roundi(edge.y), Pal.LAPTOP_L)
