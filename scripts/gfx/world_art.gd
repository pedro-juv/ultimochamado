class_name WorldArt
extends RefCounted
## Cenário em pixel art: escritório à noite, cidade com néon pela janela, piso, mesas e objetos.
## Escala do protagonista novo: tela 640x360 e blocos de 24 px.

const T := 24
const SW := 640   ## largura dos fundos (repetem na horizontal)
const SH := 360


static func _hash(x: int, y: int, s: int = 0) -> float:
	var n := (x * 374761393 + y * 668265263 + s * 2246822519) & 0x7fffffff
	n = ((n ^ (n >> 13)) * 1274126177) & 0x7fffffff
	return float(n % 1000) / 1000.0


# ------------------------------------------------------------------ fundo distante: cidade

static func city() -> Image:
	var src: Image = SpriteLib.image("world/city")
	if src != null:
		return src
	var c := PixCanvas.new(SW, SH)
	for y in SH:
		var k := clampf(float(y) / 270.0, 0.0, 1.0)
		c.rect(0, y, SW, 1, Color("0a0918").lerp(Color("2b1350"), k * k))
	# névoa rosada no horizonte
	for y in range(210, SH):
		c.rect(0, y, SW, 1, Color(Pal.NEON_P, 0.07 * clampf((y - 210) / 150.0, 0.0, 1.0)))
	# lua crescente com crateras
	c.disc(540, 70, 19, Color("2a2448"))
	c.disc(540, 70, 17, Color("d8d4f0"))
	c.disc(548, 63, 14, Color("2a2448").lerp(Color("d8d4f0"), 0.15))
	for p: Vector2i in [Vector2i(530, 76), Vector2i(534, 82), Vector2i(527, 68)]:
		c.px(p.x, p.y, Color("b4aed6"))
	c.disc(540, 70, 26, Color(0.85, 0.8, 1.0, 0.04))
	# estrelas (algumas com brilho em cruz)
	for i in 70:
		var sx := int(_hash(i, 1) * SW)
		var sy := int(_hash(i, 2) * 170)
		var a := 0.3 + _hash(i, 3) * 0.5
		c.px(sx, sy, Color(1, 1, 1, a))
		if _hash(i, 12) > 0.88:
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				c.px(sx + d.x, sy + d.y, Color(1, 1, 1, a * 0.35))
	# camada 1: silhuetas distantes
	var x := 0
	var i := 0
	while x < SW:
		var bw := 20 + int(_hash(i, 20) * 40)
		var bh := 130 + int(_hash(i, 21) * 140)
		c.rect(x, SH - bh, bw, bh, Color("120d26"))
		if _hash(i, 22) > 0.7:
			c.rect(x + bw / 2, SH - bh - 14, 1, 14, Color("120d26"))
			c.px(x + bw / 2, SH - bh - 15, Color(Pal.NEON_R, 0.8))
		x += bw - 3
		i += 1
	# camada 2: prédios médios com janelinhas apagadas
	x = 0
	i = 0
	while x < SW:
		var bw := 26 + int(_hash(i, 4) * 44)
		var bh := 100 + int(_hash(i, 5) * 150)
		var top := SH - bh
		c.rect(x, top, bw, bh, Color("160f2e"))
		for wy in range(top + 6, SH - 2, 8):
			for wx in range(x + 4, x + bw - 4, 6):
				if _hash(wx, wy, 31) > 0.86:
					c.rect(wx, wy, 2, 3, Color(Color("ffd27a"), 0.25))
		x += bw - 2
		i += 1
	# camada 3: prédios da frente, com janelas acesas, caixas d'água e letreiros
	x = 0
	i = 0
	while x < SW:
		var bw := 38 + int(_hash(i, 6) * 50)
		var bh := 60 + int(_hash(i, 7) * 170)
		var top := SH - bh
		c.rect(x, top, bw, bh, Color("1c1438"))
		c.rect(x, top, bw, 2, Color("2d2258"))
		c.rect(x + bw - 3, top + 2, 3, bh - 2, Color("150f2c"))   # lado na sombra
		for wy in range(top + 7, SH - 4, 9):
			for wx in range(x + 4, x + bw - 6, 7):
				var r := _hash(wx, wy, 9)
				if r > 0.7:
					var col := Color("ffd27a") if r > 0.9 else (Color("63e6ff") if r > 0.82 else Color("ff7ac8"))
					c.rect(wx, wy, 3, 4, Color(col, 0.5))
					c.rect(wx, wy, 3, 1, Color(col, 0.75))
				else:
					c.rect(wx, wy, 3, 4, Color("221a42"))
		# caixa d'água ou antena no telhado
		var roof := _hash(i, 13)
		if roof > 0.75:
			c.rect(x + 6, top - 9, 12, 9, Color("1c1438"))
			c.rect(x + 7, top - 3, 2, 3, Color("120d26"))
			c.rect(x + 15, top - 3, 2, 3, Color("120d26"))
		elif roof > 0.5:
			c.rect(x + bw - 10, top - 22, 1, 22, Color("2d2258"))
			c.px(x + bw - 10, top - 23, Pal.NEON_R)
		# letreiros de néon
		if _hash(i, 8) > 0.55 and bw > 46:
			var col := Pal.NEON_P if _hash(i, 10) > 0.5 else Pal.NEON_C
			var sy := top + 12
			c.rect(x + 5, sy - 1, bw - 10, 14, Color(col, 0.18))
			c.rect(x + 6, sy, bw - 12, 12, Color(col, 0.7))
			c.rect(x + 8, sy + 2, bw - 16, 8, Color("1c1438"))
			for lx in range(x + 10, x + bw - 10, 4):
				c.rect(lx, sy + 4, 2, 4, Color(1, 1, 1, 0.7) if _hash(lx, i, 14) > 0.3 else Color(col, 0.8))
		x += bw + int(_hash(i, 11) * 8)
		i += 1
	return c.img


