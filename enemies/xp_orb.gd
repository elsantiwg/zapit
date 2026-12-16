class_name XpOrb
extends Pickup
## Orbe de experiencia (un alma). El imán y la recogida están en Pickup.

var value := 1


static func spawn(origin: Vector2, p_value: int) -> XpOrb:
	var orb := XpOrb.new()
	orb.value = p_value
	RunState.world.add_child.call_deferred(orb)
	orb.position = origin
	return orb


func _ready() -> void:
	super()
	# Un alma que titila; las grandes (élites) se ven más grandes.
	var sprite := SpriteStrip.make_sprite("res://art/xp_orb.png", Vector2i(6, 6), {
		"glow": [[0, 1], 4.0],
	})
	sprite.frame = randi() % 2
	if value >= 10:
		sprite.scale = Vector2(2, 2)
	add_child(sprite)


func _collect() -> void:
	RunState.add_xp(value)
