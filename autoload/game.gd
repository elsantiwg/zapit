extends Node
## Flujo del juego: única puerta para cambiar de escena y única dueña de la pausa.
##
## Escenas: ningún botón ni script llama a change_scene_to_file; todos llaman
## a go_to_menu() / start_run() / restart_run(). Cuando exista el Campamento,
## solo cambia start_run().
##
## Pausa: cada sistema pide la pausa con un motivo (request_pause) y solo quita
## el suyo (release_pause). El árbol está pausado mientras quede algún motivo:
##   &"level_up"   panel de subida de nivel
##   &"pause_menu" menú de pausa (Esc / Start)
##   &"run_end"    pantalla de fin de partida (se borra al cambiar de escena)

const MENU_SCENE := "res://menu/main_menu.tscn"
const RUN_SCENE := "res://run/run.tscn"

var _pause_reasons: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Cerrar la ventana a mitad de partida cuenta como abandonar (ver quit_game()).
	get_tree().set_auto_accept_quit(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		quit_game()


# --- Escenas -----------------------------------------------------------------

func go_to_menu() -> void:
	abandon_run()
	_change_scene(MENU_SCENE)


## Empieza una partida. Hoy va directo a la mazmorra; más adelante, al Campamento.
func start_run() -> void:
	abandon_run()
	_change_scene(RUN_SCENE)


func restart_run() -> void:
	start_run()


## Si hay una partida en curso, la cierra con las reglas de muerte
## (se pierde lo encontrado y el 50 % del Oro; la Mochila nunca).
func abandon_run() -> void:
	if RunState.running:
		RunState.end_run("abandoned")


func quit_game() -> void:
	abandon_run()
	Platform.quit()


func _change_scene(path: String) -> void:
	_pause_reasons.clear()
	_update_pause()
	get_tree().change_scene_to_file(path)


# --- Pausa -------------------------------------------------------------------

func request_pause(reason: StringName) -> void:
	_pause_reasons[reason] = true
	_update_pause()


func release_pause(reason: StringName) -> void:
	_pause_reasons.erase(reason)
	_update_pause()


func is_paused_for(reason: StringName) -> bool:
	return _pause_reasons.has(reason)


func has_any_pause() -> bool:
	return not _pause_reasons.is_empty()


func _update_pause() -> void:
	get_tree().paused = has_any_pause()
