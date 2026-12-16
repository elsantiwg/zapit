extends Node
## Opciones del jugador (hoy solo pantalla completa). Se guardan con Platform
## bajo la clave "settings", separadas del progreso ("meta").

const SAVE_KEY := "settings"
const SAVE_VERSION := 1

var data: Dictionary = {}


func _ready() -> void:
	load_settings()


func load_settings() -> void:
	var loaded := Platform.load_data(SAVE_KEY)
	data = _migrate(loaded) if not loaded.is_empty() else _default_data()
	apply()


func save() -> void:
	Platform.save_data(SAVE_KEY, data)


## Aplica las opciones al juego (se llama al cargar y al cambiarlas).
func apply() -> void:
	Platform.set_fullscreen(is_fullscreen())


func is_fullscreen() -> bool:
	return bool(data.fullscreen)


func set_fullscreen(on: bool) -> void:
	data.fullscreen = on
	apply()
	save()


func _default_data() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"fullscreen": false,
	}


## Igual que MetaState: completa campos nuevos y sube la versión.
func _migrate(old: Dictionary) -> Dictionary:
	var result := _default_data()
	result.merge(old, true)
	result.version = SAVE_VERSION
	return result
