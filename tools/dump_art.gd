extends SceneTree
## Exporta os sprites gerados para PNG (ampliados) para conferir a arte.
## Uso: godot --headless --path . -s res://tools/dump_art.gd

const OUT := "res://docs/art/"
const ZOOM := 6


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_sheet("hero", HeroArt.frames())
	if ClassDB.class_exists("Object") and ResourceLoader.exists("res://scripts/gfx/printer_art.gd"):
		var pa: GDScript = load("res://scripts/gfx/printer_art.gd")
		_sheet("printer", pa.call("small_frames"))
		_sheet("boss", pa.call("boss_frames"))
	quit()


func _sheet(file_name: String, sf: SpriteFrames) -> void:
	var anims := sf.get_animation_names()
	var cell := sf.get_frame_texture(anims[0], 0).get_image().get_size()
	var cols := 0
	for a in anims:
		cols = maxi(cols, sf.get_frame_count(a))
	var sheet := Image.create(cols * (cell.x + 2), anims.size() * (cell.y + 2), false, Image.FORMAT_RGBA8)
	sheet.fill(Color("26243a"))
	for r in anims.size():
		for f in sf.get_frame_count(anims[r]):
			var img := sf.get_frame_texture(anims[r], f).get_image()
			sheet.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(f * (cell.x + 2), r * (cell.y + 2)))
	sheet.resize(sheet.get_width() * ZOOM, sheet.get_height() * ZOOM, Image.INTERPOLATE_NEAREST)
	sheet.save_png(OUT + file_name + ".png")
	print("salvo ", file_name, " anims=", anims)
