class_name ActiveWeapon
extends Node2D
## Base de las armas activas: el jugador apunta (ratón o stick derecho) y dispara.
## Aquí está lo común: munición limitada que se recarga sola y la cadencia.
## Cada arma (BallistaWeapon, FlaskWeapon) solo define _fire().
## Los valores base se leen con RunState.stat(), así las mejoras de nivel
## (Cartuchera, etc.) y los objetos (Arcabuz) valen para cualquier arma.

@export var max_ammo := 5
@export var recharge_time := 1.6
@export var fire_cooldown := 0.25
@export var damage := 12

## Qué arma es (id de ActiveWeaponDB). Lo pone ActiveWeaponDB.create().
var weapon_id: StringName = ActiveWeaponDB.DEFAULT
var ammo: int
var recharge_progress := 0.0

var _cooldown_left := 0.0
var _player: Player


func _ready() -> void:
	_player = get_parent()
	ammo = get_max_ammo()
	EventBus.active_ammo_granted.connect(_on_ammo_granted)


func _process(delta: float) -> void:
	if _player.dead:
		return
	_cooldown_left -= delta

	# Si un objeto baja la munición máxima (p. ej. el Arcabuz), sobra munición.
	ammo = mini(ammo, get_max_ammo())
	if ammo < get_max_ammo():
		recharge_progress += delta / RunState.stat(&"active_recharge_time", recharge_time)
		if recharge_progress >= 1.0:
			recharge_progress = 0.0
			ammo += 1

	if GameInput.is_fire_pressed() and ammo > 0 and _cooldown_left <= 0.0:
		_fire()
		ammo -= 1
		_cooldown_left = fire_cooldown


func get_max_ammo() -> int:
	return roundi(RunState.stat(&"active_max_ammo", max_ammo))


func get_damage() -> int:
	return roundi(RunState.stat(&"active_damage", damage))


func _on_ammo_granted(amount: int) -> void:
	ammo = mini(ammo + amount, get_max_ammo())


## Lo que hace cada arma al disparar (la munición y la cadencia ya las lleva la base).
func _fire() -> void:
	pass
