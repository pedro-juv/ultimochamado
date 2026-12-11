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
	_frames = sf
	return sf
