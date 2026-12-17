class_name UpgradeDB
extends RefCounted
## Catálogo de mejoras de subida de nivel y el sorteo de opciones.
## Para añadir una mejora: crea su .tres en res://upgrades/data/
## (clic derecho > Nuevo recurso > UpgradeData) y añádelo a esta lista.

const FALLBACK: UpgradeData = preload("res://upgrades/data/pan_duro.tres")

static var _all: Array[UpgradeData] = [
	preload("res://upgrades/data/cuerda_tensa.tres"),
	preload("res://upgrades/data/dagas_gemelas.tres"),
	preload("res://upgrades/data/punta_de_hueso.tres"),
	preload("res://upgrades/data/cartuchera.tres"),
	preload("res://upgrades/data/polvora_seca.tres"),
	preload("res://upgrades/data/plomo_pesado.tres"),
	preload("res://upgrades/data/botas_de_ratero.tres"),
	preload("res://upgrades/data/corazon_robusto.tres"),
	preload("res://upgrades/data/iman_de_almas.tres"),
	preload("res://upgrades/data/farol_ardiente.tres"),
]


static func all_upgrades() -> Array[UpgradeData]:
	return _all


static func get_upgrade(id: StringName) -> UpgradeData:
	for u in _all:
		if u.id == id:
			return u
	return null


## Reparte `total` niveles al azar entre las mejoras (Dado del Necio): uno a uno,
## con el mismo sorteo por peso que el panel y sin pasar del nivel máximo de cada una.
## Devuelve { id: nivel }. Si los niveles no caben (más que la suma de máximos),
## reparte los que quepan. Función pura: la prueba rápida la revisa.
static func redistribute(total: int, rng: RandomNumberGenerator = null) -> Dictionary:
	var levels: Dictionary = {}
	for i in total:
		var pick: UpgradeData = roll(levels, 1, rng)[0]
		if pick.is_fallback():
			break
		levels[pick.id] = int(levels.get(pick.id, 0)) + 1
	return levels


## Mejoras que todavía no llegaron a su nivel máximo.
## `levels` = { id: nivel actual } (el de RunState.upgrade_levels).
static func available(levels: Dictionary) -> Array[UpgradeData]:
	return _all.filter(func(u: UpgradeData) -> bool:
		return int(levels.get(u.id, 0)) < u.max_level)


## Sortea hasta `count` mejoras distintas según su peso, sin repetir y sin
## ofrecer las que están al máximo. Si no queda ninguna, devuelve solo FALLBACK.
## Es una función pura: no cambia nada, así la prueba rápida la puede revisar.
static func roll(levels: Dictionary, count: int, rng: RandomNumberGenerator = null) -> Array[UpgradeData]:
	var pool := available(levels)
	var result: Array[UpgradeData] = []
	while result.size() < count and not pool.is_empty():
		var total := 0.0
		for u in pool:
			total += u.weight
		var pick := (rng.randf() if rng else randf()) * total
		var index := pool.size() - 1
		for i in pool.size():
			pick -= pool[i].weight
			if pick < 0.0:
				index = i
				break
		result.append(pool[index])
		pool.remove_at(index)
	if result.is_empty():
		result.append(FALLBACK)
	return result
