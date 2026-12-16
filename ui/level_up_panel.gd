class_name LevelUpPanel
extends CanvasLayer
## Panel de subida de nivel: pausa el juego, muestra las mejoras sorteadas y aplica la elegida.
## Si se acumulan varias subidas, abre un panel detrás de otro (RunState.pending_level_ups).
## Entrada: clic, teclas 1-2-3 (acciones choose_1..3) o mando (cruceta/stick + A,
## con las acciones de interfaz ui_left / ui_right / ui_accept que trae Godot).
## Solo muestra y elige: sortear y aplicar lo hace RunState.
## Con la mejora Ojo del Cartógrafo aparece "Cambiar opciones" (tecla 4, botón Y o clic).

## Al abrirse ignora la entrada un momento para no elegir sin querer
## (p. ej. si el jugador estaba pulsando algo justo al subir de nivel).
const INPUT_DELAY := 0.35
const CARD_SIZE := Vector2(150, 150)

## Mejoras que se muestran ahora (la prueba rápida las revisa).
var options: Array[UpgradeData] = []
var is_open := false
## Cuántas veces se abrió (la prueba rápida lo usa para detectar un panel nuevo).
var times_opened := 0

var _input_delay_left := 0.0
var _open_requested := false
var _root: Control
var _cards_box: HBoxContainer
var _cards: Array[Button] = []
## Público para la prueba rápida.
var reroll_button: Button


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("level_up_panel")
	_build()
	_root.hide()
	EventBus.level_up.connect(_on_level_up)
	Game.modal_closed.connect(_try_open)
	# Si la partida termina, el panel no se queda detrás del resumen.
	EventBus.run_ended.connect(func(_result: String) -> void: _close())


## No se abre en el acto: lo anota y lo intenta en su _process. Este panel está
## después de las entidades en el árbol, así que si en el mismo cuadro se tocó un
## cofre, el cofre va primero y las subidas esperan (RunState.pending_level_ups).
func _on_level_up(_new_level: int) -> void:
	_open_requested = true


func _try_open() -> void:
	if is_open or Game.is_modal_open() or not RunState.running or RunState.pending_level_ups <= 0:
		return
	_open_next()


## Abre el siguiente panel pendiente o, si no queda ninguno, cierra y reanuda el juego.
func _open_next() -> void:
	if not RunState.running or RunState.pending_level_ups <= 0:
		_close()
		return
	options = RunState.roll_level_up_options()
	_fill_cards()
	_update_reroll_button()
	is_open = true
	times_opened += 1
	_root.show()
	Game.request_pause(&"level_up")
	_input_delay_left = INPUT_DELAY
	_set_cards_enabled(false)


func _close() -> void:
	var was_open := is_open
	is_open = false
	options = []
	_root.hide()
	# Solo quita su propio motivo; si la partida terminó, sigue pausada por "run_end".
	if was_open:
		Game.release_pause(&"level_up")


func choose(index: int) -> void:
	if not is_open or _input_delay_left > 0.0 or index < 0 or index >= options.size():
		return
	RunState.apply_upgrade(options[index])
	_open_next()


## Ojo del Cartógrafo: vuelve a sortear las opciones (una vez por partida).
func reroll() -> void:
	if not is_open or _input_delay_left > 0.0 or not RunState.use_reroll():
		return
	options = RunState.roll_level_up_options()
	_fill_cards()
	_update_reroll_button()
	if not _cards.is_empty():
		_cards[0].grab_focus()


func _update_reroll_button() -> void:
	reroll_button.visible = RunState.rerolls_left > 0
	reroll_button.text = "[4] Cambiar opciones (%d)" % RunState.rerolls_left


func _process(delta: float) -> void:
	if _open_requested:
		_open_requested = false
		_try_open()
	if not is_open or _input_delay_left <= 0.0:
		return
	_input_delay_left -= delta
	if _input_delay_left <= 0.0:
		_set_cards_enabled(true)
		if not _cards.is_empty():
			_cards[0].grab_focus()  # para el mando


