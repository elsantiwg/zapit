extends ItemEffect
## Arcabuz del Verdugo (Raro)
## Reemplaza el arma activa: 3 balas enormes que atraviesan todo y hacen muchísimo daño.
## Recarga 1 bala cada 90 s o al matar un élite.
## Cambia los valores BASE del arma activa (las mejoras de nivel se suman encima)
## y, al quitar el objeto, el arma vuelve sola a sus valores normales.

const BASE_STATS := {
	&"active_max_ammo": 3.0,
	&"active_damage": 80.0,
	&"active_pierce": 99.0,
	&"active_recharge_time": 90.0,
	&"active_projectile_radius": 6.0,
}


## Sustituye cualquier arma activa (también el Frasco) por la Ballesta, que con
## estos valores base se convierte en el arcabuz.
func modify_active_weapon(_weapon_id: StringName) -> StringName:
	return ActiveWeaponDB.DEFAULT


func modify_base_stat(id: StringName, base: float) -> float:
	return BASE_STATS.get(id, base)


func on_enemy_killed(enemy: Node2D) -> void:
	if enemy.is_in_group("elites"):
		EventBus.active_ammo_granted.emit(1)
