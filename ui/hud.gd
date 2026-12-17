class_name Hud
extends CanvasLayer
## Interfaz de la partida. Solo lee datos (RunState, jugador); no modifica el juego.

const FONT_SIZE := 10
const SAFE_COLOR := Color("a89fb5")
const RISK_COLOR := Color("ff9a4a")
const SLOW_CLOCK_COLOR := Color("7fc8ff")
const BOSS_BAR_SIZE := Vector2(300, 6)
const BOSS_COLOR := Color("b06bff")
const BOSS_ENRAGED_COLOR := Color("e0574a")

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
var _boss: BossEnemy
var _boss_box: Control
var _boss_name: Label
var _boss_fill: ColorRect


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	EventBus.level_up.connect(func(lvl: int) -> void: _flash("¡Nivel %d!" % lvl))
	EventBus.item_added.connect(func(item: ItemData) -> void: _flash("+ " + item.display_name))
	EventBus.item_removed.connect(func(item: ItemData) -> void: _flash("- " + item.display_name))
	EventBus.elite_spawned.connect(func(_e: Node2D) -> void: _flash("¡Un élite se acerca!"))
	EventBus.hud_message.connect(_flash)
	EventBus.boss_spawned.connect(func(boss: Node2D) -> void:
		_boss = boss as BossEnemy
		_flash("¡%s!" % BossEnemy.DISPLAY_NAME, 1.5))
	EventBus.boss_phase_changed.connect(func(_phase: int) -> void:
		_boss_fill.color = BOSS_ENRAGED_COLOR
		_flash("¡El Carcelero se enfurece!", 1.2))
	EventBus.boss_killed.connect(func(_b: Node2D) -> void:
		_boss = null
		_flash("¡Lo derrotaste! Abre su cofre", 2.0))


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
	_update_boss()


## ¿Se ve la barra del jefe? (la prueba rápida lo revisa)
func is_boss_bar_shown() -> bool:
	return _boss_box.visible


func _update_boss() -> void:
	var alive := is_instance_valid(_boss) and not _boss.is_queued_for_deletion() and RunState.running
	_boss_box.visible = alive
	if alive:
		_boss_fill.size.x = BOSS_BAR_SIZE.x * clampf(float(_boss.hp) / _boss.max_hp, 0.0, 1.0)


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


## Mensaje grande en el centro: se ve `seconds` segundos y se desvanece.
func _flash(text: String, seconds := 0.8) -> void:
	if not RunState.running:
		return
	_message.text = text
	_message.modulate.a = 1.0
	_message.show()
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_interval(seconds)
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

	_build_boss_bar(root)

	_message = _label(Vector2(0, 140))
	_message.size = Vector2(640, 80)
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.add_theme_font_size_override("font_size", 16)
	_message.hide()
	root.add_child(_message)


const BAR_SIZE := Vector2(100, 7)


## Barra de vida del jefe: arriba en el centro, con su nombre y una marca en la mitad
## (donde empieza la fase 2). Oculta mientras no haya jefe.
func _build_boss_bar(root: Control) -> void:
	_boss_box = Control.new()
	_boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_box.hide()
	root.add_child(_boss_box)
	_boss_name = _label(Vector2(0, 36))
	_boss_name.text = BossEnemy.DISPLAY_NAME
	_boss_name.size = Vector2(640, 12)
	_boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_name.add_theme_color_override("font_color", BOSS_COLOR)
	_boss_box.add_child(_boss_name)
	var bg := ColorRect.new()
	bg.color = Color("111018")
	bg.position = Vector2((640 - BOSS_BAR_SIZE.x) / 2.0, 51)
	bg.size = BOSS_BAR_SIZE
	_boss_box.add_child(bg)
	_boss_fill = ColorRect.new()
	_boss_fill.color = BOSS_COLOR
	_boss_fill.size = BOSS_BAR_SIZE
	bg.add_child(_boss_fill)
	var half := ColorRect.new()
	half.color = Color(1, 1, 1, 0.6)
	half.position = Vector2(BOSS_BAR_SIZE.x / 2.0, -1)
	half.size = Vector2(1, BOSS_BAR_SIZE.y + 2)
	bg.add_child(half)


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
