class_name Scoreboard
extends RefCounted
## Placar: os 10 melhores resultados de cada fase, salvos em user://placar.json.
## Ordem: melhor nota (S > A > B > C) e, no empate, o menor tempo.

const MAX := 10
const RANK_ORDER := {"S": 0, "A": 1, "B": 2, "C": 3}
## Fases do jogo. Para uma fase nova, acrescente aqui e passe o id em Game.phase_id.
const PHASES := [
	{"id": "fase1", "title": "FASE 1", "name": "A IMPRESSORA POSSUÍDA"},
]

static var path := "user://placar.json"   # os testes trocam por um arquivo próprio


static func entries(phase_id: String) -> Array:
	var all := _load()
	var list: Variant = all.get(phase_id, [])
	return list if list is Array else []


## Registra um resultado. Devolve a posição no placar (1 a 10) ou 0 se não entrou.
static func add(phase_id: String, entry: Dictionary) -> int:
	var all := _load()
	var list: Array = all.get(phase_id, [])
	entry["id"] = "%d-%d" % [Time.get_unix_time_from_system(), randi() % 100000]
	list.append(entry)
	list.sort_custom(better)
	list = list.slice(0, MAX)
	all[phase_id] = list
	_save(all)
	for i in list.size():
		if list[i]["id"] == entry["id"]:
			return i + 1
	return 0


static func better(a: Dictionary, b: Dictionary) -> bool:
	var ra: int = RANK_ORDER.get(str(a.get("rank", "C")), 9)
	var rb: int = RANK_ORDER.get(str(b.get("rank", "C")), 9)
	if ra != rb:
		return ra < rb
	return float(a.get("time", 0.0)) < float(b.get("time", 0.0))


static func clear() -> void:
	DirAccess.remove_absolute(path)


static func format_time(t: float) -> String:
	return "%d:%02d" % [int(t) / 60, int(t) % 60]


static func _load() -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if data is Dictionary else {}


static func _save(all: Dictionary) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(all, "\t"))
