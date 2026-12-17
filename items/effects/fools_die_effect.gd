extends ItemEffect
## Dado del Necio (Legendario)
## Cada 60 s de reloj de partida, todas tus mejoras de nivel se vuelven a sortear:
## conservas la misma cantidad de niveles, pero repartidos al azar entre mejoras.
## Puede darte o quitarte un arma entera (Farol Ardiente).
## - Avisa en los últimos WARNING segundos (3… 2… 1…) y después resume qué cambió.
## - Cuenta con el reloj de partida, como el Corazón de Gólem: la pausa y los paneles
##   lo detienen y el Reloj del Ermitaño lo frena.
## No necesita ganchos nuevos: usa process() y RunState.set_upgrade_levels().

const INTERVAL := 60.0
const WARNING := 3
## Cambios que se muestran en el resumen (el resto se resume con "…").
const SUMMARY_LINES := 3

## Sorteos hechos en esta partida (la prueba rápida lo revisa).
var rolls_done := 0

var _last_roll := 0.0
var _last_announced := -1


func on_run_start() -> void:
	# También se llama al recogerlo a mitad de partida: el primer sorteo es en 60 s.
	_last_roll = RunState.run_time
	_last_announced = -1


func process(_delta: float) -> void:
	var left := INTERVAL - (RunState.run_time - _last_roll)
	if left <= 0.0:
		roll_now()
		return
	var seconds := ceili(left)
	if seconds <= WARNING and seconds != _last_announced:
		_last_announced = seconds
		EventBus.hud_message.emit("¡El Dado va a rodar! %d" % seconds, 0.8)


## Hace el sorteo ya. Devuelve los niveles nuevos.
func roll_now() -> Dictionary:
	_last_roll = RunState.run_time
	_last_announced = -1
	rolls_done += 1
	var old := RunState.upgrade_levels.duplicate()
	var total := RunState.total_upgrade_levels()
	var new_levels := UpgradeDB.redistribute(total)
	RunState.set_upgrade_levels(new_levels)
	EventBus.hud_message.emit(_summary(old, RunState.upgrade_levels, total), 2.5)
	return RunState.upgrade_levels


func _summary(old: Dictionary, new: Dictionary, total: int) -> String:
	if total == 0:
		return "El Dado rueda… pero no tienes mejoras que sortear"
	var changes: Array[String] = []
	for upgrade in UpgradeDB.all_upgrades():
		var a := int(old.get(upgrade.id, 0))
		var b := int(new.get(upgrade.id, 0))
		if a != b:
			changes.append("%s %d→%d" % [upgrade.display_name, a, b])
	if changes.is_empty():
		return "¡El Dado rueda! Todo sigue igual"
	var text := "¡El Dado rueda!\n" + "\n".join(changes.slice(0, SUMMARY_LINES))
	if changes.size() > SUMMARY_LINES:
		text += "\n… y %d cambios más" % (changes.size() - SUMMARY_LINES)
	return text


func hud_status() -> String:
	return "Dado: %d s" % ceili(INTERVAL - (RunState.run_time - _last_roll))
