class_name ActiveWeaponDB
extends RefCounted
## Catálogo de armas activas (las que se apuntan). El jugador empieza con la
## elegida en el Campamento (MetaState.get_active_weapon_id) y los objetos pueden
## cambiarla durante la partida (ItemEffect.modify_active_weapon, p. ej. el Arcabuz).

const DEFAULT := &"ballesta"
const SECOND := &"frasco"

const WEAPONS := {
	&"ballesta": {
		"name": "Ballesta",
		"description": "Virotes rápidos en la dirección que apuntas. Atraviesan 2 enemigos.",
		"script": preload("res://weapons/ballista_weapon.gd"),
	},
	&"frasco": {
		"name": "Frasco de Aceite",
		"description": "Lanzas un frasco a un punto: deja un charco ardiendo 3 s que quema a todo lo que lo pisa.",
		"script": preload("res://weapons/flask_weapon.gd"),
	},
}


static func display_name(id: StringName) -> String:
	return WEAPONS[id].name if WEAPONS.has(id) else String(id)


static func get_description(id: StringName) -> String:
	return WEAPONS[id].description if WEAPONS.has(id) else ""


## Crea el nodo del arma. Se llama siempre "ActiveWeapon" (el HUD y las pruebas lo buscan así).
static func create(id: StringName) -> ActiveWeapon:
	var script: GDScript = WEAPONS[id].script if WEAPONS.has(id) else WEAPONS[DEFAULT].script
	var weapon: ActiveWeapon = script.new()
	weapon.weapon_id = id if WEAPONS.has(id) else DEFAULT
	weapon.name = "ActiveWeapon"
	return weapon
