class_name PrinterArt
extends RefCounted
## Impressoras possuídas (inimigo comum e o chefe MX-9000) e a folha de papel atirada.
## Desenhadas viradas para a direita: a bandeja de saída (a "boca") fica na frente.

static var _small: SpriteFrames
static var _boss: SpriteFrames
static var _paper: ImageTexture
static var _paper_friendly: ImageTexture


# ------------------------------------------------------------------ impressora comum (32x26)

static func small_frames() -> SpriteFrames:
	if _small != null:
		return _small
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	_add(sf, "idle", [_small_img(0, 0, false, 0), _small_img(0, 0, false, 1)], 3.0)
	_add(sf, "walk", [_small_img(0, 0, false, 0), _small_img(1, 0, false, 1), _small_img(0, 0, false, 2), _small_img(1, 0, false, 3)], 8.0)
	_add(sf, "shoot", [_small_img(0, 2, true, 0), _small_img(0, 3, true, 1)], 6.0, false)
	_add(sf, "hurt", [_small_img(1, 1, false, 0, true)], 1.0, false)
	_small = sf
	return sf


static func _small_img(bob: int, lid: int, mouth: bool, f: int, hurt: bool = false) -> Image:
	var c := PixCanvas.new(32, 26)
	var y0 := 9 + bob
	# rodinhas
	for wx: int in [8, 23]:
		c.disc(wx, 23, 1.6, Color("25242e"))
		var spoke: Vector2i = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)][f % 4]
		c.px(wx + spoke.x, 23 + spoke.y, Color("5d5b6c"))
	c.rect(6, 20 + bob, 20, 2, Pal.PRN_DD)
	# corpo
	c.rect(5, y0, 22, 12, Pal.PRN)
	c.rect(5, y0, 22, 2, Pal.PRN_L)
	c.rect(5, y0 + 9, 22, 3, Pal.PRN_D)
	c.rect(5, y0, 1, 12, Pal.PRN_D)
	# gaveta de papel
	c.rect(6, y0 + 8, 18, 1, Pal.PRN_DD)
	c.rect(13, y0 + 10, 5, 1, Pal.PRN_DD)
	# tampa do scanner (levanta para atirar, com luz do scanner por baixo)
	c.rect(4, y0 - 3 - lid, 20, 3, Pal.PRN_D)
	c.rect(4, y0 - 3 - lid, 20, 1, Pal.PRN)
	if lid > 0:
		c.rect(5, y0 - lid, 18, lid, Color(Pal.NEON_C, 0.85))
		c.glow(14, y0 - lid - 4, Color(Pal.NEON_C, 0.35))
	# painel com olhos vermelhos
	c.rect(17, y0 + 1, 8, 4, Pal.PRN_PANEL)
	if hurt:
		c.px(19, y0 + 2, Pal.WHITE)
		c.px(23, y0 + 2, Pal.WHITE)
		c.px(20, y0 + 3, Pal.WHITE)
		c.px(22, y0 + 3, Pal.WHITE)
	else:
		var big := f % 2 == 1 or mouth
		c.rect(19, y0 + 2, 2 if big else 1, 2 if big else 1, Pal.NEON_R)
		c.rect(22, y0 + 2, 2 if big else 1, 2 if big else 1, Pal.NEON_R)
		c.px(18, y0 + 1, Pal.NEON_R if big else Pal.PRN_PANEL)   # sobrancelha brava
		c.px(24, y0 + 1, Pal.NEON_R if big else Pal.PRN_PANEL)
	# boca (bandeja de saída) com "dentes" de papel
	var mh := 4 if mouth else 2
	c.rect(21, y0 + 5, 8, mh, Color("120f18"))
	for tx in range(22, 29, 2):
		c.px(tx, y0 + 5, Pal.PAPER)
	for tx in range(23, 29, 2):
		c.px(tx, y0 + 4 + mh, Pal.PAPER)
	c.rect(23, y0 + 5 + mh, 7, 1, Pal.PRN_D)
	if mouth and lid >= 3:
		c.rect(27, y0 + 6, 4, 2, Pal.PAPER)
	# toner escorrendo
	if f % 2 == 0:
		c.px(26, y0 + 6 + mh, Pal.INK)
	var img := c.finish()
	for g: Array in [[Vector2i(19, y0 + 2)], [Vector2i(22, y0 + 2)]]:
		var p: Vector2i = g[0]
		for d: Vector2i in [Vector2i(-1, 0), Vector2i(2, 0), Vector2i(0, -1)]:
			var q := p + d
			if q.x >= 0 and q.y >= 0 and q.x < 32 and q.y < 26 and img.get_pixel(q.x, q.y).a < 0.1:
				img.set_pixel(q.x, q.y, Color(Pal.NEON_R, 0.35))
	return img


# ------------------------------------------------------------------ chefe MX-9000 (80x64)

static func boss_frames() -> SpriteFrames:
	if _boss != null:
		return _boss
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	_add(sf, "idle", [_boss_img("idle", 0), _boss_img("idle", 1)], 3.0)
	_add(sf, "attack", [_boss_img("attack", 0), _boss_img("attack", 1)], 8.0)
	_add(sf, "charge", [_boss_img("charge", 0), _boss_img("charge", 1)], 14.0)
	_add(sf, "stun", [_boss_img("stun", 0), _boss_img("stun", 1)], 4.0)
	_boss = sf
	return sf


