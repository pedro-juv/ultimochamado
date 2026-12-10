class_name WorldArt
extends RefCounted
## Cenário em pixel art: escritório à noite, cidade com néon pela janela, piso, mesas e objetos.

const T := 16


static func _hash(x: int, y: int, s: int = 0) -> float:
	var n := (x * 374761393 + y * 668265263 + s * 2246822519) & 0x7fffffff
	n = ((n ^ (n >> 13)) * 1274126177) & 0x7fffffff
	return float(n % 1000) / 1000.0


# ------------------------------------------------------------------ fundo distante: cidade

static func city() -> Image:
	var c := PixCanvas.new(480, 270)
	for y in 270:
		var k := clampf(float(y) / 200.0, 0.0, 1.0)
		c.rect(0, y, 480, 1, Color("0a0918").lerp(Color("2b1350"), k * k))
	# lua
	c.disc(400, 52, 13, Color("2a2448"))
	c.disc(400, 52, 11, Color("d8d4f0"))
	c.disc(405, 48, 9, Color("2a2448").lerp(Color("d8d4f0"), 0.15))
	# estrelas
	for i in 40:
		c.px(int(_hash(i, 1) * 480), int(_hash(i, 2) * 120), Color(1, 1, 1, 0.3 + _hash(i, 3) * 0.5))
	# prédios ao fundo (mais escuros) e na frente
	var x := 0
	var i := 0
	while x < 480:
		var bw := 18 + int(_hash(i, 4) * 30)
		var bh := 70 + int(_hash(i, 5) * 110)
		c.rect(x, 270 - bh, bw, bh, Color("150f2c"))
		x += bw - 2
		i += 1
	x = 0
	i = 0
	while x < 480:
		var bw := 26 + int(_hash(i, 6) * 34)
		var bh := 40 + int(_hash(i, 7) * 120)
		var top := 270 - bh
		c.rect(x, top, bw, bh, Color("1c1438"))
		c.rect(x, top, bw, 1, Color("2d2258"))
		# janelas acesas
		for wy in range(top + 5, 268, 6):
			for wx in range(x + 3, x + bw - 3, 5):
				var r := _hash(wx, wy, 9)
				if r > 0.72:
					var col := Color("ffd27a") if r > 0.9 else (Color("63e6ff") if r > 0.82 else Color("ff7ac8"))
					c.rect(wx, wy, 2, 2, Color(col, 0.55))
		# letreiros de néon
		if _hash(i, 8) > 0.6 and bw > 34:
			var col := Pal.NEON_P if _hash(i, 10) > 0.5 else Pal.NEON_C
			c.rect(x + 4, top + 8, bw - 8, 8, Color(col, 0.25))
			c.rect(x + 5, top + 9, bw - 10, 6, Color(col, 0.75))
			c.rect(x + 7, top + 11, bw - 14, 2, Color(1, 1, 1, 0.6))
		x += bw + int(_hash(i, 11) * 6)
		i += 1
	return c.img


# ------------------------------------------------------------------ fundo médio: parede do escritório com janelões

static func office_wall() -> Image:
	var c := PixCanvas.new(480, 270)
	c.rect(0, 0, 480, 270, Pal.WALL)
	for wx: int in [24, 264]:
		# janela: área transparente com caixilhos
		for y in range(48, 170):
			for x in range(wx, wx + 192):
				c.img.set_pixel(x, y, Color(0, 0, 0, 0))
		c.rect(wx - 3, 45, 198, 3, Color("241e45"))
		c.rect(wx - 3, 170, 198, 4, Color("2a2350"))
		c.rect(wx - 3, 170, 198, 1, Color(Pal.NEON_C, 0.4))
		for mx in range(wx, wx + 193, 48):
			c.rect(mx - 1, 48, 2, 122, Color("0e0b1c"))
		c.rect(wx, 108, 192, 2, Color("0e0b1c"))
		# reflexo diagonal no vidro
		for k in 3:
			c.line(Vector2(wx + 20 + k * 60, 160), Vector2(wx + 60 + k * 60, 52), Color(1, 1, 1, 0.05), 1.5)
	# rodapé e baias com monitores acesos
	c.rect(0, 186, 480, 84, Pal.WALL_D)
	for bx in range(8, 480, 60):
		c.rect(bx, 196, 46, 44, Color("1b1735"))
		c.rect(bx, 196, 46, 2, Color("2c2752"))
		c.rect(bx + 12, 204, 14, 10, Color("0c0a18"))
		c.rect(bx + 13, 205, 12, 8, Color(Pal.NEON_C, 0.35 + _hash(bx, 1) * 0.3))
		c.rect(bx + 18, 214, 2, 4, Color("0c0a18"))
		c.rect(bx + 30, 210, 8, 6, Color("2a2550"))
	return c.img


# ------------------------------------------------------------------ blocos do cenário (16x16)

