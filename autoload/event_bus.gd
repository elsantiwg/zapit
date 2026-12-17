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
signal elite_spawned(elite: Node2D)
signal elite_killed(elite: Node2D)
## El jugador entró en el portal de extracción (Run termina la partida).
signal player_extracted
## Un objeto da balas al arma activa (p. ej. Arcabuz del Verdugo al matar un élite).
signal active_ammo_granted(amount: int)
## Mensaje grande y breve en el centro del HUD (avisos del jefe, Dado del Necio…).
## `seconds` = cuánto se queda a la vista antes de desvanecerse.
signal hud_message(text: String, seconds: float)
signal boss_spawned(boss: Node2D)
## El jefe pasó a otra fase (2 = por debajo del 50 % de vida).
signal boss_phase_changed(phase: int)
signal boss_killed(boss: Node2D)
## Se abrió el cofre del jefe (Run termina la partida con victoria al cerrarse el panel).
signal boss_chest_opened
## Las mejoras de nivel se volvieron a repartir (Dado del Necio). { id: nivel } antes y después.
signal upgrades_rerolled(old_levels: Dictionary, new_levels: Dictionary)

@warning_ignore_restore("unused_signal")
