class_name EndScreen
extends CanvasLayer
## Pantalla de fin de partida: resumen (objetos asegurados / perdidos, Oro) y
## botones Al campamento (con el foco) / Reintentar (o tecla R) / Menú.
## La partida ya terminó (RunState.end_run ya se llamó), así que salir de aquí no
## cuenta como abandonar.

const SECURED_COLOR := Color("5fcf6b")
const LOST_COLOR := Color("e0574a")

var is_shown := false

# Públicos para que la prueba rápida compruebe el foco.
var camp_button: Button
var retry_button: Button

var _root: Control
var _title: Label
var _lines: VBoxContainer


func _ready() -> void:
	layer = 15
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("end_screen")
	_build()
	_root.hide()


## `summary` es RunState.last_summary.
func show_summary(title: String, summary: Dictionary) -> void:
	_title.text = title
	for child in _lines.get_children():
		child.queue_free()
	var secured: Array = summary.get("secured", [])
	var duplicates: Array = summary.get("duplicates", [])
	var lost: Array = summary.get("lost", [])
	var rescued: Array = summary.get("rescued", [])
	if summary.get("result") == "fled":
		_add_line("Huiste a tiempo: el tesoro del jefe se queda en la cripta.", UiKit.MUTED)
	if not secured.is_empty():
		_add_line("Asegurados: " + _names(secured), SECURED_COLOR)
	if not duplicates.is_empty():
		_add_line("Repetidos → Oro: %s (+%d)" % [_names(duplicates), int(summary.duplicate_gold)], UiKit.ACCENT)
	if not rescued.is_empty():
		_add_line("Salvado por el Bolsillo: " + _names(rescued), SECURED_COLOR)
	if not lost.is_empty():
		_add_line("Perdidos: " + _names(lost), LOST_COLOR)
	if secured.is_empty() and duplicates.is_empty() and lost.is_empty() and rescued.is_empty():
		_add_line("No encontraste objetos.", UiKit.MUTED)
	var gold_text := "Oro: +%d" % int(summary.get("gold_gained", 0))
	if int(summary.get("gold_lost", 0)) > 0:
		gold_text += "  (perdiste %d)" % int(summary.gold_lost)
	_add_line(gold_text, UiKit.ACCENT)
	var loadout: Array = summary.get("loadout", [])
	if not loadout.is_empty():
		_add_line("Mochila (a salvo): " + _names(loadout), UiKit.MUTED)
	_add_line("Oro en el almacén: %d" % MetaState.get_gold(), UiKit.MUTED)
	is_shown = true
	_root.show()
	camp_button.grab_focus()


func _names(ids: Array) -> String:
	var names: Array[String] = []
	for id: Variant in ids:
		var item := ItemDB.get_item(StringName(id))
		names.append(item.display_name if item else String(id))
	return ", ".join(names)


func _add_line(text: String, color: Color) -> void:
	_lines.add_child(UiKit.label(text, 10, color))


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
	_lines = VBoxContainer.new()
	_lines.add_theme_constant_override("separation", 2)
	column.add_child(_lines)
	column.add_child(Control.new())  # espacio
	camp_button = UiKit.button("Al campamento", Game.go_to_camp)
	column.add_child(camp_button)
	retry_button = UiKit.button("Reintentar  (R)", Game.restart_run)
	column.add_child(retry_button)
	column.add_child(UiKit.button("Menú", Game.go_to_menu))