static func tile(kind: String, x: int, y: int, open_left: bool, open_right: bool) -> Image:
	var c := PixCanvas.new(T, T)
	var base := Color("1a1632")
	match kind:
		"top":
			c.rect(0, 0, T, T, Color("151129"))
			c.rect(0, 0, T, 4, Color("2a2552"))
			c.rect(0, 0, T, 1, Color(Pal.NEON_C, 0.85))
			c.rect(0, 1, T, 1, Color(Pal.NEON_C, 0.25))
			c.rect(0, 4, T, 1, Color("0d0a1c"))
			for k in 3:
				c.px(int(_hash(x, y, k) * 15), 7 + int(_hash(x, y, k + 5) * 7), Color("201b3d"))
		"under":
			c.rect(0, 0, T, T, base)
			c.rect(0, T - 2, T, 2, Color("2a2347"))
			c.rect(0, T - 1, T, 1, Color(Pal.NEON_P, 0.45))
		_:
			c.rect(0, 0, T, T, Color("120f24"))
			if (x + y) % 2 == 0:
				c.rect(0, 0, T, 1, Color("0c0a1a"))
				c.rect(0, 0, 1, T, Color("0c0a1a"))
			if _hash(x, y) > 0.8:
				c.px(3, 3, Color("2a2548"))
				c.px(12, 12, Color("2a2548"))
	if open_left:
		c.rect(0, 0, 1, T, Color(Pal.NEON_C, 0.3) if kind == "top" else Color("2a2552"))
	if open_right:
		c.rect(T - 1, 0, 1, T, Color("08070f"))
	return c.img


## Mesa de escritório (plataforma de mão única), 16 de largura.
static func desk(left_end: bool, right_end: bool) -> Image:
	var c := PixCanvas.new(T, 6)
	c.rect(0, 0, T, 3, Color("4b4570"))
	c.rect(0, 0, T, 1, Color("8b84c0"))
	c.rect(0, 3, T, 2, Color("2a2548"))
	c.rect(0, 5, T, 1, Color(Pal.NEON_P, 0.55))
	if left_end:
		c.rect(0, 0, 1, 5, Color("0d0a1c"))
	if right_end:
		c.rect(T - 1, 0, 1, 5, Color("0d0a1c"))
	return c.img


# ------------------------------------------------------------------ objetos de cenário (só visuais)

static func prop(kind: String, v: int = 0) -> Image:
	var c: PixCanvas
	match kind:
		"monitor":
			c = PixCanvas.new(14, 12)
			c.rect(1, 0, 12, 8, Color("1e1b33"))
			c.rect(2, 1, 10, 6, Color(Pal.NEON_C, 0.25))
			for i in 3:
				c.rect(3, 2 + i * 2, 2 + int(_hash(v, i) * 6), 1, Color(Pal.NEON_C, 0.8) if i != 1 else Color(Pal.NEON_P, 0.8))
			c.rect(6, 8, 2, 2, Color("1e1b33"))
			c.rect(4, 10, 6, 2, Color("2b2747"))
		"plant":
			c = PixCanvas.new(12, 20)
			c.rect(3, 14, 6, 6, Color("5a3d2e"))
			c.rect(3, 14, 6, 1, Color("7d5642"))
			for i in 7:
				var a := -1.2 + i * 0.4
				c.line(Vector2(6, 14), Vector2(6, 14) + Vector2(sin(a) * 6, -6 - absf(cos(a)) * 6), Color("2d8a5a") if i % 2 == 0 else Color("1f6a45"), 0.9)
		"cooler":
			c = PixCanvas.new(12, 26)
			c.rect(2, 10, 8, 16, Color("c9cfe0"))
			c.rect(2, 10, 8, 1, Color("eef1fa"))
			c.rect(5, 16, 2, 2, Pal.NEON_C)
			c.ellipse(6, 5, 4.5, 5.5, Color(0.45, 0.75, 1.0, 0.75))
			c.rect(4, 1, 4, 2, Color(0.8, 0.9, 1.0, 0.9))
		"cabinet":
			c = PixCanvas.new(14, 28)
			c.rect(0, 0, 14, 28, Color("3a3557"))
			for i in 3:
				c.rect(1, 1 + i * 9, 12, 8, Color("4a4470"))
				c.rect(5, 4 + i * 9, 4, 1, Color("8b84c0"))
		"rack":
			c = PixCanvas.new(22, 44)
			c.rect(0, 0, 22, 44, Color("15131f"))
			c.rect(1, 1, 20, 42, Color("1f1c2e"))
			for i in 9:
				c.rect(2, 2 + i * 4 + (i / 3), 18, 3, Color("2b2840"))
				c.px(4, 3 + i * 4 + (i / 3), Pal.NEON_G if _hash(i, v) > 0.35 else Pal.NEON_Y)
				c.px(6, 3 + i * 4 + (i / 3), Pal.NEON_C if _hash(i, v + 3) > 0.5 else Color("2b2840"))
		"coffee":
			c = PixCanvas.new(16, 26)
			c.rect(1, 0, 14, 26, Color("2b2a33"))
			c.rect(1, 0, 14, 2, Color("4a4858"))
			c.rect(3, 3, 10, 5, Color("101018"))
			PixelFont.blit(c.img, "", 0, 0, Color.WHITE)
			c.rect(4, 4, 8, 3, Color(Pal.NEON_O, 0.8))
			c.rect(4, 11, 8, 8, Color("0d0c12"))
			c.rect(6, 15, 4, 4, Color("f2f0ff"))
			c.rect(6, 16, 4, 1, Color("6b3f22"))
			c.rect(2, 22, 12, 2, Color("1a1920"))
		_:
			c = PixCanvas.new(2, 2)
	return c.finish()
