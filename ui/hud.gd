class_name Hud
extends CanvasLayer
## Interfaz de la partida. Solo lee datos (RunState, jugador); no modifica el juego.

const FONT_SIZE := 10

var _player: Player
var _active: ActiveWeapon

var _time_label: Label
var _hp_fill: ColorRect
var _xp_fill: ColorRect
var _level_label: Label
var _kills_label: Label
var _ammo_label: Label
var _items_label: Label
var _message: Label
var _tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	EventBus.level_up.connect(func(lvl: int) -> void: _flash("¡Nivel %d!" % lvl))
	EventBus.item_added.connect(func(item: ItemData) -> void: _flash("+ " + item.display_name))
	EventBus.item_removed.connect(func(item: ItemData) -> void: _flash("- " + item.display_name))


func bind_player(player: Player) -> void:
	_player = player
	_active = player.get_node("ActiveWeapon")


func _process(_delta: float) -> void:
	var t := int(RunState.run_time)
	@warning_ignore("integer_division")
	_time_label.text = "%02d:%02d" % [t / 60, t % 60]
	_level_label.text = "Nv %d" % RunState.level
	_set_fill(_xp_fill, float(RunState.xp) / RunState.xp_to_next_level())
	_kills_label.text = "Bajas: %d   Oro: %d" % [RunState.kills, RunState.gold_unsecured]
	if _player:
		_set_fill(_hp_fill, float(_player.hp) / _player.get_max_hp())
	if _active:
		_ammo_label.text = "Munición: " + "■".repeat(_active.ammo) + "□".repeat(_active.get_max_ammo() - _active.ammo)
	var names: Array[String] = []
	for effect in RunState.effects:
		names.append(effect.data.display_name)
	_items_label.text = "Objetos: " + (", ".join(names) if not names.is_empty() else "ninguno (F1: Ancla)")


func _flash(text: String) -> void:
	if not RunState.running:
		return
	_message.text = text
	_message.modulate.a = 1.0
	_message.show()
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_interval(0.8)
	_tween.tween_property(_message, "modulate:a", 0.0, 0.4)


func _build() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_hp_fill = _bar(root, Vector2(8, 8), Color("c0392b"))
	_xp_fill = _bar(root, Vector2(8, 19), Color("3fa7c4"))

	_level_label = _label(Vector2(114, 8))
	root.add_child(_level_label)

	_time_label = _label(Vector2(0, 6))
	_time_label.size = Vector2(640, 14)
	_time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_time_label.add_theme_font_size_override("font_size", 14)
	root.add_child(_time_label)

	_kills_label = _label(Vector2(8, 28))
	root.add_child(_kills_label)

	_ammo_label = _label(Vector2(8, 340))
	root.add_child(_ammo_label)

	_items_label = _label(Vector2(8, 326))
	root.add_child(_items_label)

	_message = _label(Vector2(0, 140))
	_message.size = Vector2(640, 80)
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.add_theme_font_size_override("font_size", 16)
	_message.hide()
	root.add_child(_message)


const BAR_SIZE := Vector2(100, 7)


## Crea una barra (fondo + relleno) y devuelve el relleno para actualizarlo.
func _bar(parent: Control, pos: Vector2, fill_color: Color) -> ColorRect:
	var bg := ColorRect.new()
	bg.color = Color("111018")
	bg.position = pos
	bg.size = BAR_SIZE
	parent.add_child(bg)
	var fill := ColorRect.new()
	fill.color = fill_color
	fill.size = BAR_SIZE
	bg.add_child(fill)
	return fill


func _set_fill(fill: ColorRect, ratio: float) -> void:
	fill.size.x = BAR_SIZE.x * clampf(ratio, 0.0, 1.0)


func _label(pos: Vector2) -> Label:
	var label := Label.new()
	label.position = pos
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 3)
	return label
