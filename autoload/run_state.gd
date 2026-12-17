extends Node
## Estado de la partida actual y punto de entrada de los ganchos de objetos.
##
## Reloj de partida: `run_time` avanza con `delta * time_scale`.
## Los enemigos y el spawner usan time_scale; el jugador NO. Así objetos como
## el Reloj del Ermitaño pueden congelar el mundo sin congelar al jugador.
## (No uses Engine.time_scale para eso: afecta a todo, jugador incluido.)

const RUN_DURATION := 15.0 * 60.0
const DEATH_GOLD_KEPT := 0.5

var running := false
var run_time := 0.0
var time_scale := 1.0

var kills := 0
var xp := 0
var level := 1
var gold_unsecured := 0

## Objetos activos en esta partida (los de la Mochila + los encontrados).
var effects: Array[ItemEffect] = []
## IDs encontrados en esta partida y aún sin asegurar.
var found_items: Array[StringName] = []

## Nodo donde se añaden proyectiles, enemigos y recogibles. Lo asigna Run.
var world: Node2D
## El jugador de la partida actual. Lo asigna Run (para objetos como el Corazón de Gólem).
var player: Player

## Resumen de la última partida terminada (lo muestra la pantalla de fin):
## result, secured, duplicates, duplicate_gold, lost, gold_gained, gold_lost, loadout.
var last_summary: Dictionary = {}

## Mejoras de nivel elegidas en esta partida: { id: nivel }. Se pierden al terminar.
var upgrade_levels: Dictionary = {}
## Subidas de nivel que todavía no se resolvieron en el panel.
var pending_level_ups := 0
## Cambios de opciones que quedan en el panel de nivel (mejora Ojo del Cartógrafo).
var rerolls_left := 0
## El jefe del minuto 14 ya murió: no salen más enemigos y el 15:00 ya no es "huida".
var boss_defeated := false

## Suma y producto acumulados por valor (ver stat()).
var _stat_add: Dictionary = {}
var _stat_mult: Dictionary = {}


func start_run(loadout: Array) -> void:
	running = true
	run_time = 0.0
	time_scale = 1.0
	kills = 0
	xp = 0
	level = 1
	gold_unsecured = 0
	effects.clear()
	found_items.clear()
	upgrade_levels.clear()
	pending_level_ups = 0
	rerolls_left = MetaState.get_level_up_rerolls()
	boss_defeated = false
	_stat_add.clear()
	_stat_mult.clear()
	for id: String in loadout:
		add_item(StringName(id))


## Cierra la partida aplicando las reglas de conservación acordadas:
## - "extracted" / "victory" / "fled": se aseguran los objetos encontrados y todo el Oro.
##   ("victory" = mataste al jefe; "fled" = llegó el 15:00 con el jefe vivo: como una
##   extracción, pero sin la recompensa del jefe.)
## - "died" / "abandoned": se pierden los objetos encontrados y se conserva el 50 % del Oro.
##   Con el Bolsillo secreto se salva el objeto encontrado de mayor rareza.
##   ("abandoned" = reiniciar, volver al menú o cerrar la ventana a mitad de partida.)
## Los objetos de la Mochila nunca se pierden (siguen en el Almacén).
func end_run(result: String) -> void:
	if not running:
		return
	running = false
	time_scale = 1.0
	for effect in effects:
		effect.on_run_end(result)

	var summary := {
		"result": result,
		"secured": [], "duplicates": [], "duplicate_gold": 0,
		"lost": [], "rescued": [], "gold_gained": 0, "gold_lost": 0,
		"loadout": MetaState.get_loadout().duplicate(),
	}
	match result:
		"extracted", "victory", "fled":
			var stored := MetaState.store_items(found_items)
			summary.secured = stored.stored
			summary.duplicates = stored.duplicates
			summary.duplicate_gold = stored.gold
			MetaState.add_gold(gold_unsecured)
			summary.gold_gained = gold_unsecured
		"died", "abandoned":
			var kept := int(gold_unsecured * DEATH_GOLD_KEPT)
			MetaState.add_gold(kept)
			summary.gold_gained = kept
			summary.gold_lost = gold_unsecured - kept
			var rescued := _pick_pocket_items(MetaState.get_death_keep_count())
			if not rescued.is_empty():
				var stored := MetaState.store_items(rescued)
				summary.rescued = rescued.map(func(id: StringName) -> String: return String(id))
				summary.duplicates = stored.duplicates
				summary.duplicate_gold = stored.gold
			for id in found_items:
				if id not in rescued:
					summary.lost.append(String(id))
	last_summary = summary

	var stats: Dictionary = MetaState.data.stats
	stats.runs = int(stats.runs) + 1
	stats.best_time = maxf(float(stats.best_time), run_time)
	MetaState.save_game()
	EventBus.run_ended.emit(result)


