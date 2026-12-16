class_name ActiveWeapon
extends Node2D
## Arma activa: el jugador apunta con el ratón (o stick derecho) y dispara con clic.
## Tiene munición limitada que se recarga sola. Cambiando estos valores en el
## Inspector se obtienen armas muy distintas, por ejemplo el Arcabuz del
## Verdugo: max_ammo 3, damage 80, pierce 99, recharge_time 90.
## Los @export son valores base: el valor final con mejoras sale de RunState.stat().

@export var max_ammo := 5
@export var recharge_time := 1.6
@export var fire_cooldown := 0.25
@export var damage := 12
@export var pierce := 2
@export var projectile_speed := 380.0
@export var projectile_radius := 3.5

var ammo: int
var recharge_progress := 0.0

var _cooldown_left := 0.0

@onready var _player: Player = get_parent()


func _ready() -> void:
	ammo = max_ammo


func _process(delta: float) -> void:
	if _player.dead:
		return
	_cooldown_left -= delta

	if ammo < get_max_ammo():
		recharge_progress += delta / RunState.stat(&"active_recharge_time", recharge_time)
		if recharge_progress >= 1.0:
			recharge_progress = 0.0
			ammo += 1

	if GameInput.is_fire_pressed() and ammo > 0 and _cooldown_left <= 0.0:
		_fire()


func get_max_ammo() -> int:
	return roundi(RunState.stat(&"active_max_ammo", max_ammo))


func _fire() -> void:
	var direction := GameInput.get_aim_direction(_player)
	Projectile.spawn(global_position + direction * 8.0, direction, projectile_speed,
			roundi(RunState.stat(&"active_damage", damage)), pierce, projectile_radius, Color("ffcf5a"))
	ammo -= 1
	_cooldown_left = fire_cooldown
