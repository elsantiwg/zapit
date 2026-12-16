class_name Hud
extends CanvasLayer
## Interfaz de la partida. Solo lee datos (RunState, jugador); no modifica el juego.

const FONT_SIZE := 10
const SAFE_COLOR := Color("a89fb5")
const RISK_COLOR := Color("ff9a4a")
const SLOW_CLOCK_COLOR := Color("7fc8ff")

var _player: Player

var _time_label: Label
var _portal_label: Label
var _hp_fill: ColorRect
var _xp_fill: ColorRect
var _level_label: Label
var _kills_label: Label
var _ammo_label: Label
var _safe_label: Label
var _risk_label: Label
var _status_label: Label
var _message: Label
var _tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	EventBus.level_up.connect(func(lvl: int) -> void: _flash("¡Nivel %d!" % lvl))
	EventBus.item_added.connect(func(item: ItemData) -> void: _flash("+ " + item.display_name))
	EventBus.item_removed.connect(func(item: ItemData) -> void: _flash("- " + item.display_name))
	EventBus.elite_spawned.connect(func(_e: Node2D) -> void: _flash("¡Un élite se acerca!"))


func bind_player(player: Player) -> void:
	_player = player


func _process(_delta: float) -> void:
	var t := int(RunState.run_time)
	@warning_ignore("integer_division")
	_time_label.text = "%02d:%02d" % [t / 60, t % 60]
	# Reloj azul mientras el mundo va más lento.
	_time_label.modulate = SLOW_CLOCK_COLOR if RunState.time_scale < 0.99 else Color.WHITE
	_level_label.text = "Nv %d" % RunState.level
	_set_fill(_xp_fill, float(RunState.xp) / RunState.xp_to_next_level())
	_kills_label.text = "Bajas: %d" % RunState.kills
	if _player:
		_set_fill(_hp_fill, float(_player.hp) / _player.get_max_hp())
	if _player:
		# Se pregunta cada cuadro: el arma puede cambiar (p. ej. el Arcabuz).
		var active := _player.get_active_weapon()
		_ammo_label.text = "Munición: " + "■".repeat(active.ammo) + "□".repeat(maxi(active.get_max_ammo() - active.ammo, 0))
	_update_items()
	_update_portal()


## Lo que está a salvo (Mochila) y lo que arriesgas (encontrado + Oro sin asegurar).
func _update_items() -> void:
	var safe: Array[String] = []
	var risk: Array[String] = []
	var status: Array[String] = []
	for effect in RunState.effects:
		if effect.data.id in RunState.found_items:
			risk.append(effect.data.display_name)
		else:
			safe.append(effect.data.display_name)
		var s := effect.hud_status()
		if s != "":
			status.append(s)
	if RunState.gold_unsecured > 0:
		risk.append("%d Oro" % RunState.gold_unsecured)
	_safe_label.text = "A salvo: " + (", ".join(safe) if not safe.is_empty() else "—")
	_risk_label.text = "En riesgo: " + (", ".join(risk) if not risk.is_empty() else "—")
	_status_label.text = "   ".join(status)


func _update_portal() -> void:
	var portal: ExtractionPortal = get_tree().get_first_node_in_group("portal")
	if portal == null or not RunState.running:
		_portal_label.hide()
		return
	_portal_label.text = "¡Portal abierto! %d s" % ceili(portal.time_left())
	_portal_label.show()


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
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Primero (debajo de todo el HUD): la capa de "mundo ralentizado".
	root.add_child(TimeSlowOverlay.new())
	root.add_child(OffscreenIndicators.new())

	_hp_fill = _bar(root, Vector2(8, 8), Color("c0392b"))
	_xp_fill = _bar(root, Vector2(8, 19), Color("3fa7c4"))

	_level_label = _label(Vector2(114, 8))
	root.add_child(_level_label)

	_time_label = _label(Vector2(0, 6))
	_time_label.size = Vector2(640, 14)
	_time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_time_label.add_theme_font_size_override("font_size", 14)
	root.add_child(_time_label)

	_portal_label = _label(Vector2(0, 24))
	_portal_label.size = Vector2(640, 14)
	_portal_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_portal_label.add_theme_color_override("font_color", ExtractionPortal.COLOR)
	_portal_label.hide()
	root.add_child(_portal_label)

	_kills_label = _label(Vector2(8, 28))
	root.add_child(_kills_label)

	_status_label = _label(Vector2(8, 298))
	root.add_child(_status_label)

	_safe_label = _label(Vector2(8, 312))
	_safe_label.add_theme_color_override("font_color", SAFE_COLOR)
	root.add_child(_safe_label)

	_risk_label = _label(Vector2(8, 326))
	_risk_label.add_theme_color_override("font_color", RISK_COLOR)
	root.add_child(_risk_label)

	_ammo_label = _label(Vector2(8, 340))
	root.add_child(_ammo_label)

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
