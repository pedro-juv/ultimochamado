class_name SpriteLib
extends RefCounted
## Biblioteca de sprites em PNG (pasta res://sprites/).
## Se existir um PNG para a peça, ele é usado no lugar da arte gerada por código.
## Sem o arquivo, o jogo usa o desenho procedural de sempre (HeroArt, PrinterArt, WorldArt).
## Regras: ver sprites/LEIA-ME.md.

const ROOT := "res://sprites/"

## false = ignora os PNGs e usa só a arte do código (o exportador usa isso para regravar a pasta).
static var enabled := true


## Imagem de uma peça estática, ex.: "paper/paper". Retorna null se não houver arquivo.
## Usa load() (PNG importado pelo Godot), então funciona também no jogo exportado.
static func image(rel: String) -> Image:
	if not enabled:
		return null
	var path := ROOT + rel + ".png"
	if not ResourceLoader.exists(path):
		return null
	var tex := load(path) as Texture2D
	return tex.get_image() if tex != null else null


## Quadros de uma animação: sprites/<group>/<anim>/0.png, 1.png, ... (em ordem, sem buracos).
## Retorna lista vazia se a pasta da animação não existir ou não tiver o 0.png.
static func anim_images(group: String, anim: String) -> Array[Image]:
	var out: Array[Image] = []
	var i := 0
	while true:
		var img := image("%s/%s/%d" % [group, anim, i])
		if img == null:
			break
		out.append(img)
		i += 1
	return out


## Troca os quadros de cada animação de sf que tiver pasta própria em sprites/<group>/.
static func apply(sf: SpriteFrames, group: String) -> void:
	for anim in sf.get_animation_names():
		var imgs := anim_images(group, anim)
		if imgs.is_empty():
			continue
		sf.clear(anim)
		for img in imgs:
			sf.add_frame(anim, ImageTexture.create_from_image(img))
