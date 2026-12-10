class_name PixCanvas
extends RefCounted
## Tela de pintura em pixel art. Coordenadas são índices de pixel (o centro do pixel é o inteiro).

var img: Image
var w := 0
var h := 0
var glow_pixels: Array = []   # [Vector2i, Color] pintados depois do contorno


func _init(width: int, height: int) -> void:
	w = width
	h = height
	img = Image.create(width, height, false, Image.FORMAT_RGBA8)


func px(x: int, y: int, c: Color) -> void:
	if x < 0 or y < 0 or x >= w or y >= h or c.a <= 0.0:
		return
	if c.a >= 0.999:
		img.set_pixel(x, y, c)
	else:
		img.set_pixel(x, y, img.get_pixel(x, y).blend(c))


func get_px(x: int, y: int) -> Color:
	if x < 0 or y < 0 or x >= w or y >= h:
		return Color(0, 0, 0, 0)
	return img.get_pixel(x, y)


func rect(x: int, y: int, rw: int, rh: int, c: Color) -> void:
	for yy in range(y, y + rh):
		for xx in range(x, x + rw):
			px(xx, yy, c)


## Pincel redondo: raio 1.5 = bloco 3x3, raio 1.0 = cruz, raio < 1 = 1 pixel.
func disc(cx: float, cy: float, r: float, c: Color) -> void:
	var r2 := r * r
	for y in range(floori(cy - r), ceili(cy + r) + 1):
		for x in range(floori(cx - r), ceili(cx + r) + 1):
			var dx := x - cx
			var dy := y - cy
			if dx * dx + dy * dy <= r2 + 0.01:
				px(x, y, c)


func line(a: Vector2, b: Vector2, c: Color, r: float = 0.0) -> void:
	var n := maxi(ceili(a.distance_to(b) * 2.0), 1)
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		if r <= 0.5:
			px(roundi(p.x), roundi(p.y), c)
		else:
			disc(p.x, p.y, r, c)


func ellipse(cx: float, cy: float, rx: float, ry: float, c: Color) -> void:
	for y in range(floori(cy - ry), ceili(cy + ry) + 1):
		for x in range(floori(cx - rx), ceili(cx + rx) + 1):
			var dx := (x - cx) / maxf(rx, 0.01)
			var dy := (y - cy) / maxf(ry, 0.01)
			if dx * dx + dy * dy <= 1.0:
				px(x, y, c)


func poly(points: PackedVector2Array, c: Color) -> void:
	var r := Rect2(points[0], Vector2.ZERO)
	for p in points:
		r = r.expand(p)
	for y in range(floori(r.position.y), ceili(r.end.y) + 1):
		for x in range(floori(r.position.x), ceili(r.end.x) + 1):
			if Geometry2D.is_point_in_polygon(Vector2(x, y), points):
				px(x, y, c)


func glow(x: int, y: int, c: Color) -> void:
	glow_pixels.append([Vector2i(x, y), c])


## Contorno escuro de 1 pixel em volta de tudo que foi pintado.
func outline(c: Color = Pal.OUT) -> void:
	var src := img.duplicate()
	for y in h:
		for x in w:
			if src.get_pixel(x, y).a > 0.1:
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q := Vector2i(x, y) + d
				if q.x >= 0 and q.y >= 0 and q.x < w and q.y < h and src.get_pixel(q.x, q.y).a > 0.5:
					img.set_pixel(x, y, c)
					break


func finish(with_outline: bool = true) -> Image:
	if with_outline:
		outline()
	for g: Array in glow_pixels:
		var p: Vector2i = g[0]
		px(p.x, p.y, g[1])
	return img


func texture() -> ImageTexture:
	return ImageTexture.create_from_image(img)
