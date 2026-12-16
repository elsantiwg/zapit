extends ItemEffect
## Ancla del Torreón (Común)
## Las armas automáticas solo disparan cuando estás quieto, pero en 8 direcciones.
## El arma activa (ratón) no se ve afectada: sigues pudiendo disparar en movimiento.
## Se combina con los abanicos (Dagas Gemelas): repite el disparo completo en 8 direcciones.

const DIRECTIONS := 8


func can_auto_attack(player: Player) -> bool:
	return player.move_input.is_zero_approx()


func modify_auto_attack_directions(_player: Player, directions: Array[Vector2]) -> Array[Vector2]:
	var result: Array[Vector2] = []
	for i in DIRECTIONS:
		for dir in directions:
			result.append(dir.rotated(TAU * i / DIRECTIONS))
	return result
