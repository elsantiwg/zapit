extends ItemEffect
## Corazón de Gólem (Poco común)
## Nunca te curas (ni con Corazón Robusto ni con Pan Duro), pero cada 60 s de
## reloj de partida recuperas toda la vida. Se cuenta con el reloj de partida,
## así que el Reloj del Ermitaño también lo frena.

const INTERVAL := 60.0

var _last_restore := 0.0


func on_run_start() -> void:
	# También se llama al recogerlo a mitad de partida: el primer latido es en 60 s.
	_last_restore = RunState.run_time


func can_heal(_player: Player) -> bool:
	return false


func process(_delta: float) -> void:
	if RunState.run_time - _last_restore < INTERVAL:
		return
	_last_restore = RunState.run_time
	if RunState.player:
		RunState.player.restore_full_hp()


func hud_status() -> String:
	return "Gólem: %d s" % ceili(INTERVAL - (RunState.run_time - _last_restore))
