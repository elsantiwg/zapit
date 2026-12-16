extends Node
## Señales globales del juego.
## Regla: aquí solo hay señales, nunca lógica ni datos.
## Cualquier sistema puede emitir o escuchar sin conocer a los demás.

@warning_ignore_start("unused_signal")

signal enemy_killed(enemy: Node2D)
signal player_damaged(amount: int)
signal player_died
signal xp_collected(amount: int)
signal level_up(new_level: int)
## new_level es 0 en las mejoras de consuelo (Pan Duro), que no tienen nivel.
signal upgrade_chosen(upgrade: UpgradeData, new_level: int)
signal item_added(item: ItemData)
signal item_removed(item: ItemData)
signal run_ended(result: String)

@warning_ignore_restore("unused_signal")