## Bolsillo secreto: los count objetos encontrados de mayor rareza (si empatan, el primero encontrado).
func _pick_pocket_items(count: int) -> Array[StringName]:
	var sorted: Array[StringName] = found_items.duplicate()
	# sort_custom no es estable: se desempata por el orden en que se encontraron.
	sorted.sort_custom(func(a: StringName, b: StringName) -> bool:
		var ra := ItemDB.get_item(a).rarity
		var rb := ItemDB.get_item(b).rarity
		return ra > rb or (ra == rb and found_items.find(a) < found_items.find(b)))
	return sorted.slice(0, count)


func _process(delta: float) -> void:
	if not running:
		return
	for effect in effects:
		effect.process(delta)
	# La velocidad del mundo se recalcula cada cuadro (Reloj del Ermitaño).
	time_scale = 1.0
	for effect in effects:
		time_scale = effect.modify_time_scale(time_scale)
	run_time += delta * time_scale


# --- Objetos -----------------------------------------------------------------

func add_item(id: StringName, found_in_run := false) -> void:
	var item := ItemDB.get_item(id)
	if item == null:
		push_warning("Objeto desconocido: %s" % id)
		return
	if has_item(id):
		return
	var effect := item.create_effect()
	effects.append(effect)
	if found_in_run:
		found_items.append(id)
	effect.on_run_start()
	EventBus.item_added.emit(item)


func remove_item(id: StringName) -> void:
	for effect in effects:
		if effect.data.id == id:
			effect.on_run_end("removed")
			effects.erase(effect)
			found_items.erase(id)
			EventBus.item_removed.emit(effect.data)
			return


func has_item(id: StringName) -> bool:
	return effects.any(func(e: ItemEffect) -> bool: return e.data.id == id)


# --- Ganchos: las armas y enemigos preguntan aquí ---------------------------

func can_auto_attack(p_player: Player) -> bool:
	for effect in effects:
		if not effect.can_auto_attack(p_player):
			return false
	return true


## Gasta un cambio de opciones (Ojo del Cartógrafo). Devuelve false si no quedan.
func use_reroll() -> bool:
	if rerolls_left <= 0:
		return false
	rerolls_left -= 1
	return true


## Arma activa que debe llevar el jugador: la elegida en el Campamento, salvo que un objeto la cambie.
func active_weapon_id() -> StringName:
	var id := MetaState.get_active_weapon_id()
	for effect in effects:
		id = effect.modify_active_weapon(id)
	return id


func can_heal(p_player: Player) -> bool:
	for effect in effects:
		if not effect.can_heal(p_player):
			return false
	return true


func modify_targeting(p_player: Player, direction: Vector2) -> Vector2:
	for effect in effects:
		direction = effect.modify_targeting(p_player, direction)
	return direction


func modify_auto_attack_directions(p_player: Player, directions: Array[Vector2]) -> Array[Vector2]:
	for effect in effects:
		directions = effect.modify_auto_attack_directions(p_player, directions)
	return directions


## Las opciones del panel de nivel pasan por todos los objetos (p. ej. Moneda de Dos Caras).
func modify_level_up_options(options: Array[UpgradeData]) -> Array[UpgradeData]:
	for effect in effects:
		options = effect.on_level_up(options)
	return options


## Devuelve true si algún objeto decide que el proyectil sobrevive al chocar.
func on_projectile_hit_wall(projectile: Projectile) -> bool:
	var survives := false
	for effect in effects:
		survives = effect.on_projectile_hit_wall(projectile) or survives
	return survives