func _input(event: InputEvent) -> void:
	if not is_open:
		return
	if event.is_action_pressed("reroll"):
		get_viewport().set_input_as_handled()
		reroll()
		return
	for i in 3:
		if event.is_action_pressed("choose_%d" % (i + 1)):
			get_viewport().set_input_as_handled()
			choose(i)
			return


# --- Construcción de la interfaz (desde código, como el HUD) -----------------

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.03, 0.08, 0.7)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)

	var title := Label.new()
	title.text = "¡Subes de nivel! Elige una mejora"
	title.position = Vector2(0, 52)
	title.size = Vector2(640, 20)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", Color("ffd86b"))
	title.add_theme_color_override("font_outline_color", Color.BLACK)
	title.add_theme_constant_override("outline_size", 4)
	_root.add_child(title)

	_cards_box = HBoxContainer.new()
	_cards_box.add_theme_constant_override("separation", 14)
	_cards_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_cards_box.position = Vector2(0, 92)
	_cards_box.size = Vector2(640, CARD_SIZE.y)
	_root.add_child(_cards_box)

	var hint := Label.new()
	hint.text = "Clic · teclas 1 2 3 · mando: cruceta + A"
	hint.position = Vector2(0, 258)
	hint.size = Vector2(640, 14)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 9)
	hint.add_theme_color_override("font_color", Color("8a7f99"))
	_root.add_child(hint)

	reroll_button = UiKit.button("", reroll)
	reroll_button.custom_minimum_size = Vector2(200, 22)
	reroll_button.position = Vector2(220, 276)
	_root.add_child(reroll_button)


func _fill_cards() -> void:
	for card in _cards:
		_cards_box.remove_child(card)
		card.queue_free()
	_cards.clear()
	for i in options.size():
		var card := _make_card(options[i], i)
		_cards_box.add_child(card)
		_cards.append(card)
	# Mando / teclado: abajo desde las cartas va a "Cambiar opciones".
	for card in _cards:
		card.focus_neighbor_bottom = card.get_path_to(reroll_button)
	if not _cards.is_empty():
		reroll_button.focus_neighbor_top = reroll_button.get_path_to(_cards[0])


func _make_card(upgrade: UpgradeData, index: int) -> Button:
	var color := upgrade.category_color()
	var card := Button.new()
	card.custom_minimum_size = CARD_SIZE
	card.focus_mode = Control.FOCUS_ALL
	card.add_theme_stylebox_override("normal", _card_style(Color("4a4256")))
	card.add_theme_stylebox_override("disabled", _card_style(Color("4a4256")))
	card.add_theme_stylebox_override("hover", _card_style(color))
	card.add_theme_stylebox_override("pressed", _card_style(color))
	card.add_theme_stylebox_override("focus", _card_style(Color("ffd86b"), 2))
	card.pressed.connect(choose.bind(index))

	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	box.add_theme_constant_override("separation", 4)
	card.add_child(box)

	var key_hint := "[%d]  " % (index + 1) if index < 3 else ""
	box.add_child(_card_label(key_hint + upgrade.category_name(), 9, Color("8a7f99")))
	box.add_child(_card_label(upgrade.display_name, 13, color))
	box.add_child(_card_label(_level_text(upgrade), 10, Color("ffd86b")))
	var desc := _card_label(upgrade.description, 10, Color("e6dfd2"))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(desc)
	return card


func _level_text(upgrade: UpgradeData) -> String:
	if upgrade.is_fallback():
		return "Sin límite"
	var current := RunState.upgrade_level(upgrade.id)
	if current == 0:
		return "¡Nueva!"
	var next := current + 1
	return "Nv %d → %d%s" % [current, next, " (máx.)" if next == upgrade.max_level else ""]


func _card_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _card_style(border: Color, width := 1) -> StyleBoxFlat:
	return UiKit.style(border, width)


func _set_cards_enabled(enabled: bool) -> void:
	for card: Button in _cards + [reroll_button]:
		card.disabled = not enabled
		card.modulate.a = 1.0 if enabled else 0.6
