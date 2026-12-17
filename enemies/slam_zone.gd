class_name SlamZone
extends Node2D
## Zona del golpe en el suelo del jefe: un círculo marcado que se va llenando
## durante `delay` segundos y luego explota. Si el jugador está dentro, recibe `damage`.
## Va con el reloj de partida (es del mundo): el Reloj del Ermitaño también la frena.

const COLOR := Color("b06bff")
const BLAST_COLOR := Color("f0dcff")
## Cuánto se ve la explosión (solo efecto visual).
const BLAST_TIME := 0.2

var radius := 30.0
var delay := 1.2
var damage := 25
## true en cuanto explotó (la prueba rápida lo revisa).
var exploded := false

var _elapsed := 0.0
var _blast_left := 0.0


static func spawn(pos: Vector2, p_radius: float, p_delay: float, p_damage: int) -> SlamZone:
	var zone := SlamZone.new()
	zone.radius = p_radius
	zone.delay = p_delay
	zone.damage = p_damage
	zone.position = pos
	RunState.world.add_child(zone)
	return zone


func _ready() -> void:
	add_to_group("boss_hazards")
	# Debajo de jugador y enemigos.
	z_index = -1


func _process(delta: float) -> void:
	queue_redraw()
	var step := delta * RunState.time_scale
	if exploded:
		_blast_left -= step
		if _blast_left <= 0.0:
			queue_free()
		return
	_elapsed += step
	if _elapsed >= delay:
		_explode()


func _explode() -> void:
	exploded = true
	_blast_left = BLAST_TIME
	var player := RunState.player
	if player and not player.dead \
			and global_position.distance_to(player.global_position) < radius + player.radius:
		player.take_damage(damage)


func _draw() -> void:
	if exploded:
		draw_circle(Vector2.ZERO, radius, Color(BLAST_COLOR, 0.7 * _blast_left / BLAST_TIME))
		return
	var progress := clampf(_elapsed / delay, 0.0, 1.0)
	# Borde fijo (dónde va a caer) y relleno que crece (cuándo).
	draw_circle(Vector2.ZERO, radius, Color(COLOR, 0.12))
	draw_circle(Vector2.ZERO, radius * progress, Color(COLOR, 0.3))
	var blink := 0.6 if progress < 0.75 or int(_elapsed * 14.0) % 2 == 0 else 1.0
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 32, Color(COLOR, blink), 1.5)
