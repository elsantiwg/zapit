class_name AutoWeapon
extends Node2D
## Arma automática: dispara sola al enemigo más cercano.
## Antes de disparar pregunta a los objetos activos (ganchos en RunState).
## Los @export son valores base: el valor final con mejoras sale de RunState.stat().

## Ángulo entre proyectiles cuando hay varios (Dagas Gemelas).
const FAN_SPREAD := 0.2

@export var cooldown := 0.9
@export var damage := 4
@export var projectile_speed := 220.0
@export var attack_range := 220.0
@export var pierce := 0

var _timer := 0.0

@onready var _player: Player = get_parent()


func _process(delta: float) -> void:
	if _player.dead:
		return
	_timer -= delta
	if _timer > 0.0:
		return
	if not RunState.can_auto_attack(_player):
		return
	var target := _find_nearest_enemy()
	if target == null:
		return

	var direction := (target.global_position - global_position).normalized()
	direction = RunState.modify_targeting(_player, direction)
	# Abanico centrado en el objetivo; después los objetos (p. ej. el Ancla) lo transforman.
	var count := maxi(1, roundi(RunState.stat(&"auto_projectiles", 1.0)))
	var directions: Array[Vector2] = []
	for i in count:
		directions.append(direction.rotated((i - (count - 1) / 2.0) * FAN_SPREAD))
	directions = RunState.modify_auto_attack_directions(_player, directions)
	var final_pierce := roundi(RunState.stat(&"auto_pierce", pierce))
	for dir in directions:
		Projectile.spawn(global_position, dir, projectile_speed, damage, final_pierce, 2.5, Color("d9e0ea"))
	_timer = RunState.stat(&"auto_cooldown", cooldown)


func _find_nearest_enemy() -> Node2D:
	var nearest: Node2D = null
	var best := attack_range * attack_range
	for enemy: Node2D in get_tree().get_nodes_in_group("enemies"):
		var d := global_position.distance_squared_to(enemy.global_position)
		if d < best:
			best = d
			nearest = enemy
	return nearest
