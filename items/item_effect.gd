class_name ItemEffect
extends RefCounted
## Clase base de todos los objetos raros.
##
## Cada gancho es un punto del juego donde un objeto puede intervenir.
## Por defecto ninguno hace nada; cada objeto sobrescribe solo los que necesita.
## Las armas, enemigos y proyectiles preguntan a RunState, que recorre los
## efectos activos. Así un objeto nuevo es un script nuevo, sin tocar las armas.
##
## Ganchos que se añadirán en los siguientes pasos:
## - on_chest_opened(items) -> items      (Llave Maestra)
## - on_player_damaged / can_heal         (Corazón de Gólem)

var data: ItemData


func on_run_start() -> void:
	pass


func on_run_end(_result: String) -> void:
	pass


## Se llama cada frame (tiempo real, no tiempo de partida).
func process(_delta: float) -> void:
	pass


## ¿Pueden disparar las armas automáticas en este momento?
func can_auto_attack(_player: Player) -> bool:
	return true


## Cambia la dirección a la que apunta un arma automática.
func modify_targeting(_player: Player, direction: Vector2) -> Vector2:
	return direction


## Cambia cuántos disparos salen y en qué direcciones.
func modify_auto_attack_directions(_player: Player, directions: Array[Vector2]) -> Array[Vector2]:
	return directions


## Devuelve true si el proyectil debe sobrevivir al chocar con una pared.
func on_projectile_hit_wall(_projectile: Projectile) -> bool:
	return false


func on_enemy_killed(_enemy: Node2D) -> void:
	pass


## Cambia las mejoras que ofrece el panel de subida de nivel (p. ej. Moneda de Dos Caras).
## Puede quitar, añadir o reemplazar opciones; RunState.available_upgrades() da las candidatas.
## El panel acepta cualquier cantidad de opciones (las teclas 1-3 eligen las tres primeras).
func on_level_up(options: Array[UpgradeData]) -> Array[UpgradeData]:
	return options
