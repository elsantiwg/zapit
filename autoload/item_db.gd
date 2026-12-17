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
	# Legendarios: solo salen en el cofre del jefe (CHEST_RARITY_WEIGHTS les da 0).
	preload("res://items/data/dado_necio.tres"),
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


## Probabilidad de que el cofre del jefe dé un Legendario (si no, un Raro).
const BOSS_LEGENDARY_CHANCE := 0.25


## Sortea el objeto del cofre del jefe: BOSS_LEGENDARY_CHANCE de Legendario y, si no,
## un Raro garantizado. Si no queda de la rareza sorteada, da de la otra.
## Nunca da uno de `exclude` (los activos). Devuelve &"" si no queda ninguno (da Oro).
func roll_boss_item(exclude: Array[StringName], rng: RandomNumberGenerator = null) -> StringName:
	var legendary: Array[ItemData] = []
	var rare: Array[ItemData] = []
	for item in _items:
		if item.id in exclude:
			continue
		if item.rarity == ItemData.Rarity.LEGENDARY:
			legendary.append(item)
		elif item.rarity == ItemData.Rarity.RARE:
			rare.append(item)
	var want_legendary := (rng.randf() if rng else randf()) < BOSS_LEGENDARY_CHANCE
	var pool := legendary if want_legendary else rare
	if pool.is_empty():
		pool = rare if want_legendary else legendary
	if pool.is_empty():
		return &""
	return pool[(rng.randi() if rng else randi()) % pool.size()].id


## Oro que da un objeto repetido (se convierte en vez de acumularse).
func duplicate_gold_value(id: StringName) -> int:
	var item := get_item(id)
	if item == null:
		return 0
	return [10, 25, 60, 150][item.rarity]
