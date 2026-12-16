class_name BallistaWeapon
extends ActiveWeapon
## Ballesta (arma activa inicial): virotes rápidos en la dirección que apuntas.
## Con el Arcabuz del Verdugo pasa a 3 balas enormes (cambia los valores base).

@export var pierce := 2
@export var projectile_speed := 380.0
@export var projectile_radius := 3.5


func _fire() -> void:
	var direction := GameInput.get_aim_direction(_player)
	Projectile.spawn(global_position + direction * 8.0, direction, projectile_speed,
			get_damage(),
			roundi(RunState.stat(&"active_pierce", pierce)),
			RunState.stat(&"active_projectile_radius", projectile_radius), Color("ffcf5a"),
			Projectile.SOURCE_ACTIVE)
