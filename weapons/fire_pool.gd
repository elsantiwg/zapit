class_name FirePool
extends Node2D
## Frasco de Aceite: vuela en arco hasta el punto y, al caer, deja un charco
## ardiendo que daña a los enemigos que estén dentro cada TICK segundos.
## Es del jugador: va en tiempo real (no lo frena el Reloj del Ermitaño).

const FLIGHT_TIME := 0.35
const DURATION := 3.0
const TICK := 0.25
const ARC_HEIGHT := 18.0
const FIRE := Color("ff8a3d")
const FIRE_CORE := Color("ffcf4a")

var damage := 5
var radius := 36.0
## Veces que el charco ha quemado a algún enemigo (la prueba rápida lo mira).
var burns := 0

var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _flight := 0.0
var _life := DURATION
var _tick_left := 0.0


static func spawn(origin: Vector2, target: Vector2, p_damage: int, p_radius: float) -> FirePool:
	var pool := FirePool.new()
	pool._from = origin
	pool._to = target
	pool.damage = p_damage
	pool.radius = p_radius
	RunState.world.add_child(pool)
	pool.global_position = origin
	return pool


func _ready() -> void:
	add_to_group("fire_pools")


func is_burning() -> bool:
	return _flight >= FLIGHT_TIME


func _process(delta: float) -> void:
	queue_redraw()
	if not is_burning():
		_flight += delta
		var t := minf(_flight / FLIGHT_TIME, 1.0)
		global_position = _from.lerp(_to, t)
		return
	_life -= delta
	if _life <= 0.0:
		queue_free()
		return
	_tick_left -= delta
	if _tick_left > 0.0:
		return
	_tick_left = TICK
	var r2 := radius * radius
	for enemy: Node2D in get_tree().get_nodes_in_group("enemies"):
		if enemy.is_queued_for_deletion():
			continue
		if global_position.distance_squared_to(enemy.global_position) <= r2:
			(enemy as Enemy).take_damage(damage)
			burns += 1


func _draw() -> void:
	if not is_burning():
		# El frasco en el aire: sube y baja en arco.
		var t := minf(_flight / FLIGHT_TIME, 1.0)
		var lift := -sin(t * PI) * ARC_HEIGHT
		draw_circle(Vector2(0, lift), 3.0, Color("6b3f2a"))
		draw_circle(Vector2(0, lift - 1), 1.5, FIRE_CORE)
		return
	# El charco: se apaga en el último segundo y las llamas parpadean.
	var fade := clampf(_life, 0.0, 1.0)
	var flicker := 0.85 + 0.15 * sin(Time.get_ticks_msec() / 60.0)
	draw_circle(Vector2.ZERO, radius, Color(FIRE, 0.28 * fade))
	draw_circle(Vector2.ZERO, radius * 0.6 * flicker, Color(FIRE_CORE, 0.25 * fade))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 32, Color(FIRE, 0.8 * fade), 1.0)
