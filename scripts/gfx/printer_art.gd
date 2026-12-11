class_name PrinterArt
extends RefCounted
## Impressoras possuídas (inimigo comum e o chefe MX-9000) e a folha de papel atirada.
## Desenhadas viradas para a direita: a bandeja de saída (a "boca") fica na frente.
## Escala do protagonista novo: impressora 48x39, chefe 120x96, papel 16x13.

static var _small: SpriteFrames
static var _boss: SpriteFrames
static var _paper: ImageTexture
static var _paper_friendly: ImageTexture


# ------------------------------------------------------------------ impressora comum (48x39)

static func small_frames() -> SpriteFrames:
	if _small != null:
		return _small
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	_add(sf, "idle", [_small_img(0, 0, false, 0), _small_img(0, 0, false, 1)], 3.0)
	_add(sf, "walk", [_small_img(0, 0, false, 0), _small_img(1, 0, false, 1), _small_img(0, 0, false, 2), _small_img(1, 0, false, 3)], 8.0)
	_add(sf, "shoot", [_small_img(0, 3, true, 0), _small_img(0, 5, true, 1)], 6.0, false)
	_add(sf, "hurt", [_small_img(1, 1, false, 0, true)], 1.0, false)
	SpriteLib.apply(sf, "printer")
	_small = sf
	return sf


static func _small_img(bob: int, lid: int, mouth: bool, f: int, hurt: bool = false) -> Image:
	var c := PixCanvas.new(48, 39)
	var y0 := 13 + bob
	# rodinhas (os raios giram)
	for wx: int in [12, 35]:
		c.disc(wx, 35, 2.5, Color("25242e"))
		c.px(wx, 35, Color("3a3946"))
		var spoke: Vector2i = [Vector2i(0, -2), Vector2i(2, 0), Vector2i(0, 2), Vector2i(-2, 0)][f % 4]
		c.px(wx + spoke.x, 35 + spoke.y, Color("6d6b7c"))
	c.rect(9, 30 + bob, 30, 3, Pal.PRN_DD)
	# corpo com luz de cima e sombra embaixo
	c.rect(7, y0, 33, 18, Pal.PRN)
	c.rect(7, y0, 33, 3, Pal.PRN_L)
	c.rect(7, y0 + 13, 33, 5, Pal.PRN_D)
	c.rect(7, y0, 2, 18, Pal.PRN_D)
	for vy in range(y0 + 5, y0 + 11, 2):
		c.rect(11, vy, 9, 1, Pal.PRN_D)   # ventilação
	# gaveta de papel com puxador
	c.rect(9, y0 + 12, 28, 1, Pal.PRN_DD)
	c.rect(19, y0 + 15, 9, 1, Pal.PRN_DD)
	c.rect(19, y0 + 14, 9, 1, Pal.PRN_L)
	# tampa do scanner (levanta para atirar, com luz do scanner por baixo)
	c.rect(6, y0 - 5 - lid, 30, 5, Pal.PRN_D)
	c.rect(6, y0 - 5 - lid, 30, 1, Pal.PRN)
	c.rect(9, y0 - 3 - lid, 10, 1, Pal.PRN_DD)
	if lid > 0:
		c.rect(8, y0 - lid, 27, lid, Color(Pal.NEON_C, 0.85))
		c.rect(8, y0 - lid, 27, 1, Color(1, 1, 1, 0.8))
		c.glow(21, y0 - lid - 6, Color(Pal.NEON_C, 0.35))
	# painel com olhos vermelhos
	c.rect(25, y0 + 2, 12, 7, Pal.PRN_PANEL)
	c.rect(25, y0 + 2, 12, 1, Color("3a3850"))
	if hurt:
		for e: int in [27, 32]:
			c.px(e, y0 + 4, Pal.WHITE)
			c.px(e + 2, y0 + 4, Pal.WHITE)
			c.px(e + 1, y0 + 5, Pal.WHITE)
			c.px(e, y0 + 6, Pal.WHITE)
			c.px(e + 2, y0 + 6, Pal.WHITE)
	else:
		var big := f % 2 == 1 or mouth
		for e: int in [27, 32]:
			c.rect(e, y0 + 5, 3 if big else 2, 2, Pal.NEON_R)
			if big:
				c.px(e, y0 + 5, Pal.WHITE)
		# sobrancelhas bravas
		c.line(Vector2(26, y0 + 3), Vector2(29, y0 + 4), Pal.NEON_R if big else Color("3a3850"))
		c.line(Vector2(35, y0 + 3), Vector2(32, y0 + 4), Pal.NEON_R if big else Color("3a3850"))
	# boca (bandeja de saída) com "dentes" de papel
	var mh := 6 if mouth else 3
	c.rect(31, y0 + 9, 13, mh, Color("120f18"))
	for tx in range(32, 44, 3):
		c.rect(tx, y0 + 9, 2, 1, Pal.PAPER)
	for tx in range(33, 44, 3):
		c.rect(tx, y0 + 8 + mh, 2, 1, Pal.PAPER)
	c.rect(34, y0 + 9 + mh, 11, 2, Pal.PRN_D)
	if mouth and lid >= 4:
		c.rect(40, y0 + 10, 7, 3, Pal.PAPER)
	# toner escorrendo
	if f % 2 == 0:
		c.rect(39, y0 + 11 + mh, 1, 2, Pal.INK)
	var img := c.finish()
	for p: Vector2i in [Vector2i(27, y0 + 5), Vector2i(32, y0 + 5)]:
		for d: Vector2i in [Vector2i(-1, 0), Vector2i(3, 0), Vector2i(0, -1), Vector2i(1, -1)]:
			var q := p + d
			if q.x >= 0 and q.y >= 0 and q.x < 48 and q.y < 39 and img.get_pixel(q.x, q.y).a < 0.1:
				img.set_pixel(q.x, q.y, Color(Pal.NEON_R, 0.35))
	return img


