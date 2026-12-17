class_name BossSpawner
extends Node
## Encuentro con el jefe (reloj de partida):
## - SPAWN_TIME - WARNING_TIME: aviso en pantalla con cuenta atrás.
## - SPAWN_TIME: aparece el Carcelero Hueco fuera de la cámara y la horda que está
##   fuera de la cámara huye (desaparece sin soltar nada). Mientras vive, EnemySpawner
##   saca muchos menos enemigos.
## - Al morir: RunState.boss_defeated = true, dejan de salir enemigos y los que quedan
##   (y los ataques del jefe en el aire) desaparecen, para ir con calma al cofre.
## Solo hay un jefe por partida: el atajo F7 también cuenta.
## Si el reloj salta hacia delante (F3, prueba rápida), aparece igual.

const SPAWN_TIME := 14.0 * 60.0
const WARNING_TIME := 5.0

## Ya apareció el jefe en esta partida (o se invocó con F7).
var spawned := false

var _last_warning := -1


func _ready() -> void:
	EventBus.boss_killed.connect(_on_boss_killed)


func _process(_delta: float) -> void:
	if not RunState.running or spawned:
		return
	var left := SPAWN_TIME - RunState.run_time
	if left <= 0.0:
		var player := RunState.player
		if player:
			# A más de media diagonal de pantalla: aparece fuera de la cámara (como los élites).
			spawn_boss(Arena.random_free_point(player.global_position, 390.0, 480.0, 24.0))
	elif left <= WARNING_TIME and ceili(left) != _last_warning:
		_last_warning = ceili(left)
		EventBus.hud_message.emit("Algo despierta en la cripta… %d" % _last_warning, 1.0)


## Atajo de depuración (F7): el jefe cerca del jugador.
func spawn_near_player() -> BossEnemy:
	if spawned or RunState.player == null:
		return null
	return spawn_boss(Arena.random_free_point(RunState.player.global_position, 150.0, 220.0, 24.0))


func spawn_boss(pos: Vector2) -> BossEnemy:
	spawned = true
	_scare_off_horde()
	var boss := BossEnemy.new()
	boss.max_hp = EnemySpawner.normal_hp_at(RunState.run_time) * BossEnemy.HP_MULTIPLIER
	RunState.world.add_child(boss)
	boss.global_position = pos
	return boss


## Los enemigos normales que están fuera de la cámara desaparecen (sin botín ni baja):
## la pelea es contra el jefe. Los élites se quedan.
func _scare_off_horde() -> void:
	var view := _camera_rect()
	for enemy: Node2D in get_tree().get_nodes_in_group("enemies"):
		if enemy.is_in_group("elites") or view.has_point(enemy.global_position):
			continue
		enemy.queue_free()


func _on_boss_killed(_boss: Node2D) -> void:
	RunState.boss_defeated = true
	for group: String in ["enemies", "boss_hazards"]:
		for node in get_tree().get_nodes_in_group(group):
			node.queue_free()


func _camera_rect() -> Rect2:
	var size := get_viewport().get_visible_rect().size
	var camera := get_viewport().get_camera_2d()
	var center := camera.get_screen_center_position() if camera else RunState.player.global_position
	return Rect2(center - size / 2.0, size)