# --- Progreso de la partida --------------------------------------------------

func register_kill(enemy: Node2D) -> void:
	kills += 1
	for effect in effects:
		effect.on_enemy_killed(enemy)
	EventBus.enemy_killed.emit(enemy)


func add_xp(amount: int) -> void:
	xp += amount
	EventBus.xp_collected.emit(amount)
	while xp >= xp_to_next_level():
		xp -= xp_to_next_level()
		level += 1
		pending_level_ups += 1
		EventBus.level_up.emit(level)


func xp_to_next_level() -> int:
	return 5 + (level - 1) * 4


func add_gold(amount: int) -> void:
	gold_unsecured += amount


# --- Mejoras de nivel --------------------------------------------------------

## Valor final de un número de la partida:
##   1. los objetos raros pueden cambiar el valor base (ItemEffect.modify_base_stat);
##   2. después se aplican las mejoras de nivel: (base + sumas) × productos.
## Las armas y el jugador guardan su valor base (editable en el Inspector) y
## siempre leen el final aquí; ninguna mejora ni objeto modifica un arma a mano.
## Valores usados: auto_cooldown, auto_projectiles, auto_pierce, active_max_ammo,
## active_recharge_time, active_damage, active_pierce, active_projectile_radius,
## player_speed, player_max_hp, xp_magnet_radius, lantern_radius, lantern_damage.
func stat(id: StringName, base: float) -> float:
	for effect in effects:
		base = effect.modify_base_stat(id, base)
	return (base + float(_stat_add.get(id, 0.0))) * float(_stat_mult.get(id, 1.0))


func upgrade_level(id: StringName) -> int:
	return int(upgrade_levels.get(id, 0))


## Mejoras que todavía se pueden ofrecer (no están al máximo).
func available_upgrades() -> Array[UpgradeData]:
	return UpgradeDB.available(upgrade_levels)


## Sortea las opciones del panel y deja que los objetos raros las cambien.
func roll_level_up_options() -> Array[UpgradeData]:
	return modify_level_up_options(UpgradeDB.roll(upgrade_levels, 3))


## Suma de los niveles de todas las mejoras de la partida (el Pan Duro no cuenta).
func total_upgrade_levels() -> int:
	var total := 0
	for id: StringName in upgrade_levels:
		total += int(upgrade_levels[id])
	return total


## Sustituye todos los niveles de mejora de golpe (Dado del Necio) y recalcula los
## valores desde cero. Avisa con EventBus.upgrades_rerolled (el jugador añade o quita
## armas como el Farol Ardiente). No cura ni resuelve subidas pendientes.
func set_upgrade_levels(new_levels: Dictionary) -> void:
	var old := upgrade_levels.duplicate()
	upgrade_levels.clear()
	for id: StringName in new_levels:
		if int(new_levels[id]) > 0:
			upgrade_levels[id] = int(new_levels[id])
	_rebuild_stats()
	EventBus.upgrades_rerolled.emit(old, upgrade_levels.duplicate())


func _rebuild_stats() -> void:
	_stat_add.clear()
	_stat_mult.clear()
	for id: StringName in upgrade_levels:
		var upgrade := UpgradeDB.get_upgrade(id)
		if upgrade == null:
			continue
		for i in int(upgrade_levels[id]):
			_apply_modifiers(upgrade)


func _apply_modifiers(upgrade: UpgradeData) -> void:
	for mod in upgrade.modifiers:
		_stat_add[mod.stat] = float(_stat_add.get(mod.stat, 0.0)) + mod.add
		_stat_mult[mod.stat] = float(_stat_mult.get(mod.stat, 1.0)) * mod.mult


## Aplica la mejora elegida y resuelve una subida de nivel pendiente.
func apply_upgrade(upgrade: UpgradeData) -> void:
	var new_level := 0
	if not upgrade.is_fallback():
		new_level = upgrade_level(upgrade.id) + 1
		upgrade_levels[upgrade.id] = new_level
		_apply_modifiers(upgrade)
	pending_level_ups = maxi(pending_level_ups - 1, 0)
	EventBus.upgrade_chosen.emit(upgrade, new_level)
