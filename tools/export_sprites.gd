extends SceneTree
## Exporta TODOS os sprites gerados por código para PNG em res://sprites/ (tamanho original, sem ampliar).
## Esses arquivos viram a arte do jogo: o SpriteLib lê de volta e usa no lugar da arte procedural.
## Uso: godot --headless --path . -s res://tools/export_sprites.gd
## Atenção: rode de novo só se quiser "recongelar" a arte atual; isso sobrescreve os PNGs existentes.

const ROOT := "res://sprites/"


func _init() -> void:
	SpriteLib.enabled = false   # exporta a arte do código, não os PNGs que já estão na pasta
	# inimigos: uma pasta por animação, um PNG por quadro (o protagonista vem de tools/montar_heroi_jogo.py)
	_frames("printer", PrinterArt.small_frames())
	_frames("boss", PrinterArt.boss_frames())

	# papel
	_save("paper/paper", PrinterArt.paper_tex().get_image())
	_save("paper/paper_friendly", PrinterArt.paper_tex(true).get_image())

	# cenário (fundos, tiles, mesas e objetos)
	_save("world/city", WorldArt.city())
	_save("world/wall", WorldArt.office_wall())
	for kind in ["top", "under", "fill"]:
		for ol in [0, 1]:
			for orr in [0, 1]:
				_save("world/tile_%s_%d%d" % [kind, ol, orr], WorldArt.tile(kind, 0, 0, ol == 1, orr == 1))
	for l in [0, 1]:
		for r in [0, 1]:
			_save("world/desk_%d%d" % [l, r], WorldArt.desk(l == 1, r == 1))
	for kind in ["monitor", "plant", "cooler", "cabinet", "rack", "coffee", "chair", "bin", "lamp", "lamp_short", "light_cone"]:
		_save("world/prop_%s" % kind, WorldArt.prop(kind, 0))

	print("sprites exportados para ", ProjectSettings.globalize_path(ROOT))
	quit()


func _frames(group: String, sf: SpriteFrames) -> void:
	for anim in sf.get_animation_names():
		for i in sf.get_frame_count(anim):
			_save("%s/%s/%d" % [group, anim, i], sf.get_frame_texture(anim, i).get_image())


func _save(rel: String, img: Image) -> void:
	var path := ROOT + rel + ".png"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path).get_base_dir())
	img.save_png(ProjectSettings.globalize_path(path))
