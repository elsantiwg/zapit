class_name Camp
extends Control
## Campamento: entre partidas. Almacén (objetos guardados), Mochila (los que llevas),
## Oro, tienda de mejoras permanentes, arma activa y "Entrar a la mazmorra".
## Todo se crea desde código; el .tscn solo tiene este nodo.
## Navegación: ratón, flechas + Enter, o cruceta + A. Esc / B vuelve al menú.
## Solo muestra y pide: las reglas (ranuras, precios, guardado) están en MetaState.
## F6 (solo en depuración): +500 Oro y todos los objetos al Almacén.

const DEBUG_GOLD := 500
const PANEL_GAP := 8
const STORAGE_EMPTY_TEXT := "Aún no tienes objetos.\nMata a los élites (minutos 5 y 10), abre su cofre y entra en el portal para conservar lo que encuentres."

# Públicos para la prueba rápida.
var enter_button: Button
var menu_button: Button
var weapon_button: Button
## id del objeto -> botón del Almacén
var storage_buttons: Dictionary = {}
var slot_buttons: Array[Button] = []
## id de la mejora -> botón de la tienda
var shop_buttons: Dictionary = {}
## Último aviso mostrado (p. ej. "Mochila llena").
var message := ""

var _gold_label: Label
var _storage_box: GridContainer
var _storage_empty: Label
var _slots_box: VBoxContainer
var _slots_title: Label
var _shop_box: VBoxContainer
var _info_title: Label
var _info_text: Label
var _message_label: Label
## Qué elemento tenía el foco, para recuperarlo tras redibujar ("item:ancla", "shop:...").
var _focus_key := "enter"


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()
	_refresh()
	enter_button.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		Game.go_to_menu()
	elif Platform.is_debug_build() and event.is_action_pressed("debug_camp_fill"):
		get_viewport().set_input_as_handled()
		_debug_fill()


# --- Acciones ------------------------------------------------------------------

## Pulsar un objeto del Almacén: lo mete en la Mochila o, si ya está, lo saca.
func toggle_item(id: StringName) -> void:
	_focus_key = "item:" + id
	if MetaState.is_equipped(id):
		MetaState.unequip(id)
		_say("%s vuelve al Almacén." % ItemDB.get_item(id).display_name)
	elif MetaState.equip(id):
		_say("%s va en la Mochila." % ItemDB.get_item(id).display_name)
	else:
		_say("Mochila llena: saca un objeto primero.")
	MetaState.save_game()
	_refresh()


## Pulsar una ranura de la Mochila: saca ese objeto.
func clear_slot(index: int) -> void:
	_focus_key = "slot:%d" % index
	var loadout := MetaState.get_loadout()
	if index < loadout.size():
		toggle_item(StringName(loadout[index]))
		_focus_key = "slot:%d" % index
		_refresh()


func buy(id: StringName) -> void:
	_focus_key = "shop:" + id
	var info := PermanentUpgrades.get_info(id)
	if MetaState.has_upgrade(id):
		_say("Ya tienes %s." % info.name)
	elif MetaState.buy(id):
		_say("¡%s comprada!" % info.name)
	else:
		_say("Te faltan %d de Oro." % (int(info.price) - MetaState.get_gold()))
	_refresh()


## Cambia a la siguiente arma activa desbloqueada.
func next_weapon() -> void:
	_focus_key = "weapon"
	var weapons := MetaState.get_unlocked_weapons()
	var i := weapons.find(MetaState.get_active_weapon_id())
	MetaState.set_active_weapon(weapons[(i + 1) % weapons.size()])
	MetaState.save_game()
	_refresh()


func _debug_fill() -> void:
	MetaState.add_gold(DEBUG_GOLD)
	var ids: Array = []
	for item in ItemDB.all_items():
		# Solo los que faltan: los repetidos se convertirían en Oro extra.
		if String(item.id) not in MetaState.get_storage():
			ids.append(item.id)
	MetaState.store_items(ids)
	MetaState.save_game()
	_say("Depuración: +%d Oro y todos los objetos." % DEBUG_GOLD)
	_refresh()


func _say(text: String) -> void:
	message = text
	_message_label.text = text


# --- Dibujo --------------------------------------------------------------------

