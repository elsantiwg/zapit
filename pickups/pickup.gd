class_name Pickup
extends Node2D
## Base de todo lo que se recoge con el imán (almas, monedas). Sin física:
## comprueba la distancia al jugador (más barato cuando hay cientos en pantalla).
## Cada tipo solo implementa _collect().

const PICKUP_RADIUS := 10.0
## Radio base del imán; la mejora Imán de Almas lo amplía (RunState.stat).
const MAGNET_RADIUS := 45.0
const MAGNET_SPEED := 260.0

var _player: Player


func _ready() -> void:
	add_to_group("pickups")
	_player = get_tree().get_first_node_in_group("player")


func _process(delta: float) -> void:
	if _player == null or _player.dead:
		return
	var distance := global_position.distance_to(_player.global_position)
	if distance < PICKUP_RADIUS:
		_collect()
		queue_free()
	elif distance < RunState.stat(&"xp_magnet_radius", MAGNET_RADIUS):
		global_position = global_position.move_toward(_player.global_position, MAGNET_SPEED * delta)


## Qué pasa al recogerlo.
func _collect() -> void:
	pass