static func _boss_img(mode: String, f: int) -> Image:
	var c := PixCanvas.new(80, 64)
	var lean := 2 if mode == "charge" else 0
	var bob := f if mode == "idle" else 0
	var top := 18 + bob
	# rodízios
	for wx: int in [16, 40, 64]:
		c.disc(wx, 60, 2.4, Color("1d1c26"))
		c.px(wx + (1 if f == 0 else -1), 59, Color("6a6878"))
	c.rect(10, 56, 60, 2, Pal.PRN_DD)
	# gabinete com 3 gavetas
	c.rect(10, 40, 60, 16, Pal.PRN_D)
	for i in 3:
		var gy := 41 + i * 5
		c.rect(12, gy, 56, 4, Pal.PRN)
		c.rect(12, gy, 56, 1, Pal.PRN_L)
		c.rect(36, gy + 2, 8, 1, Pal.PRN_DD)
	# corpo principal
	c.rect(8 + lean, top, 64, 23 - bob, Pal.PRN)
	c.rect(8 + lean, top, 64, 2, Pal.PRN_L)
	c.rect(8 + lean, top, 2, 23 - bob, Pal.PRN_D)
	for vy in range(top + 5, top + 18, 3):
		c.rect(12 + lean, vy, 10, 1, Pal.PRN_D)   # grade de ventilação
	c.rect(26 + lean, top + 15, 16, 3, Pal.PRN_D)   # etiqueta do modelo
	# scanner + alimentador de originais em cima
	var lid := 4 if mode == "attack" else 0
	c.rect(10 + lean, top - 7 - lid, 48, 6, Pal.PRN_D)
	c.rect(10 + lean, top - 7 - lid, 48, 1, Pal.PRN)
	if lid > 0:
		c.rect(11 + lean, top - 1 - lid, 46, lid, Color(Pal.NEON_C, 0.9))
	c.rect(12 + lean, top - 12 - lid, 24, 5, Pal.PRN_DD)
	c.rect(13 + lean, top - 14 - lid, 20, 2, Pal.PAPER)   # folhas no alimentador
	# painel touch com o rosto possuído
	var px0 := 46 + lean
	var py0 := top - 6
	c.rect(px0, py0, 22, 10, Pal.PRN_PANEL)
	c.rect(px0, py0, 22, 1, Color("3a3850"))
	if mode == "stun":
		for e: int in [px0 + 5, px0 + 14]:
			c.px(e, py0 + 3, Pal.NEON_Y)
			c.px(e + 2, py0 + 3, Pal.NEON_Y)
			c.px(e + 1, py0 + 4, Pal.NEON_Y)
			c.px(e, py0 + 5, Pal.NEON_Y)
			c.px(e + 2, py0 + 5, Pal.NEON_Y)
	else:
		var eh := 1 if mode == "charge" else 2
		for e: int in [px0 + 5, px0 + 14]:
			c.rect(e, py0 + 4, 3, eh, Pal.NEON_R)
			c.glow(e + 1, py0 + 3 + eh, Color(Pal.NEON_R, 0.4))
		# sobrancelhas bravas em "V"
		c.line(Vector2(px0 + 3, py0 + 1), Vector2(px0 + 8, py0 + 3), Pal.NEON_R)
		c.line(Vector2(px0 + 18, py0 + 1), Vector2(px0 + 13, py0 + 3), Pal.NEON_R)
	# boca: bandeja de saída com dentes de papel
	var mo := 9 if mode == "attack" else (6 if mode == "charge" else 4)
	var my := top + 9
	c.rect(54 + lean, my, 22, mo, Color("110d16"))
	for tx in range(55 + lean, 76 + lean, 3):
		c.rect(tx, my, 2, 2, Pal.PAPER)
		c.rect(tx + 1, my + mo - 2, 2, 2, Pal.PAPER)
	c.rect(56 + lean, my + mo, 22, 2, Pal.PRN_D)
	if mode == "attack":
		c.rect(70 + lean, my + 3, 9, 3, Pal.PAPER)
	# toner pingando da boca
	for i in 3:
		c.px(60 + lean + i * 5, my + mo + 2 + (f + i) % 2, Pal.INK)
	if mode == "stun":
		for i in 4:
			c.px(20 + i * 9, top - 12 - (f + i) % 3, Color(0.7, 0.7, 0.75, 0.6))
	return c.finish()


# ------------------------------------------------------------------ papel e tinta

static func paper_tex(friendly: bool = false) -> ImageTexture:
	if friendly and _paper_friendly != null:
		return _paper_friendly
	if not friendly and _paper != null:
		return _paper
	var c := PixCanvas.new(11, 9)
	c.rect(1, 1, 9, 7, Pal.PAPER if not friendly else Color("d9fbff"))
	var ink := Color("9a98a8") if not friendly else Pal.NEON_C
	c.rect(2, 2, 5, 1, ink)
	c.rect(2, 4, 6, 1, ink)
	c.rect(2, 6, 4, 1, ink)
	c.px(9, 1, Color(0, 0, 0, 0.0))
	c.px(8, 1, Color("c9c6bb"))   # ponta dobrada
	var tex := ImageTexture.create_from_image(c.finish())
	if friendly:
		_paper_friendly = tex
	else:
		_paper = tex
	return tex


static func _add(sf: SpriteFrames, anim: String, imgs: Array, fps: float, loop: bool = true) -> void:
	sf.add_animation(anim)
	sf.set_animation_speed(anim, fps)
	sf.set_animation_loop(anim, loop)
	for img: Image in imgs:
		sf.add_frame(anim, ImageTexture.create_from_image(img))