# ------------------------------------------------------------------ fundo médio: parede do escritório com janelões

static func office_wall() -> Image:
	var src: Image = SpriteLib.image("world/wall")
	if src != null:
		return src
	var c := PixCanvas.new(SW, SH)
	c.rect(0, 0, SW, SH, Pal.WALL)
	# placas da parede
	for px0 in range(0, SW, 80):
		c.rect(px0, 0, 1, 279, Color(Pal.WALL_D, 0.6))
	# luminárias do teto da parede
	for lx in range(56, SW, 160):
		c.rect(lx, 36, 48, 4, Color("241e45"))
		c.rect(lx + 2, 40, 44, 2, Color("cfd8ff"))
		c.rect(lx - 4, 42, 56, 3, Color(0.8, 0.85, 1.0, 0.08))
	for wx: int in [32, 352]:
		var ww := 256
		# vidro transparente (a cidade aparece atrás)
		for y in range(72, 255):
			for xx in range(wx, wx + ww):
				c.img.set_pixel(xx, y, Color(0, 0, 0, 0))
		# persianas meio abaixadas em alguns vãos
		for k in 4:
			var pane := wx + k * 64
			var drop := int(_hash(wx, k, 3) * 70)
			if drop > 18:
				for sy in range(72, 72 + drop, 4):
					c.rect(pane, sy, 64, 3, Color("2d2850"))
					c.rect(pane, sy, 64, 1, Color("3d3768"))
				c.rect(pane + 30, 72 + drop, 4, 2, Color("8b84c0"))
		c.rect(wx - 4, 67, ww + 8, 5, Color("241e45"))
		c.rect(wx - 4, 67, ww + 8, 1, Color("3a3470"))
		c.rect(wx - 6, 255, ww + 12, 6, Color("2a2350"))
		c.rect(wx - 6, 255, ww + 12, 1, Color(Pal.NEON_C, 0.45))
		c.rect(wx - 6, 261, ww + 12, 3, Color(0, 0, 0, 0.25))
		for mx in range(wx, wx + ww + 1, 64):
			c.rect(mx - 1, 72, 3, 183, Color("0e0b1c"))
			c.rect(mx - 1, 72, 1, 183, Color("1d1838"))
		c.rect(wx, 160, ww, 3, Color("0e0b1c"))
		# reflexo diagonal no vidro
		for k in 4:
			c.line(Vector2(wx + 24 + k * 64, 248), Vector2(wx + 78 + k * 64, 80), Color(1, 1, 1, 0.05), 1.5)
			c.line(Vector2(wx + 34 + k * 64, 248), Vector2(wx + 84 + k * 64, 96), Color(1, 1, 1, 0.03), 0.5)
	# relógio de parede no pilar
	c.disc(320, 116, 11, Color("15122a"))
	c.disc(320, 116, 9, Color("d8d4f0"))
	c.line(Vector2(320, 116), Vector2(320, 109), Color("15122a"))
	c.line(Vector2(320, 116), Vector2(325, 119), Color("15122a"))
	c.px(320, 116, Pal.NEON_R)
	# quadro de avisos com post-its no outro pilar
	c.rect(612, 100, 48, 34, Color("4a3a2e"))
	c.rect(614, 102, 44, 30, Color("6b5442"))
	for k in 5:
		var col: Color = [Pal.NEON_Y, Pal.NEON_P, Pal.NEON_C, Pal.NEON_G, Pal.PAPER][k]
		c.rect(617 + k * 8, 105 + (k % 2) * 10, 6, 6, Color(col, 0.75))
	c.rect(-28, 100, 48, 34, Color("4a3a2e"))   # (metade que volta do outro lado na repetição)
	c.rect(0, 102, 18, 30, Color("6b5442"))
	c.rect(4, 115, 6, 6, Color(Pal.PAPER, 0.75))
	c.rect(12, 105, 6, 6, Color(Pal.NEON_C, 0.75))
	# rodapé e baias com monitores acesos
	c.rect(0, 279, SW, 81, Pal.WALL_D)
	c.rect(0, 279, SW, 2, Color("2c2752"))
	for bx in range(10, SW, 80):
		c.rect(bx, 294, 66, 66, Color("1b1735"))
		c.rect(bx, 294, 66, 3, Color("2c2752"))
		c.rect(bx, 294, 2, 66, Color("231e42"))
		c.rect(bx + 16, 304, 22, 15, Color("0c0a18"))
		c.rect(bx + 17, 305, 20, 13, Color(Pal.NEON_C, 0.3 + _hash(bx, 1) * 0.3))
		for ln in 3:
			c.rect(bx + 19, 307 + ln * 3, 4 + int(_hash(bx, ln) * 12), 1, Color(1, 1, 1, 0.25))
		c.rect(bx + 25, 319, 4, 5, Color("0c0a18"))
		c.rect(bx + 20, 324, 14, 2, Color("0c0a18"))
		c.rect(bx + 44, 314, 12, 9, Color("2a2550"))   # gaveteiro
		c.rect(bx + 44, 314, 12, 1, Color("3a3470"))
		c.rect(bx + 48, 318, 4, 1, Color("8b84c0"))
	return c.img


