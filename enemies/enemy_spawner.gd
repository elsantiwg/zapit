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

var _accumulator := 0.0


func _process(delta: float) -> void:
	if not RunState.running:
		return
	_accumulator += delta * RunState.time_scale
	var t := clampf(RunState.run_time / ramp_seconds, 0.0, 1.0)
	var interval := lerpf(start_interval, end_interval, t)
	while _accumulator >= interval:
		_accumulator -= interval
		_spawn_one()


func _spawn_one() -> void:
	if get_tree().get_node_count_in_group("enemies") >= max_enemies:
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
		if view.has_point(pos) or _is_blocked(pos):
			continue
		var enemy: Enemy = ENEMY_SCENE.instantiate()
		# Los enemigos se vuelven más resistentes con el tiempo.
		enemy.max_hp = int(10 * (1.0 + RunState.run_time / 180.0))
		RunState.world.add_child(enemy)
		enemy.global_position = pos
		return


func _camera_rect(player: Player) -> Rect2:
	var size := get_viewport().get_visible_rect().size
	var camera := get_viewport().get_camera_2d()
	var center := camera.get_screen_center_position() if camera else player.global_position
	return Rect2(center - size / 2.0, size)


func _is_blocked(pos: Vector2) -> bool:
	var query := PhysicsPointQueryParameters2D.new()
	query.position = pos
	query.collision_mask = 1  # capa "world"
	query.collide_with_bodies = true
	var space := get_viewport().world_2d.direct_space_state
	return not space.intersect_point(query, 1).is_empty()
