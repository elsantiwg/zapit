class_name XpOrb
extends Node2D
## Orbe de experiencia. Sin física: comprueba distancia al jugador (más barato
## cuando hay cientos en pantalla).

const PICKUP_RADIUS := 10.0
const MAGNET_RADIUS := 45.0
const MAGNET_SPEED := 260.0

var value := 1

var _player: Player


static func spawn(origin: Vector2, p_value: int) -> XpOrb:
	var orb := XpOrb.new()
	orb.value = p_value
	RunState.world.add_child.call_deferred(orb)
	orb.position = origin
	return orb


func _ready() -> void:
	add_to_group("pickups")
	_player = get_tree().get_first_node_in_group("player")
	# Un alma que titila.
	var sprite := SpriteStrip.make_sprite("res://art/xp_orb.png", Vector2i(6, 6), {
		"glow": [[0, 1], 4.0],
	})
	sprite.frame = randi() % 2
	add_child(sprite)


func _process(delta: float) -> void:
	if _player == null or _player.dead:
		return
	var distance := global_position.distance_to(_player.global_position)
	if distance < PICKUP_RADIUS:
		RunState.add_xp(value)
		queue_free()
	elif distance < RunState.stat(&"xp_magnet_radius", MAGNET_RADIUS):
		global_position = global_position.move_toward(_player.global_position, MAGNET_SPEED * delta)