# ------------------------------------------------------------------ chefe MX-9000 (120x96)

static func boss_frames() -> SpriteFrames:
	if _boss != null:
		return _boss
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	_add(sf, "idle", [_boss_img("idle", 0), _boss_img("idle", 1)], 3.0)
	_add(sf, "attack", [_boss_img("attack", 0), _boss_img("attack", 1)], 8.0)
	_add(sf, "charge", [_boss_img("charge", 0), _boss_img("charge", 1)], 14.0)
	_add(sf, "stun", [_boss_img("stun", 0), _boss_img("stun", 1)], 4.0)
	SpriteLib.apply(sf, "boss")
	_boss = sf
	return sf


static func _boss_img(mode: String, f: int) -> Image:
	var c := PixCanvas.new(120, 96)
	var lean := 3 if mode == "charge" else 0
	var bob := f if mode == "idle" else 0
	var top := 27 + bob
	# rodízios
	for wx: int in [24, 60, 96]:
		c.disc(wx, 91, 3.6, Color("1d1c26"))
		c.disc(wx, 91, 1.2, Color("3a3946"))
		c.px(wx + (2 if f == 0 else -2), 89, Color("6a6878"))
	c.rect(15, 84, 90, 3, Pal.PRN_DD)
	# gabinete com 3 gavetas
	c.rect(15, 60, 90, 24, Pal.PRN_D)
	for i in 3:
		var gy := 61 + i * 8
		c.rect(18, gy, 84, 6, Pal.PRN)
		c.rect(18, gy, 84, 1, Pal.PRN_L)
		c.rect(18, gy + 5, 84, 1, Pal.PRN_D)
		c.rect(52, gy + 2, 16, 2, Pal.PRN_DD)
		c.rect(22, gy + 2, 6, 2, Color(Pal.PAPER, 0.8))   # etiqueta "A4"
	# corpo principal
	c.rect(12 + lean, top, 96, 34 - bob, Pal.PRN)
	c.rect(12 + lean, top, 96, 3, Pal.PRN_L)
	c.rect(12 + lean, top, 3, 34 - bob, Pal.PRN_D)
	c.rect(12 + lean, top + 30 - bob, 96, 4, Pal.PRN_D)
	for vy in range(top + 7, top + 26, 4):
		c.rect(18 + lean, vy, 16, 2, Pal.PRN_D)   # grade de ventilação
		c.rect(18 + lean, vy + 2, 16, 1, Pal.PRN_L)
	# etiqueta do modelo e LEDs de status
	c.rect(39 + lean, top + 21, 26, 6, Pal.PRN_D)
	for k in 5:
		c.rect(41 + lean + k * 5, top + 23, 3, 2, Pal.PRN_L)
	for k in 3:
		var on := (f + k) % 2 == 0 or mode == "attack"
		c.rect(40 + lean + k * 6, top + 9, 3, 3, ([Pal.NEON_G, Pal.NEON_Y, Pal.NEON_R][k] as Color) if on else Pal.PRN_DD)
	# scanner + alimentador de originais em cima
	var lid := 6 if mode == "attack" else 0
	c.rect(15 + lean, top - 10 - lid, 72, 9, Pal.PRN_D)
	c.rect(15 + lean, top - 10 - lid, 72, 2, Pal.PRN)
	c.rect(20 + lean, top - 6 - lid, 20, 1, Pal.PRN_DD)
	if lid > 0:
		c.rect(17 + lean, top - 1 - lid, 68, lid, Color(Pal.NEON_C, 0.9))
		c.rect(17 + lean, top - 1 - lid, 68, 1, Color(1, 1, 1, 0.85))
	c.rect(18 + lean, top - 18 - lid, 36, 8, Pal.PRN_DD)
	c.rect(18 + lean, top - 18 - lid, 36, 1, Pal.PRN_D)
	c.rect(20 + lean, top - 21 - lid, 30, 3, Pal.PAPER)   # folhas no alimentador
	c.rect(20 + lean, top - 19 - lid, 30, 1, Color("c9c6bb"))
	# giroflex de alerta
	var siren := Pal.NEON_R if (f == 0 or mode != "idle") else Color("5a1a2a")
	c.rect(60 + lean, top - 15 - lid, 6, 5, siren)
	c.rect(61 + lean, top - 15 - lid, 2, 2, Color(1, 1, 1, 0.7))
	if siren == Pal.NEON_R:
		c.glow(63 + lean, top - 17 - lid, Color(Pal.NEON_R, 0.5))
		c.glow(58 + lean, top - 13 - lid, Color(Pal.NEON_R, 0.35))
		c.glow(67 + lean, top - 13 - lid, Color(Pal.NEON_R, 0.35))
	# painel touch com o rosto possuído
	var px0 := 69 + lean
	var py0 := top - 9
	c.rect(px0, py0, 33, 15, Pal.PRN_PANEL)
	c.rect(px0, py0, 33, 1, Color("3a3850"))
	c.rect(px0, py0 + 14, 33, 1, Color("0c0b14"))
	if mode == "stun":
		for e: int in [px0 + 7, px0 + 21]:
			for k in 4:
				c.px(e + k, py0 + 4 + k, Pal.NEON_Y)
				c.px(e + 3 - k, py0 + 4 + k, Pal.NEON_Y)
	else:
		var eh := 2 if mode == "charge" else 4
		for e: int in [px0 + 7, px0 + 21]:
			c.rect(e, py0 + 6, 5, eh, Pal.NEON_R)
			c.px(e + 1, py0 + 6, Pal.WHITE)
			c.glow(e + 2, py0 + 6 + eh, Color(Pal.NEON_R, 0.4))
		# sobrancelhas bravas em "V"
		c.line(Vector2(px0 + 4, py0 + 2), Vector2(px0 + 12, py0 + 5), Pal.NEON_R, 0.6)
		c.line(Vector2(px0 + 28, py0 + 2), Vector2(px0 + 20, py0 + 5), Pal.NEON_R, 0.6)
	# boca: bandeja de saída com dentes de papel
	var mo := 13 if mode == "attack" else (9 if mode == "charge" else 6)
	var my := top + 13
	c.rect(81 + lean, my, 33, mo, Color("110d16"))
	c.rect(81 + lean, my + 1, 33, 1, Color(Pal.NEON_R, 0.25))
	for tx in range(83 + lean, 113 + lean, 5):
		c.rect(tx, my, 3, 3, Pal.PAPER)
		c.rect(tx + 2, my + mo - 3, 3, 3, Pal.PAPER)
	c.rect(84 + lean, my + mo, 32, 3, Pal.PRN_D)
	c.rect(84 + lean, my + mo, 32, 1, Pal.PRN_L)
	if mode == "attack":
		c.rect(104 + lean, my + 4, 14, 5, Pal.PAPER)
		c.rect(106 + lean, my + 6, 8, 1, Color("9a98a8"))
	# toner pingando da boca
	for i in 3:
		c.rect(90 + lean + i * 8, my + mo + 3 + (f + i) % 2, 1, 2, Pal.INK)
	if mode == "stun":
		for i in 5:
			c.disc(28 + i * 13, top - 18 - (f + i) % 3 * 2, 1.6, Color(0.7, 0.7, 0.75, 0.55))
	return c.finish()