# ------------------------------------------------------------------ blocos do cenário (24x24)

static func tile(kind: String, x: int, y: int, open_left: bool, open_right: bool) -> Image:
	var src: Image = SpriteLib.image("world/tile_%s_%d%d" % [kind, int(open_left), int(open_right)])
	if src != null:
		return src
	var c := PixCanvas.new(T, T)
	match kind:
		"top":
			# piso: borda de néon, faixa iluminada e carpete escuro com textura
			c.rect(0, 0, T, T, Color("151129"))
			c.rect(0, 0, T, 6, Color("2a2552"))
			c.rect(0, 0, T, 1, Color(Pal.NEON_C, 0.9))
			c.rect(0, 1, T, 1, Color(Pal.NEON_C, 0.3))
			c.rect(0, 2, T, 1, Color("3a3470"))
			c.rect(0, 6, T, 1, Color("0d0a1c"))
			c.rect(0, 7, T, 3, Color("110d22"))
			for yy in range(12, T, 4):
				for xx in range((yy / 4) % 2 * 2, T, 4):
					c.px(xx, yy, Color("1a1532"))
			for k in 3:
				c.px(int(_hash(x, y, k) * 23), 11 + int(_hash(x, y, k + 5) * 12), Color("241e45"))
		"under":
			# face de baixo do teto: placa com saída de ar e friso rosa
			c.rect(0, 0, T, T, Color("1a1632"))
			c.rect(0, 0, 1, T - 4, Color("15122a"))
			if _hash(x, y, 4) > 0.55:
				c.rect(5, 6, 14, 8, Color("120f24"))
				for sy in range(7, 13, 2):
					c.rect(6, sy, 12, 1, Color("2a2347"))
			c.rect(0, T - 4, T, 3, Color("2a2347"))
			c.rect(0, T - 4, T, 1, Color("3a3060"))
			c.rect(0, T - 1, T, 1, Color(Pal.NEON_P, 0.5))
		_:
			c.rect(0, 0, T, T, Color("120f24"))
			if (x + y) % 2 == 0:
				c.rect(0, 0, T, 1, Color("0c0a1a"))
				c.rect(0, 0, 1, T, Color("0c0a1a"))
			else:
				c.rect(0, 12, T, 1, Color("0e0b1d"))
			if _hash(x, y) > 0.75:
				for p: Vector2i in [Vector2i(3, 3), Vector2i(20, 3), Vector2i(3, 20), Vector2i(20, 20)]:
					c.px(p.x, p.y, Color("2a2548"))
	if open_left:
		c.rect(0, 0, 1, T, Color(Pal.NEON_C, 0.3) if kind == "top" else Color("2a2552"))
	if open_right:
		c.rect(T - 1, 0, 1, T, Color("08070f"))
	return c.img


