class_name Chest
extends Node2D
## Cofre que suelta un élite (o el jefe). Al tocarlo se sortea un objeto raro (ItemDB)
## y se muestra en el ChestPanel, que pausa el juego. Si no queda ningún objeto, da Oro.
## El cofre del jefe sortea con ItemDB.roll_boss_item (Legendario o Raro) y avisa con
## EventBus.boss_chest_opened: Run termina la partida con victoria al cerrarse el panel.
## No se abre mientras haya otra ventana abierta (p. ej. el panel de nivel).

const OPEN_RADIUS := 14.0
## Oro que da el cofre si no queda ningún objeto disponible.
const GOLD_IF_EMPTY := 40
const BOSS_GOLD_IF_EMPTY := 100
const BOSS_COLOR := Color("e8a33a")

## true = cofre del jefe.
var is_boss := false

## Color de la flecha del borde de pantalla (OffscreenIndicators).
var indicator_color := Color("ffd86b")

var _player: Player
var _opened := false


static func spawn(origin: Vector2, boss := false) -> Chest:
	var chest := Chest.new()
	chest.is_boss = boss
	if boss:
		chest.indicator_color = BOSS_COLOR
	RunState.world.add_child.call_deferred(chest)
	chest.position = Arena.nearest_free(origin, 10.0)
	return chest


func _ready() -> void:
	add_to_group("chests")
	add_to_group("tracked")
	_player = get_tree().get_first_node_in_group("player")
	var sprite := SpriteStrip.make_sprite("res://art/chest.png", Vector2i(12, 10), {
		"closed": [[0], 1.0],
	})
	sprite.offset = Vector2(0, -3)
	if is_boss:
		# Más grande y dorado: el tesoro del jefe.
		sprite.scale = Vector2(1.5, 1.5)
		sprite.modulate = Color(1.3, 1.1, 0.7)
	add_child(sprite)


func _process(_delta: float) -> void:
	if _opened or _player == null or _player.dead or not RunState.running:
		return
	if global_position.distance_to(_player.global_position) > OPEN_RADIUS:
		return
	if Game.is_modal_open():
		return  # se abrirá cuando se cierre la otra ventana
	var panel: ChestPanel = get_tree().get_first_node_in_group("chest_panel")
	if panel == null:
		return
	_opened = true
	var exclude: Array[StringName] = []
	for effect in RunState.effects:
		exclude.append(effect.data.id)
	if is_boss:
		var boss_item := ItemDB.get_item(ItemDB.roll_boss_item(exclude))
		if boss_item:
			panel.open_item(boss_item, ChestPanel.BOSS_TITLE)
		else:
			panel.open_gold(BOSS_GOLD_IF_EMPTY, ChestPanel.BOSS_TITLE)
		EventBus.boss_chest_opened.emit()
		queue_free()
		return
	var item := ItemDB.get_item(ItemDB.roll_chest_item(exclude))
	if item:
		panel.open_item(item)
	else:
		panel.open_gold(GOLD_IF_EMPTY)
	queue_free()
