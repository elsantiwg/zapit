class_name EnemySpawner
extends Node
## Hace aparecer enemigos según el reloj de partida (RunState.run_time),
## siempre fuera de la cámara pero dentro de la arena y nunca dentro de un pilar.

const ENEMY_SCENE := preload("res://enemies/enemy.tscn")

## Segundos entre apariciones al inicio y al minuto 10.
@export var start_interval := 1.1
@export var end_interval := 0.2
@export var ramp_seconds := 600.0
@export var max_enemies := 250
@export var arena_rect := Rect2(16, 16, 1888, 1048)
## Mientras el jefe está vivo: un enemigo cada BOSS_INTERVAL s y como mucho
## BOSS_MAX_ENEMIES a la vez (la pelea es contra él). Muerto el jefe, no sale ninguno.
@export var boss_interval := 1.0
@export var boss_max_enemies := 40

var _accumulator := 0.0


func _process(delta: float) -> void:
	if not RunState.running or RunState.boss_defeated:
		return
	_accumulator += delta * RunState.time_scale
	var t := clampf(RunState.run_time / ramp_seconds, 0.0, 1.0)
	var interval := lerpf(start_interval, end_interval, t)
	var limit := max_enemies
	if get_tree().get_node_count_in_group("boss") > 0:
		interval = boss_interval
		limit = boss_max_enemies
	while _accumulator >= interval:
		_accumulator -= interval
		_spawn_one(limit)


## Vida de un enemigo normal en un momento de la partida: se vuelven más
## resistentes con el tiempo. Los élites la usan como referencia.
static func normal_hp_at(run_time: float) -> int:
	return int(10 * (1.0 + run_time / 180.0))


func _spawn_one(limit: int) -> void:
	if get_tree().get_node_count_in_group("enemies") >= limit:
		return
	var player: Player = get_tree().get_first_node_in_group("player")
	if player == null:
		return
	var view := _camera_rect(player).grow(24.0)
	var arena := arena_rect.grow(-12.0)

	for attempt in 12:
		var angle := randf() * TAU
		var distance := randf_range(380.0, 520.0)
		var pos := player.global_position + Vector2.from_angle(angle) * distance
		pos = pos.clamp(arena.position, arena.end)
		if view.has_point(pos) or not Arena.is_free(pos):
			continue
		var enemy: Enemy = ENEMY_SCENE.instantiate()
		enemy.max_hp = normal_hp_at(RunState.run_time)
		RunState.world.add_child(enemy)
		enemy.global_position = pos
		return


func _camera_rect(player: Player) -> Rect2:
	var size := get_viewport().get_visible_rect().size
	var camera := get_viewport().get_camera_2d()
	var center := camera.get_screen_center_position() if camera else player.global_position
	return Rect2(center - size / 2.0, size)