## Vuelve a crear las listas con los datos actuales y recupera el foco.
func _refresh() -> void:
	_gold_label.text = "Oro: %d" % MetaState.get_gold()

	for child in _storage_box.get_children():
		child.queue_free()
	storage_buttons.clear()
	var storage := MetaState.get_storage()
	_storage_empty.visible = storage.is_empty()
	for raw_id: Variant in storage:
		var item := ItemDB.get_item(StringName(raw_id))
		if item == null:
			continue
		var equipped := MetaState.is_equipped(item.id)
		var b := _list_button(("✔ " if equipped else "") + item.display_name, item.rarity_color())
		b.custom_minimum_size = Vector2(98, 20)
		if equipped:
			b.modulate = Color(1, 1, 1, 0.55)
		b.pressed.connect(toggle_item.bind(item.id))
		b.focus_entered.connect(_show_item_info.bind(item))
		_storage_box.add_child(b)
		storage_buttons[item.id] = b

	for child in _slots_box.get_children():
		child.queue_free()
	slot_buttons.clear()
	var loadout := MetaState.get_loadout()
	var slots := MetaState.get_loadout_slots()
	_slots_title.text = "Mochila (%d/%d)" % [loadout.size(), slots]
	for i in slots:
		var item: ItemData = ItemDB.get_item(StringName(loadout[i])) if i < loadout.size() else null
		var b := _list_button(item.display_name if item else "— vacía —",
				item.rarity_color() if item else UiKit.MUTED)
		b.custom_minimum_size = Vector2(112, 20)
		b.pressed.connect(clear_slot.bind(i))
		if item:
			b.focus_entered.connect(_show_item_info.bind(item))
		else:
			b.focus_entered.connect(_show_info.bind("Ranura vacía",
					"Pulsa un objeto del Almacén para llevarlo. La Mochila nunca se pierde al morir.", UiKit.MUTED))
		_slots_box.add_child(b)
		slot_buttons.append(b)

	for child in _shop_box.get_children():
		child.queue_free()
	shop_buttons.clear()
	for info: Dictionary in PermanentUpgrades.ALL:
		var id: StringName = info.id
		var owned := MetaState.has_upgrade(id)
		var price_text := "✔" if owned else "%d" % int(info.price)
		var color := UiKit.MUTED if owned else (UiKit.ACCENT if MetaState.can_buy(id) else UiKit.TEXT)
		var b := _list_button("%s   %s" % [info.name, price_text], color)
		b.custom_minimum_size = Vector2(196, 20)
		b.pressed.connect(buy.bind(id))
		b.focus_entered.connect(_show_info.bind(info.name,
				"%s\n%s" % [info.description, "Comprada." if owned else "Precio: %d de Oro." % int(info.price)],
				UiKit.ACCENT))
		_shop_box.add_child(b)
		shop_buttons[id] = b

	var weapons := MetaState.get_unlocked_weapons()
	var weapon_id := MetaState.get_active_weapon_id()
	weapon_button.visible = weapons.size() > 1
	weapon_button.text = "Arma activa: ◀ %s ▶" % ActiveWeaponDB.display_name(weapon_id)

	_restore_focus.call_deferred()


func _restore_focus() -> void:
	var target: Control = enter_button
	var parts := _focus_key.split(":")
	match parts[0]:
		"item":
			target = storage_buttons.get(StringName(parts[1]), enter_button)
		"slot":
			if int(parts[1]) < slot_buttons.size():
				target = slot_buttons[int(parts[1])]
		"shop":
			target = shop_buttons.get(StringName(parts[1]), enter_button)
		"weapon":
			if weapon_button.visible:
				target = weapon_button
	if is_instance_valid(target):
		target.grab_focus()


func _show_item_info(item: ItemData) -> void:
	_show_info("%s · %s" % [item.display_name, item.rarity_name()], item.description, item.rarity_color())


