class_name FlaskWeapon
extends ActiveWeapon
## Frasco de Aceite (Segunda arma inicial): lanzas un frasco a un punto y deja un
## charco ardiendo que quema a todo lo que lo pisa. Es control de zona: cortar el
## paso entre pilares o proteger el sitio donde te paras (Ancla).
## `damage` es el daño de cada quemadura (el charco quema varias veces por segundo).

## Distancia máxima a la que se lanza el frasco.
@export var throw_range := 150.0
@export var pool_radius := 36.0


func _init() -> void:
	max_ammo = 3
	recharge_time = 2.5
	fire_cooldown = 0.4
	damage = 5


func _fire() -> void:
	var target := GameInput.get_aim_point(_player, throw_range)
	FirePool.spawn(global_position, target, get_damage(),
			RunState.stat(&"flask_pool_radius", pool_radius))
