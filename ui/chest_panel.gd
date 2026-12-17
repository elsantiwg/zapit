class_name ChestPanel
extends CanvasLayer
## Panel del cofre: pausa el juego y muestra el objeto raro (nombre, rareza con su
## color, descripción). El objeto se activa al instante con RunState.add_item(id, true)
## y queda "sin asegurar". Se puede dejar a cambio de un poco de Oro.
## Si el cofre no tenía objeto, muestra el Oro que dio.

## Al abrirse ignora la entrada un momento para no elegir sin querer.
const INPUT_DELAY := 0.35
## Oro por dejar el objeto.
const REJECT_GOLD := 15
const DEFAULT_TITLE := "¡Un cofre!"
const BOSS_TITLE := "¡El tesoro del Carcelero!"

var is_open := false
## Objeto mostrado ahora (null si el cofre dio Oro).
var current_item: ItemData

# Públicos para que la prueba rápida compruebe el foco.
var accept_button: Button
var reject_button: Button

var _root: Control
var _title: Label
var _card: PanelContainer
var _rarity: Label
var _name: Label
var _desc: Label
var _note: Label
var _input_delay_left := 0.0


func _ready() -> void:
	layer = 12
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("chest_panel")
	_build()
	_root.hide()
	# Si la partida termina (p. ej. abandonar), el panel no se queda detrás del resumen.
	EventBus.run_ended.connect(func(_result: String) -> void:
		if is_open:
			_close())


func open_item(item: ItemData, title := DEFAULT_TITLE) -> void:
	current_item = item
	_title.text = title
	RunState.add_item(item.id, true)
	_rarity.text = item.rarity_name()
	_rarity.add_theme_color_override("font_color", item.rarity_color())
	_name.text = item.display_name
	_name.add_theme_color_override("font_color", item.rarity_color())
	_desc.text = item.description
	_note.text = "Sin asegurar: extrae para conservarlo."
	accept_button.text = "¡A por ello!"
	reject_button.text = "Dejarlo (+%d Oro)" % REJECT_GOLD
	reject_button.show()
	_card.add_theme_stylebox_override("panel", UiKit.style(item.rarity_color(), 2))
	_show()


func open_gold(amount: int, title := DEFAULT_TITLE) -> void:
	current_item = null
	_title.text = title
	RunState.add_gold(amount)
	_rarity.text = "Cofre"
	_rarity.add_theme_color_override("font_color", UiKit.MUTED)
	_name.text = "+%d Oro" % amount
	_name.add_theme_color_override("font_color", UiKit.ACCENT)
	_desc.text = "Ya llevas todos los objetos que podía darte."
	_note.text = "Sin asegurar: extrae para conservarlo."
	accept_button.text = "Continuar"
	reject_button.hide()
	_card.add_theme_stylebox_override("panel", UiKit.style(UiKit.ACCENT, 2))
	_show()


func _show() -> void:
	is_open = true
	_root.show()
	Game.request_pause(&"chest")
	_input_delay_left = INPUT_DELAY
	_set_buttons_enabled(false)


func _accept() -> void:
	if not is_open or _input_delay_left > 0.0:
		return
	_close()


func _reject() -> void:
	if not is_open or _input_delay_left > 0.0 or current_item == null:
		return
	RunState.remove_item(current_item.id)
	RunState.add_gold(REJECT_GOLD)
	_close()


func _close() -> void:
	is_open = false
	current_item = null
	_root.hide()
	Game.release_pause(&"chest")


func _process(delta: float) -> void:
	if not is_open or _input_delay_left <= 0.0:
		return
	_input_delay_left -= delta
	if _input_delay_left <= 0.0:
		_set_buttons_enabled(true)
		accept_button.grab_focus()


func _set_buttons_enabled(enabled: bool) -> void:
	for b: Button in [accept_button, reject_button]:
		b.disabled = not enabled
		b.modulate.a = 1.0 if enabled else 0.6


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	_root.add_child(UiKit.dim())

	var column := UiKit.centered_column(_root, 8)
	_title = UiKit.title(DEFAULT_TITLE)
	column.add_child(_title)

	_card = PanelContainer.new()
	_card.custom_minimum_size = Vector2(240, 110)
	column.add_child(_card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	_card.add_child(box)
	_rarity = UiKit.label("", 9)
	_name = UiKit.label("", 15)
	_desc = UiKit.label("", 10)
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc.custom_minimum_size = Vector2(220, 0)
	_note = UiKit.label("", 9, Color("ff9a4a"))
	for l: Label in [_rarity, _name, _desc, _note]:
		box.add_child(l)

	accept_button = UiKit.button("", _accept)
	column.add_child(accept_button)
	reject_button = UiKit.button("", _reject)
	column.add_child(reject_button)
