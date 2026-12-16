class_name EliteSpawner
extends Node
## Encuentros de élite: hace aparecer un élite en cada minuto de ELITE_TIMES
## (reloj de partida) y, cuando uno muere, abre el portal de extracción.
## Si el reloj salta hacia delante (atajo F3, prueba rápida), aparecen los que ya tocaban.

const ELITE_TIMES: Array[float] = [300.0, 600.0]
## Oro que suelta cada élite del horario (los de F2 usan el primero).
const ELITE_GOLD: Array[int] = [30, 50]
## La vida del élite = esta cantidad × la de un enemigo normal en ese momento.
const HP_MULTIPLIER := 12

var _next := 0


func _ready() -> void:
	EventBus.elite_killed.connect(_on_elite_killed)


func _process(_delta: float) -> void:
	if not RunState.running:
		return
	while _next < ELITE_TIMES.size() and RunState.run_time >= ELITE_TIMES[_next]:
		_spawn_scheduled(_next)
		_next += 1


func _spawn_scheduled(index: int) -> void:
	var player: Player = get_tree().get_first_node_in_group("player")
	if player == null:
		return
	# A más de media diagonal de pantalla (~367 px): siempre aparece fuera de la cámara.
	spawn_elite(Arena.random_free_point(player.global_position, 390.0, 480.0, 20.0), ELITE_GOLD[index])


## Atajo de depuración (F2): un élite cerca del jugador.
func spawn_near_player() -> EliteEnemy:
	var player: Player = get_tree().get_first_node_in_group("player")
	if player == null:
		return null
	return spawn_elite(Arena.random_free_point(player.global_position, 150.0, 220.0, 20.0), ELITE_GOLD[0])


func spawn_elite(pos: Vector2, gold: int) -> EliteEnemy:
	var elite := EliteEnemy.new()
	elite.max_hp = EnemySpawner.normal_hp_at(RunState.run_time) * HP_MULTIPLIER
	elite.gold_reward = gold
	RunState.world.add_child(elite)
	elite.global_position = pos
	return elite


func _on_elite_killed(_elite: Node2D) -> void:
	if not RunState.running:
		return
	var player: Player = get_tree().get_first_node_in_group("player")
	if player == null:
		return
	# Solo un portal a la vez: el nuevo reemplaza al anterior.
	for old in get_tree().get_nodes_in_group("portal"):
		old.queue_free()
	var pos := Arena.random_free_point(player.global_position,
			ExtractionPortal.MIN_DISTANCE, ExtractionPortal.MAX_DISTANCE, 20.0)
	ExtractionPortal.spawn(pos)
