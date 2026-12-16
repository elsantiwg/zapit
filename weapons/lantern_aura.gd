class_name LanternAura
extends Node2D
## Farol Ardiente: arma automática que se desbloquea como mejora de nivel.
## Quema a los enemigos dentro de un radio alrededor del jugador cada `tick` segundos.
## Radio y daño se leen de RunState.stat(): las mejoras los suben sin tocar este script.
## Como toda arma automática, respeta RunState.can_auto_attack() (p. ej. el Ancla).

## Valores antes de cualquier nivel. Cada nivel de la mejora suma +4 de radio y +1 de daño
## (ver upgrades/data/farol_ardiente.tres), así que en nivel 1 queda en 26 de radio y 3 de daño.
@export var base_radius := 22.0
@export var base_damage := 2
@export var tick := 0.6

var _timer := 0.0
var _pulse := 0.0
var _active := true

@onready var _player: Player = get_parent()


func _process(delta: float) -> void:
	if _player.dead:
		return
	_pulse += delta
	_active = RunState.can_auto_attack(_player)
	queue_redraw()
	_timer -= delta
	if _timer > 0.0 or not _active:
		return
	_timer = tick
	var r2 := get_radius() * get_radius()
	var dmg := get_damage()
	for enemy: Node2D in get_tree().get_nodes_in_group("enemies"):
		if global_position.distance_squared_to(enemy.global_position) <= r2:
			(enemy as Enemy).take_damage(dmg)


func get_radius() -> float:
	return RunState.stat(&"lantern_radius", base_radius)


func get_damage() -> int:
	return roundi(RunState.stat(&"lantern_damage", base_damage))


func _draw() -> void:
	# Halo que late; más tenue cuando no puede atacar.
	var glow := 0.5 + 0.5 * sin(_pulse * 4.0)
	var strength := 1.0 if _active else 0.35
	var r := get_radius()
	draw_circle(Vector2.ZERO, r, Color(1.0, 0.81, 0.29, (0.05 + 0.04 * glow) * strength))
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, Color(1.0, 0.54, 0.24, (0.3 + 0.3 * glow) * strength), 1.0)
