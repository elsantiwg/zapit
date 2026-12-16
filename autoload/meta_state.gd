extends Node
## Progresión permanente: Almacén, Oro, mejoras compradas, Mochila y arma activa elegida.
## Solo datos. Se guarda únicamente en puntos seguros (fin de partida,
## campamento), nunca durante el combate.
##
## Mejoras permanentes: este es el ÚNICO sitio que lee data.upgrades.
## Los demás sistemas preguntan con get_loadout_slots(), get_death_keep_count(),
## get_level_up_rerolls(), get_portal_duration() y get_active_weapon_id().

const SAVE_KEY := "meta"
const SAVE_VERSION := 2
const BASE_LOADOUT_SLOTS := 2
const PORTAL_DURATION := 30.0
const STABLE_PORTAL_DURATION := 60.0

var data: Dictionary = {}


func _ready() -> void:
	load_game()


func load_game() -> void:
	var loaded := Platform.load_data(SAVE_KEY)
	data = _migrate(loaded) if not loaded.is_empty() else _default_data()


func save_game() -> void:
	Platform.save_data(SAVE_KEY, data)


# --- Oro y Almacén -----------------------------------------------------------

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


# --- Mochila -----------------------------------------------------------------

## IDs que el jugador lleva en la Mochila al entrar a la mazmorra.
func get_loadout() -> Array:
	return data.loadout


func is_equipped(id: StringName) -> bool:
	return String(id) in data.loadout


## Mete un objeto del Almacén en la Mochila. Falla si no está en el Almacén,
## si ya va en la Mochila o si no quedan ranuras. No guarda (lo hace el Campamento).
func equip(id: StringName) -> bool:
	var key := String(id)
	if key not in data.storage or is_equipped(id) or data.loadout.size() >= get_loadout_slots():
		return false
	data.loadout.append(key)
	return true


func unequip(id: StringName) -> void:
	data.loadout.erase(String(id))


# --- Mejoras permanentes -------------------------------------------------------

func has_upgrade(id: StringName) -> bool:
	return int(data.upgrades.get(String(id), 0)) > 0


func can_buy(id: StringName) -> bool:
	var info := PermanentUpgrades.get_info(id)
	return not info.is_empty() and not has_upgrade(id) and get_gold() >= int(info.price)


## Compra una mejora: descuenta el Oro y guarda. Devuelve false si no se pudo.
func buy(id: StringName) -> bool:
	if not can_buy(id):
		return false
	add_gold(-int(PermanentUpgrades.get_info(id).price))
	data.upgrades[String(id)] = 1
	save_game()
	return true


## Ranura de mochila: 2 ranuras, 3 con la mejora.
func get_loadout_slots() -> int:
	return BASE_LOADOUT_SLOTS + (1 if has_upgrade(PermanentUpgrades.LOADOUT_SLOT) else 0)


## Bolsillo secreto: cuántos objetos encontrados se conservan al morir o abandonar.
func get_death_keep_count() -> int:
	return 1 if has_upgrade(PermanentUpgrades.SECRET_POCKET) else 0


## Ojo del Cartógrafo: cuántas veces por partida se pueden cambiar las opciones de nivel.
func get_level_up_rerolls() -> int:
	return 1 if has_upgrade(PermanentUpgrades.CARTOGRAPHER_EYE) else 0


## Portal estable: segundos (de reloj de partida) que dura un portal de extracción.
func get_portal_duration() -> float:
	return STABLE_PORTAL_DURATION if has_upgrade(PermanentUpgrades.STABLE_PORTAL) else PORTAL_DURATION


# --- Arma activa (Segunda arma inicial) -----------------------------------------

## Armas activas que el jugador puede elegir en el Campamento.
func get_unlocked_weapons() -> Array[StringName]:
	var result: Array[StringName] = [ActiveWeaponDB.DEFAULT]
	if has_upgrade(PermanentUpgrades.SECOND_WEAPON):
		result.append(ActiveWeaponDB.SECOND)
	return result


## Arma activa con la que empieza la partida (si no está desbloqueada, la de siempre).
func get_active_weapon_id() -> StringName:
	var id := StringName(data.active_weapon)
	return id if id in get_unlocked_weapons() else ActiveWeaponDB.DEFAULT


func set_active_weapon(id: StringName) -> void:
	if id in get_unlocked_weapons():
		data.active_weapon = String(id)


# --- Versionado ------------------------------------------------------------

func _default_data() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"gold": 0,
		"storage": [],
		"loadout": [],
		"upgrades": {},
		"active_weapon": String(ActiveWeaponDB.DEFAULT),
		"stats": {"runs": 0, "best_time": 0.0},
	}


## Cuando cambie el formato del guardado, se sube SAVE_VERSION y se añade
## aquí un paso de migración. Así nunca se rompen partidas antiguas.
func _migrate(old: Dictionary) -> Dictionary:
	var result := _default_data()
	result.merge(old, true)
	var version := int(result.get("version", 0))
	if version < 2:
		# v2: arma activa elegida en el Campamento. La Mochila no puede tener más
		# objetos que ranuras ni objetos que no estén en el Almacén.
		result.active_weapon = String(ActiveWeaponDB.DEFAULT)
		var slots := BASE_LOADOUT_SLOTS + (1 if int(result.upgrades.get(String(PermanentUpgrades.LOADOUT_SLOT), 0)) > 0 else 0)
		var loadout: Array = []
		for id: Variant in result.loadout:
			if id in result.storage and id not in loadout and loadout.size() < slots:
				loadout.append(id)
		result.loadout = loadout
		version = 2
	if version > SAVE_VERSION:
		push_warning("Guardado de una versión más nueva del juego (%d)" % version)
	result.version = SAVE_VERSION
	return result