## Mesa de escritório (plataforma de mão única): um pedaço de 24x9 por bloco.
static func desk(left_end: bool, right_end: bool) -> Image:
	var src: Image = SpriteLib.image("world/desk_%d%d" % [int(left_end), int(right_end)])
	if src != null:
		return src
	var c := PixCanvas.new(T, 9)
	c.rect(0, 0, T, 4, Color("4b4570"))
	c.rect(0, 0, T, 1, Color("8b84c0"))
	c.rect(0, 1, T, 1, Color("615b93"))
	c.rect(0, 4, T, 3, Color("2a2548"))
	c.rect(0, 7, T, 1, Color(Pal.NEON_P, 0.6))
	c.rect(0, 8, T, 1, Color(0, 0, 0, 0.35))
	if left_end:
		c.rect(0, 0, 1, 8, Color("0d0a1c"))
		c.px(1, 1, Color("a9a2de"))
	if right_end:
		c.rect(T - 1, 0, 1, 8, Color("0d0a1c"))
	return c.img


# ------------------------------------------------------------------ objetos de cenário (só visuais)

static func prop(kind: String, v: int = 0) -> Image:
	var src: Image = SpriteLib.image("world/prop_%s" % kind)
	if src != null:
		return src
	var c: PixCanvas
	match kind:
		"monitor":
			c = PixCanvas.new(24, 20)
			c.rect(1, 0, 22, 14, Color("1e1b33"))
			c.rect(1, 0, 22, 1, Color("34305a"))
			c.rect(2, 1, 20, 12, Color(Pal.NEON_C, 0.18))
			for i in 4:
				var col := Color(Pal.NEON_C, 0.85) if i != 2 else Color(Pal.NEON_P, 0.85)
				c.rect(4 + (i % 2) * 2, 3 + i * 2, 3 + int(_hash(v, i) * 10), 1, col)
			c.px(4, 11, Pal.WHITE)
			c.rect(10, 14, 4, 3, Color("1e1b33"))
			c.rect(6, 17, 12, 3, Color("2b2747"))
			c.rect(6, 17, 12, 1, Color("4b4570"))
		"plant":
			c = PixCanvas.new(20, 30)
			c.rect(5, 21, 10, 9, Color("5a3d2e"))
			c.rect(4, 20, 12, 2, Color("7d5642"))
			c.rect(12, 22, 3, 8, Color("452e22"))
			c.rect(6, 22, 1, 6, Color("8a6550"))
			for i in 9:
				var a := -1.3 + i * 0.32
				var ln := 8.0 + absf(cos(a)) * 6.0
				var tip := Vector2(10, 20) + Vector2(sin(a) * ln * 0.75, -ln)
				c.line(Vector2(10, 20), tip, Color("2d8a5a") if i % 2 == 0 else Color("1f6a45"), 0.9)
				c.px(roundi(tip.x), roundi(tip.y), Color("49b37a"))
		"cooler":
			c = PixCanvas.new(18, 40)
			c.rect(3, 15, 12, 25, Color("c9cfe0"))
			c.rect(3, 15, 12, 1, Color("eef1fa"))
			c.rect(12, 16, 3, 24, Color("9aa1b8"))
			c.rect(5, 21, 3, 3, Pal.NEON_C)
			c.rect(10, 21, 3, 3, Pal.NEON_R)
			c.rect(5, 28, 8, 1, Color("7a8098"))
			c.rect(3, 37, 12, 3, Color("8a90a8"))
			c.ellipse(9, 8, 6.5, 7.0, Color(0.45, 0.75, 1.0, 0.8))
			c.rect(5, 4, 1, 7, Color(1, 1, 1, 0.6))
			c.rect(7, 0, 4, 2, Color(0.8, 0.9, 1.0, 0.95))
			c.glow(9, 10, Color(0.7, 0.9, 1.0, 0.6))
		"cabinet":
			c = PixCanvas.new(22, 42)
			c.rect(0, 0, 22, 42, Color("3a3557"))
			c.rect(0, 0, 22, 2, Color("55507d"))
			c.rect(19, 2, 3, 40, Color("2e2a48"))
			for i in 3:
				var dy := 3 + i * 13
				c.rect(1, dy, 18, 12, Color("4a4470"))
				c.rect(1, dy, 18, 1, Color("5a5485"))
				c.rect(4, dy + 2, 6, 3, Color(Pal.PAPER, 0.7))
				c.rect(7, dy + 7, 6, 2, Color("8b84c0"))
				c.rect(7, dy + 9, 6, 1, Color("2e2a48"))
		"rack":
			c = PixCanvas.new(34, 66)
			c.rect(0, 0, 34, 66, Color("15131f"))
			c.rect(2, 2, 30, 61, Color("1f1c2e"))
			c.rect(2, 2, 30, 1, Color("34304a"))
			for i in 12:
				var uy := 4 + i * 5
				c.rect(3, uy, 28, 4, Color("2b2840"))
				c.rect(3, uy, 28, 1, Color("3a3654"))
				c.px(5, uy + 2, Pal.NEON_G if _hash(i, v) > 0.35 else Pal.NEON_Y)
				c.px(7, uy + 2, Pal.NEON_C if _hash(i, v + 3) > 0.5 else Color("2b2840"))
				for vx in range(14, 30, 3):
					c.px(vx, uy + 2, Color("15131f"))
			c.rect(2, 63, 5, 3, Color("0c0b12"))
			c.rect(27, 63, 5, 3, Color("0c0b12"))
		"coffee":
			c = PixCanvas.new(24, 40)
			c.rect(2, 0, 20, 40, Color("2b2a33"))
			c.rect(2, 0, 20, 3, Color("4a4858"))
			c.rect(19, 3, 3, 37, Color("222129"))
			c.rect(5, 5, 14, 8, Color("101018"))
			c.rect(6, 6, 12, 6, Color(Pal.NEON_O, 0.8))
			for k in 3:
				c.rect(7 + k * 4, 8, 2, 2, Color("101018"))
			c.px(6, 15, Pal.NEON_G)
			c.px(9, 15, Pal.NEON_R)
			c.rect(5, 18, 14, 13, Color("0d0c12"))
			c.rect(11, 18, 2, 3, Color("4a4858"))
			c.rect(9, 24, 6, 6, Color("f2f0ff"))
			c.rect(9, 25, 6, 1, Color("6b3f22"))
			c.px(15, 26, Color("f2f0ff"))
			c.px(15, 27, Color("f2f0ff"))
			c.rect(4, 31, 16, 2, Color("1a1920"))
			c.rect(4, 35, 16, 2, Color("3a3946"))
			c.glow(11, 21, Color(1, 1, 1, 0.35))
			c.glow(12, 22, Color(1, 1, 1, 0.25))
		"chair":
			c = PixCanvas.new(20, 28)
			c.rect(4, 0, 11, 14, Color("2a2548"))
			c.rect(4, 0, 11, 1, Color("4b4570"))
			c.rect(14, 1, 1, 13, Color("1c1934"))
			c.rect(2, 14, 15, 4, Color("2a2548"))
			c.rect(2, 14, 15, 1, Color("4b4570"))
			c.rect(9, 18, 2, 6, Color("4b4570"))
			c.rect(3, 24, 14, 2, Color("3a3557"))
			for wx: int in [3, 10, 16]:
				c.rect(wx - 1, 26, 2, 2, Color("15131f"))
		"bin":
			c = PixCanvas.new(14, 16)
			c.rect(1, 3, 12, 13, Color("3a3557"))
			c.rect(1, 3, 12, 1, Color("55507d"))
			for sx in range(3, 12, 3):
				c.rect(sx, 5, 1, 10, Color("2e2a48"))
			c.disc(5, 2, 2.2, Pal.PAPER)
			c.disc(9, 2, 1.8, Color("c9c6bb"))
		"lamp", "lamp_short":
			# luminária pendurada por dois fios (a longa desce até aparecer na tela)
			var wire := 36 if kind == "lamp" else 5
			c = PixCanvas.new(50, wire + 7)
			c.rect(8, 0, 1, wire, Color("2a2548"))
			c.rect(41, 0, 1, wire, Color("2a2548"))
			c.rect(2, wire, 46, 4, Color("2a2548"))
			c.rect(2, wire, 46, 1, Color("4b4570"))
			c.rect(4, wire + 4, 42, 2, Color("e8ecff"))
			for gx in range(4, 46):
				c.glow(gx, wire + 6, Color(0.85, 0.9, 1.0, 0.35))
		"light_cone":
			# cone de luz da luminária (sem contorno, bem transparente)
			c = PixCanvas.new(120, 150)
			for y in 150:
				var half := 22.0 + y * 0.25
				var a := 0.075 * (1.0 - float(y) / 150.0)
				c.rect(int(60 - half), y, int(half * 2.0), 1, Color(0.75, 0.85, 1.0, a))
			return c.img
		_:
			c = PixCanvas.new(2, 2)
	return c.finish()
