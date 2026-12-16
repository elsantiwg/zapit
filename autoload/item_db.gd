extends Node
## Catálogo de objetos raros. Para añadir uno nuevo:
## 1. Crea su script de efecto en res://items/effects/ (hereda de ItemEffect).
## 2. Crea su .tres en res://items/data/ (clic derecho > Nuevo recurso > ItemData).
## 3. Añádelo a esta lista.

var _items: Array[ItemData] = [
	preload("res://items/data/ancla.tres"),
	preload("res://items/data/corazon_golem.tres"),
	preload("res://items/data/arcabuz_verdugo.tres"),
	preload("res://items/data/espejo_agrietado.tres"),
	preload("res://items/data/linterna_almas.tres"),
	preload("res://items/data/reloj_ermitano.tres"),
]

var _by_id: Dictionary = {}


func _ready() -> void:
	for item in _items:
		_by_id[item.id] = item


func get_item(id: StringName) -> ItemData:
	return _by_id.get(id)


func all_items() -> Array[ItemData]:
	return _items


## Probabilidad de cada rareza en un cofre (Común, Poco común, Raro, Legendario).
const CHEST_RARITY_WEIGHTS := [60.0, 30.0, 10.0, 0.0]


## Sortea el objeto de un cofre: primero la rareza (CHEST_RARITY_WEIGHTS), luego un
## objeto de esa rareza. Las rarezas sin objetos disponibles se quitan del sorteo y
## el resto se reparte en proporción. Nunca da uno de `exclude` (los activos).
## Devuelve &"" si no queda ninguno (el cofre da Oro).
func roll_chest_item(exclude: Array[StringName], rng: RandomNumberGenerator = null) -> StringName:
	var by_rarity: Array = [[], [], [], []]
	for item in _items:
		if item.id not in exclude:
			by_rarity[item.rarity].append(item)
	var total := 0.0
	for r in by_rarity.size():
		if not by_rarity[r].is_empty():
			total += CHEST_RARITY_WEIGHTS[r]
	if total <= 0.0:
		return &""
	var pick := (rng.randf() if rng else randf()) * total
	for r in by_rarity.size():
		if by_rarity[r].is_empty():
			continue
		pick -= CHEST_RARITY_WEIGHTS[r]
		if pick < 0.0:
			var pool: Array = by_rarity[r]
			var index := (rng.randi() if rng else randi()) % pool.size()
			return (pool[index] as ItemData).id
	return &""


## Oro que da un objeto repetido (se convierte en vez de acumularse).
func duplicate_gold_value(id: StringName) -> int:
	var item := get_item(id)
	if item == null:
		return 0
	return [10, 25, 60, 150][item.rarity]
