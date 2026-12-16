extends Node
## Progresión permanente: Almacén, Oro, mejoras compradas y Mochila.
## Solo datos. Se guarda únicamente en puntos seguros (fin de partida,
## campamento), nunca durante el combate.

const SAVE_KEY := "meta"
const SAVE_VERSION := 1
const BASE_LOADOUT_SLOTS := 2

var data: Dictionary = {}


func _ready() -> void:
	load_game()


func load_game() -> void:
	var loaded := Platform.load_data(SAVE_KEY)
	data = _migrate(loaded) if not loaded.is_empty() else _default_data()


func save_game() -> void:
	Platform.save_data(SAVE_KEY, data)


# --- Accesos cómodos -------------------------------------------------------

func get_gold() -> int:
	return int(data.gold)


func add_gold(amount: int) -> void:
	data.gold = get_gold() + amount


## IDs de los objetos guardados en el Almacén.
func get_storage() -> Array:
	return data.storage


## Añade objetos al Almacén. Un duplicado se convierte en Oro (no se acumula).
## Devuelve qué pasó, para el resumen de fin de partida:
## { "stored": [ids guardados], "duplicates": [ids repetidos], "gold": Oro por repetidos }
func store_items(ids: Array) -> Dictionary:
	var result := {"stored": [], "duplicates": [], "gold": 0}
	for raw_id: Variant in ids:
		var id := String(raw_id)  # el guardado usa String; RunState usa StringName
		if id in data.storage:
			var gold := ItemDB.duplicate_gold_value(StringName(id))
			add_gold(gold)
			result.gold += gold
			result.duplicates.append(id)
		else:
			data.storage.append(id)
			result.stored.append(id)
	return result


## IDs que el jugador lleva en la Mochila al entrar a la mazmorra.
func get_loadout() -> Array:
	return data.loadout


func get_loadout_slots() -> int:
	return BASE_LOADOUT_SLOTS + int(data.upgrades.get("ranura_mochila", 0))


# --- Versionado ------------------------------------------------------------

func _default_data() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"gold": 0,
		"storage": [],
		"loadout": [],
		"upgrades": {},
		"stats": {"runs": 0, "best_time": 0.0},
	}


## Cuando cambie el formato del guardado, se sube SAVE_VERSION y se añade
## aquí un paso de migración. Así nunca se rompen partidas antiguas.
func _migrate(old: Dictionary) -> Dictionary:
	var result := _default_data()
	result.merge(old, true)
	var version := int(result.get("version", 0))
	# if version < 2:
	#     result.nuevo_campo = valor_por_defecto
	#     version = 2
	if version > SAVE_VERSION:
		push_warning("Guardado de una versión más nueva del juego (%d)" % version)
	result.version = SAVE_VERSION
	return result