func _show_info(title_text: String, body: String, color: Color) -> void:
	_info_title.text = title_text
	_info_title.add_theme_color_override("font_color", color)
	_info_text.text = body


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color("1d1a26")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var title := UiKit.title("Campamento", 18)
	title.position = Vector2(16, 8)
	add_child(title)
	_gold_label = UiKit.label("", 13, UiKit.ACCENT)
	_gold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_gold_label.position = Vector2(424, 11)
	_gold_label.size = Vector2(200, 18)
	add_child(_gold_label)

	var columns := HBoxContainer.new()
	columns.position = Vector2(12, 38)
	columns.add_theme_constant_override("separation", PANEL_GAP)
	add_child(columns)

	var storage_panel := _panel(columns, "Almacén", Vector2(218, 170))
	_storage_box = GridContainer.new()
	_storage_box.columns = 2
	_storage_box.add_theme_constant_override("h_separation", 4)
	_storage_box.add_theme_constant_override("v_separation", 4)
	storage_panel.add_child(_storage_box)
	_storage_empty = UiKit.label(STORAGE_EMPTY_TEXT, 9, UiKit.MUTED)
	_storage_empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_storage_empty.custom_minimum_size = Vector2(200, 0)
	storage_panel.add_child(_storage_empty)

	var slots_panel := _panel(columns, "", Vector2(130, 170))
	_slots_title = slots_panel.get_child(0)
	_slots_box = VBoxContainer.new()
	_slots_box.add_theme_constant_override("separation", 4)
	slots_panel.add_child(_slots_box)

	var shop_panel := _panel(columns, "Tienda", Vector2(212, 170))
	_shop_box = VBoxContainer.new()
	_shop_box.add_theme_constant_override("separation", 4)
	shop_panel.add_child(_shop_box)

	# Descripción del elemento con el foco (sirve igual para ratón, teclado y mando).
	var info := PanelContainer.new()
	info.add_theme_stylebox_override("panel", UiKit.style(UiKit.BORDER))
	info.position = Vector2(12, 216)
	info.custom_minimum_size = Vector2(576, 52)
	info.size = Vector2(616, 52)
	add_child(info)
	var info_box := VBoxContainer.new()
	info_box.add_theme_constant_override("separation", 1)
	info.add_child(info_box)
	_info_title = UiKit.label("", 11, UiKit.ACCENT)
	_info_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	info_box.add_child(_info_title)
	_info_text = UiKit.label("", 9)
	_info_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_info_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_text.custom_minimum_size = Vector2(600, 0)
	info_box.add_child(_info_text)

	_message_label = UiKit.label("", 9, Color("ff9a4a"))
	_message_label.position = Vector2(0, 272)
	_message_label.size = Vector2(640, 12)
	add_child(_message_label)

	var bottom := VBoxContainer.new()
	bottom.add_theme_constant_override("separation", 4)
	bottom.position = Vector2(210, 288)
	add_child(bottom)
	weapon_button = UiKit.button("", next_weapon)
	weapon_button.custom_minimum_size = Vector2(220, 20)
	weapon_button.focus_entered.connect(func() -> void:
		var id := MetaState.get_active_weapon_id()
		_show_info(ActiveWeaponDB.display_name(id),
				ActiveWeaponDB.get_description(id) + "  (pulsa para cambiar)", UiKit.ACCENT))
	bottom.add_child(weapon_button)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	bottom.add_child(row)
	enter_button = UiKit.button("Entrar a la mazmorra", Game.start_run)
	enter_button.custom_minimum_size = Vector2(150, 24)
	enter_button.focus_entered.connect(_show_info.bind("Entrar a la mazmorra",
			"Llevas la Mochila y el arma activa elegidas. Lo que encuentres solo se conserva si extraes.",
			UiKit.ACCENT))
	row.add_child(enter_button)
	menu_button = UiKit.button("Menú", Game.go_to_menu)
	menu_button.custom_minimum_size = Vector2(64, 24)
	row.add_child(menu_button)


## Recuadro con título; devuelve la columna donde van sus elementos (hijo 0 = título).
func _panel(parent: Control, title_text: String, min_size: Vector2) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = min_size
	panel.add_theme_stylebox_override("panel", UiKit.style(UiKit.BORDER))
	parent.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	panel.add_child(box)
	var header := UiKit.label(title_text, 11, UiKit.ACCENT)
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	box.add_child(header)
	return box


## Botón de lista: más pequeño que los de menú, con el texto del color pedido.
func _list_button(text: String, color: Color) -> Button:
	var b := UiKit.button(text, func() -> void: pass)
	b.add_theme_font_size_override("font_size", 9)
	b.add_theme_color_override("font_color", color)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	return b
