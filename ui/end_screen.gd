class_name EndScreen
extends CanvasLayer
## Pantalla de fin de partida: resultado, Oro y botones Reintentar / Menú (o tecla R).
## La partida ya terminó (RunState.end_run ya se llamó), así que salir de aquí no
## cuenta como abandonar.

var is_shown := false

# Público para que la prueba rápida compruebe el foco.
var retry_button: Button

var _root: Control
var _title: Label
var _detail: Label


func _ready() -> void:
	layer = 15
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("end_screen")
	_build()
	_root.hide()


func show_result(title: String, detail: String) -> void:
	_title.text = title
	_detail.text = detail
	is_shown = true
	_root.show()
	retry_button.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if is_shown and event.is_action_pressed("restart"):
		get_viewport().set_input_as_handled()
		Game.restart_run()


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	_root.add_child(UiKit.dim(0.6))

	var column := UiKit.centered_column(_root)
	_title = UiKit.title("", 18)
	column.add_child(_title)
	_detail = UiKit.label("", 10)
	column.add_child(_detail)
	column.add_child(Control.new())  # espacio
	retry_button = UiKit.button("Reintentar  (R)", Game.restart_run)
	column.add_child(retry_button)
	column.add_child(UiKit.button("Menú", Game.go_to_menu))
