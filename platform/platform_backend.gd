class_name PlatformBackend
extends RefCounted
## Interfaz de plataforma. Cada plataforma (PC, Steam, Switch…) tiene su propia
## implementación. El resto del juego NUNCA llama a FileAccess ni a APIs de
## Steam directamente: siempre pasa por el autoload Platform.


## Guarda un diccionario bajo una clave ("meta", "settings"…). Devuelve true si funcionó.
func save_data(_key: String, _data: Dictionary) -> bool:
	push_error("PlatformBackend.save_data no implementado")
	return false


## Carga el diccionario de una clave. Devuelve {} si no existe o está dañado.
func load_data(_key: String) -> Dictionary:
	push_error("PlatformBackend.load_data no implementado")
	return {}


## Desbloquea un logro. En PC sin Steam solo deja constancia en consola.
func unlock_achievement(_id: String) -> void:
	pass


func set_fullscreen(_on: bool) -> void:
	pass


func can_quit() -> bool:
	return true


func quit() -> void:
	(Engine.get_main_loop() as SceneTree).quit()


## Cambia a un perfil de guardado aparte y vacío (solo pruebas).
func use_test_profile() -> void:
	push_error("PlatformBackend.use_test_profile no implementado")


func get_backend_name() -> String:
	return "base"