# ------------------------------------------------------------------ papel e tinta

static func paper_tex(friendly: bool = false) -> ImageTexture:
	if friendly and _paper_friendly != null:
		return _paper_friendly
	if not friendly and _paper != null:
		return _paper
	var src: Image = SpriteLib.image("paper/paper_friendly" if friendly else "paper/paper")
	if src == null:
		src = _paper_img(friendly)
	var tex := ImageTexture.create_from_image(src)
	if friendly:
		_paper_friendly = tex
	else:
		_paper = tex
	return tex


static func _paper_img(friendly: bool) -> Image:
	var c := PixCanvas.new(16, 13)
	c.rect(1, 1, 14, 11, Pal.PAPER if not friendly else Color("d9fbff"))
	c.rect(1, 11, 14, 1, Color("c9c6bb") if not friendly else Color("9fe9f5"))
	var ink := Color("9a98a8") if not friendly else Pal.NEON_C
	c.rect(3, 3, 7, 1, ink)
	c.rect(3, 5, 9, 1, ink)
	c.rect(3, 7, 8, 1, ink)
	c.rect(3, 9, 5, 1, ink)
	c.rect(13, 1, 2, 2, Color(0, 0, 0, 0))
	c.img.set_pixel(13, 1, Color(0, 0, 0, 0))
	c.img.set_pixel(14, 1, Color(0, 0, 0, 0))
	c.img.set_pixel(14, 2, Color(0, 0, 0, 0))
	c.px(13, 2, Color("c9c6bb"))   # ponta dobrada
	c.px(12, 1, Color("c9c6bb"))
	return c.finish()


static func _add(sf: SpriteFrames, anim: String, imgs: Array, fps: float, loop: bool = true) -> void:
	sf.add_animation(anim)
	sf.set_animation_speed(anim, fps)
	sf.set_animation_loop(anim, loop)
	for img: Image in imgs:
		sf.add_frame(anim, ImageTexture.create_from_image(img))
