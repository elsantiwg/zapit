class_name GoldCoin
extends Pickup
## Moneda de Oro. Va a RunState.gold_unsecured: se pierde la mitad si mueres.

var value := 1


static func spawn(origin: Vector2, p_value: int) -> GoldCoin:
	var coin := GoldCoin.new()
	coin.value = p_value
	RunState.world.add_child.call_deferred(coin)
	coin.position = origin
	return coin


## Reparte `total` de Oro en monedas de `per_coin` alrededor de `origin`.
static func spawn_burst(origin: Vector2, total: int, per_coin := 5) -> void:
	var left := total
	while left > 0:
		var v := mini(per_coin, left)
		var offset := Vector2.from_angle(randf() * TAU) * randf_range(4.0, 16.0)
		spawn(Arena.nearest_free(origin + offset, 4.0), v)
		left -= v


func _ready() -> void:
	super()
	var sprite := SpriteStrip.make_sprite("res://art/coin.png", Vector2i(6, 6), {
		"spin": [[0, 1], 3.0],
	})
	sprite.frame = randi() % 2
	add_child(sprite)


func _collect() -> void:
	RunState.add_gold(value)
