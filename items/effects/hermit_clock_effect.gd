extends ItemEffect
## Reloj del Ermitaño (Raro)
## Mientras estás quieto, el mundo va al 30 % (enemigos, aparición, élites, portal,
## Gólem). Tú y tus armas seguís a velocidad normal.
## La ralentización sale de un depósito de 4 s reales: se gasta quieto y se rellena
## el doble de rápido moviéndote. Vacío = el mundo vuelve al 100 % aunque sigas quieto.
## Así, con el Ancla (solo disparas quieto), no se puede acampar: toca moverse.

const SLOW_SCALE := 0.3
## Segundos que tarda en pasar de 100 % a 30 % (y al revés).
const TRANSITION := 0.3
const RESERVE := 4.0
const REFILL_RATE := 2.0

## Segundos de ralentización que quedan (público para la prueba rápida).
var reserve := RESERVE

var _scale := 1.0


func on_run_start() -> void:
	reserve = RESERVE
	_scale = 1.0


func process(delta: float) -> void:
	var player := RunState.player
	var still := player != null and not player.dead and player.move_input.is_zero_approx()
	var target := 1.0
	if still:
		if reserve > 0.0:
			reserve = maxf(reserve - delta, 0.0)
			target = SLOW_SCALE
	else:
		reserve = minf(reserve + delta * REFILL_RATE, RESERVE)
	_scale = move_toward(_scale, target, delta * (1.0 - SLOW_SCALE) / TRANSITION)


func modify_time_scale(scale: float) -> float:
	return scale * _scale


func hud_status() -> String:
	var filled := ceili(reserve / RESERVE * 8.0)
	return "Reloj " + "■".repeat(filled) + "□".repeat(8 - filled)
