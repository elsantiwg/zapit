class_name PauseMenu
extends CanvasLayer
## Menú de pausa (acción "pause": Esc / Start). Continuar, Reiniciar, Abandonar (al campamento).
## Solo se abre durante la partida y si nada más tiene el juego pausado
## (panel de subida de nivel, pantalla de fin de partida).
## Reiniciar y Abandonar cuentan como abandonar: piden confirmación antes.

var is_open := false
var is_confirming := false

# Públicos para que la prueba rápida compruebe el foco.
var continue_button: Button
var confirm_no_button: Button

var _root: Control
var _main: VBoxContainer
var _confirm: VBoxContainer
var _pending_action: Callable


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("pause_menu")
	_build()
	_root.hide()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		if not is_open:
			try_open()
		elif is_confirming:
			_show_main()
		else:
			close()
	elif is_confirming and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_show_main()


func try_open() -> void:
	if not RunState.running or Game.has_any_pause():
		return
	is_open = true
	_root.show()
	Game.request_pause(&"pause_menu")
	_show_main()


func close() -> void:
	is_open = false
	is_confirming = false
	_root.hide()
	Game.release_pause(&"pause_menu")


func _show_main() -> void:
	is_confirming = false
	_confirm.hide()
	_main.show()
	continue_button.grab_focus()


func _ask_confirm(action: Callable) -> void:
	is_confirming = true
	_pending_action = action
	_main.hide()
	_confirm.show()
	confirm_no_button.grab_focus()  # "No" por defecto: abandonar cuesta Oro


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	_root.add_child(UiKit.dim())

	_main = UiKit.centered_column(_root)
	_main.add_child(UiKit.title("Pausa"))
	continue_button = UiKit.button("Continuar", close)
	_main.add_child(continue_button)
	_main.add_child(UiKit.button("Reiniciar", _ask_confirm.bind(Game.restart_run)))
	_main.add_child(UiKit.button("Abandonar (al campamento)", _ask_confirm.bind(Game.go_to_camp)))

	_confirm = UiKit.centered_column(_root)
	_confirm.add_child(UiKit.title("¿Abandonar la partida?"))
	_confirm.add_child(UiKit.label("Pierdes lo encontrado y la mitad del Oro.\nLa Mochila no se pierde.", 10, UiKit.MUTED))
	confirm_no_button = UiKit.button("No, seguir jugando", _show_main)
	_confirm.add_child(confirm_no_button)
	_confirm.add_child(UiKit.button("Sí, abandonar", func() -> void: _pending_action.call()))
	_confirm.hide()
