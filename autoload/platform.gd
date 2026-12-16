extends Node
## Única puerta del juego hacia la plataforma (guardado, logros).
## Para portar a Steam o Switch se crea otro backend y se elige aquí;
## ningún otro archivo del juego cambia.

var backend: PlatformBackend


func _init() -> void:
	backend = _pick_backend()


func save_data(key: String, data: Dictionary) -> bool:
	return backend.save_data(key, data)


func load_data(key: String) -> Dictionary:
	return backend.load_data(key)


func unlock_achievement(id: String) -> void:
	backend.unlock_achievement(id)


func set_fullscreen(on: bool) -> void:
	backend.set_fullscreen(on)


## false en plataformas donde el juego no puede cerrarse solo (p. ej. web).
func can_quit() -> bool:
	return backend.can_quit()


func quit() -> void:
	backend.quit()


## true en el editor y en exportaciones de depuración (para los atajos F2, F3…).
func is_debug_build() -> bool:
	return OS.is_debug_build()


## Solo para pruebas: guarda en una carpeta aparte (vacía al activarla),
## así la prueba rápida nunca toca el guardado real del jugador.
func use_test_profile() -> void:
	backend.use_test_profile()


func _pick_backend() -> PlatformBackend:
	# Más adelante:
	# if OS.has_feature("steam"): return SteamBackend.new()
	return LocalBackend.new()
