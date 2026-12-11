class_name ProtagonistArt
extends RefCounted
## Novo protagonista (teste): animações em PNG de res://sprites/protagonista/, geradas por
## tools/montar_heroi_jogo.py a partir dos quadros em alta resolução da folha do personagem.
## info.json traz a âncora (pés), o tamanho do quadro e o fps/repetição de cada animação.
## Animação com "loop_desde": N vira duas: <anim> (quadros 0..N-1, toca uma vez) e <anim>_loop
## (quadros N.., repete, fps "fps_loop"). O Hero toca a primeira e emenda na segunda.
## "duracoes_ms": [..] dá o tempo de cada quadro (ex.: copiado de um GIF) no lugar do fps.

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
		_set_anim(sf, anim, anims[anim], SpriteLib.anim_images("protagonista", anim))
	_apply_test_override(sf)
	_frames = sf
	return sf


## Cria (ou troca) a animação; com "loop_desde" separa a introdução do trecho que se repete.
static func _set_anim(sf: SpriteFrames, anim: String, spec: Dictionary, imgs: Array[Image]) -> void:
	var loop_name := anim + "_loop"
	for a in [anim, loop_name]:
		if sf.has_animation(a):
			sf.remove_animation(a)
	var split := int(spec.get("loop_desde", 0))
	if split <= 0 or split >= imgs.size():
		split = imgs.size()
	# com tempo por quadro: 100 "quadros por segundo" e cada quadro dura ms/10 unidades
	var durs: Array = spec.get("duracoes_ms", [])
	var timed := durs.size() == imgs.size()
	sf.add_animation(anim)
	sf.set_animation_speed(anim, 100.0 if timed else float(spec["fps"]))
	sf.set_animation_loop(anim, bool(spec["repete"]) and split == imgs.size())
	for i in split:
		sf.add_frame(anim, ImageTexture.create_from_image(imgs[i]), float(durs[i]) / 10.0 if timed else 1.0)
	if split < imgs.size():
		sf.add_animation(loop_name)
		sf.set_animation_speed(loop_name, 100.0 if timed else float(spec.get("fps_loop", spec["fps"])))
		sf.set_animation_loop(loop_name, true)
		for i in range(split, imgs.size()):
			sf.add_frame(loop_name, ImageTexture.create_from_image(imgs[i]), float(durs[i]) / 10.0 if timed else 1.0)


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
		_set_anim(sf, anim, anims[anim], imgs)
		print("teste-sprites: ", anim, " (", imgs.size(), " quadros) de ", dir)
