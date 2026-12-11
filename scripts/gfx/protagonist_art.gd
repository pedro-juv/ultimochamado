class_name ProtagonistArt
extends RefCounted
## Novo protagonista (teste): animações em PNG de res://sprites/protagonista/, geradas por
## tools/montar_heroi_jogo.py a partir dos quadros em alta resolução da folha do personagem.
## info.json traz a âncora (pés), o tamanho do quadro e o fps/repetição de cada animação.

const DIR := "res://sprites/protagonista/"

static var _frames: SpriteFrames
static var _info: Dictionary


static func info() -> Dictionary:
	if _info.is_empty() and FileAccess.file_exists(DIR + "info.json"):
		var data = JSON.parse_string(FileAccess.get_file_as_string(DIR + "info.json"))
		if data is Dictionary:
			_info = data
	return _info


static func available() -> bool:
	return not info().is_empty()


## Offset do AnimatedSprite2D (centered = false) para os pés ficarem na origem do nó.
static func offset() -> Vector2:
	var a: Array = info()["ancora"]
	return Vector2(-float(a[0]), -float(a[1]) - 1.0)


static func frames() -> SpriteFrames:
	if _frames != null:
		return _frames
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	var anims: Dictionary = info()["animacoes"]
	for anim: String in anims:
		var spec: Dictionary = anims[anim]
		sf.add_animation(anim)
		sf.set_animation_speed(anim, float(spec["fps"]))
		sf.set_animation_loop(anim, bool(spec["repete"]))
		for img in SpriteLib.anim_images("protagonista", anim):
			sf.add_frame(anim, ImageTexture.create_from_image(img))
	_apply_test_override(sf)
	_frames = sf
	return sf


## Pasta passada com "-- --teste-sprites=<pasta>" (gerada por tools/testar_animacoes.py), ou "".
static func test_dir() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--teste-sprites="):
			return arg.trim_prefix("--teste-sprites=")
	return ""


## Troca as animações que existirem na pasta de teste (mesmo canvas e âncora do info.json do jogo).
static func _apply_test_override(sf: SpriteFrames) -> void:
	var dir := test_dir()
	if dir == "":
		return
	var path := dir.path_join("info.json")
	var data = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	if not data is Dictionary:
		push_warning("teste-sprites: sem info.json em " + dir)
		return
	if data.get("ancora") != info()["ancora"] or data.get("tamanho") != info()["tamanho"]:
		push_warning("teste-sprites: âncora/tamanho diferentes do jogo; gere de novo com tools/testar_animacoes.py")
		return
	var anims: Dictionary = data["animacoes"]
	for anim: String in anims:
		if not sf.has_animation(anim):
			continue
		var imgs: Array[Image] = []
		for i in int(anims[anim]["quadros"]):
			var img := Image.load_from_file(dir.path_join(anim).path_join("%d.png" % i))
			if img != null:
				imgs.append(img)
		if imgs.is_empty():
			continue
		sf.clear(anim)
		sf.set_animation_speed(anim, float(anims[anim]["fps"]))
		sf.set_animation_loop(anim, bool(anims[anim]["repete"]))
		for img in imgs:
			sf.add_frame(anim, ImageTexture.create_from_image(img))
		print("teste-sprites: ", anim, " (", imgs.size(), " quadros) de ", dir)
