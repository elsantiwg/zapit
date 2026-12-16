extends ItemEffect
## Linterna de Almas (Raro)
## Cada enemigo que muere se levanta como esqueleto aliado durante 5 s y ataca
## a los enemigos cercanos. Las bajas de los esqueletos también levantan
## esqueletos (en cadena), con un máximo de MAX_ALLIES a la vez.

const MAX_ALLIES := 10

# Los esqueletos se añaden con call_deferred: si mueren varios enemigos en el mismo
# cuadro, aún no están en el grupo "allies" y hay que contarlos aparte.
var _pending := 0
var _pending_frame := -1


func on_enemy_killed(enemy: Node2D) -> void:
	if RunState.world == null:
		return
	var frame := Engine.get_process_frames()
	if _pending_frame != frame:
		_pending_frame = frame
		_pending = 0
	if _alive_allies() + _pending >= MAX_ALLIES:
		return
	_pending += 1
	SkeletonAlly.spawn(enemy.global_position)


func hud_status() -> String:
	return "Almas: %d/%d" % [_alive_allies(), MAX_ALLIES]


func _alive_allies() -> int:
	if RunState.world == null:
		return 0
	var count := 0
	for ally in RunState.world.get_tree().get_nodes_in_group("allies"):
		if not ally.is_queued_for_deletion():
			count += 1
	return count
