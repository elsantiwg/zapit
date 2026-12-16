class_name LocalBackend
extends PlatformBackend
## Guardado local en user:// como JSON.
## Funciona en PC (Windows/Linux/Mac) y en web (allí user:// vive en el
## almacenamiento del navegador).
##
## Escritura segura: se escribe en <clave>.tmp, el archivo anterior pasa a
## <clave>.bak y luego el .tmp se renombra. Si el juego se cierra a mitad de
## escritura, el guardado anterior sigue intacto.

const DIR := "user://saves"
const TEST_DIR := "user://saves_test"

var _dir := DIR


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(_dir)


func use_test_profile() -> void:
	_dir = TEST_DIR
	DirAccess.make_dir_recursive_absolute(_dir)
	for file_name in DirAccess.get_files_at(_dir):
		DirAccess.remove_absolute(_dir.path_join(file_name))


func set_fullscreen(on: bool) -> void:
	DisplayServer.window_set_mode(
			DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED)


func can_quit() -> bool:
	# En web el juego vive en una pestaña: no puede cerrarse solo.
	return not OS.has_feature("web")


func save_data(key: String, data: Dictionary) -> bool:
	var final_path := _path(key)
	var tmp_path := final_path + ".tmp"
	var bak_path := final_path + ".bak"

	var file := FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		push_error("No se pudo escribir %s (error %d)" % [tmp_path, FileAccess.get_open_error()])
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.close()

	if FileAccess.file_exists(final_path):
		if FileAccess.file_exists(bak_path):
			DirAccess.remove_absolute(bak_path)
		DirAccess.rename_absolute(final_path, bak_path)
	var err := DirAccess.rename_absolute(tmp_path, final_path)
	if err != OK:
		push_error("No se pudo renombrar el guardado (error %d)" % err)
		return false
	return true


func load_data(key: String) -> Dictionary:
	var data := _read_json(_path(key))
	if data.is_empty():
		# Si el principal está dañado o no existe, intentamos la copia de respaldo.
		data = _read_json(_path(key) + ".bak")
	return data


func unlock_achievement(id: String) -> void:
	print("[Logro] ", id)


func get_backend_name() -> String:
	return "local"


func _path(key: String) -> String:
	return "%s/%s.json" % [_dir, key]


func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var text := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		return parsed
	push_warning("Guardado dañado o ilegible: " + path)
	return {}
