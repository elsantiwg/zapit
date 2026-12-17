class_name SkeletonAlly
extends Node2D
## Esqueleto aliado (Linterna de Almas): se levanta donde murió un enemigo,
## persigue al enemigo más cercano y lo golpea durante unos segundos.
## - No es un Enemy ni está en el grupo "enemies": los enemigos lo ignoran,
##   no recibe daño y al deshacerse no da experiencia ni puede volver a levantarse.
## - Va en tiempo real (es del jugador), como las armas.

const LIFETIME := 5.0
const RISE_TIME := 0.3
const SPEED := 75.0
const SEARCH_RADIUS := 120.0
const SEARCH_INTERVAL := 0.2
const HIT_RANGE := 12.0
const HIT_INTERVAL := 0.5
## Cada golpe quita esta fracción de la vida de un enemigo normal del minuto actual.
const DAMAGE_FRACTION := 1.0 / 3.0
const GLOW := Color("3fd0e8")

var damage := 1
var hits_done := 0

var _life_left := LIFETIME
var _rise_left := RISE_TIME
var _search_left := 0.0
var _hit_left := 0.0
var _target: Node2D
var _sprite: AnimatedSprite2D


## Levanta un esqueleto en `origin` (se añade al terminar el cuadro: se llama
## desde la muerte de un enemigo, en mitad de la física).
static func spawn(origin: Vector2) -> SkeletonAlly:
	var ally := SkeletonAlly.new()
	ally.position = origin
	ally.damage = maxi(1, ceili(EnemySpawner.normal_hp_at(RunState.run_time) * DAMAGE_FRACTION))
	RunState.world.add_child.call_deferred(ally)
	return ally


func _ready() -> void:
	add_to_group("allies")
	_sprite = SpriteStrip.make_sprite("res://art/skeleton.png", Vector2i(16, 16), {
		"walk": [[0, 1], 6.0],
		"rise": [[2], 1.0],
	})
	_sprite.offset = Vector2(0, -2)
	_sprite.play("rise")
	add_child(_sprite)


func _process(delta: float) -> void:
	_life_left -= delta
	if _life_left <= 0.0:
		queue_free()
		return
	# Último segundo: parpadea para avisar de que se va a deshacer.
	_sprite.visible = _life_left > 1.0 or fmod(_life_left, 0.2) > 0.1
	queue_redraw()

	if _rise_left > 0.0:
		_rise_left -= delta
		if _rise_left <= 0.0:
			_sprite.play("walk")
		return

	_search_left -= delta
	if _search_left <= 0.0 or not _is_valid_target(_target):
		_search_left = SEARCH_INTERVAL
		_target = _find_nearest_enemy()
	if _target == null:
		return

	var to_target := _target.global_position - global_position
	if to_target.length() > HIT_RANGE:
		position += to_target.normalized() * SPEED * delta
		_sprite.flip_h = to_target.x < 0.0
	_hit_left -= delta
	if to_target.length() <= HIT_RANGE and _hit_left <= 0.0:
		_hit_left = HIT_INTERVAL
		hits_done += 1
		(_target as Enemy).take_ally_damage(damage)


func _is_valid_target(node: Node2D) -> bool:
	return is_instance_valid(node) and not node.is_queued_for_deletion()


func _find_nearest_enemy() -> Node2D:
	var nearest: Node2D = null
	var best := SEARCH_RADIUS * SEARCH_RADIUS
	for enemy: Node2D in get_tree().get_nodes_in_group("enemies"):
		if enemy.is_queued_for_deletion():
			continue
		var d := global_position.distance_squared_to(enemy.global_position)
		if d < best:
			best = d
			nearest = enemy
	return nearest


## Halo cian en el suelo: distingue a los aliados de los enemigos a simple vista.
func _draw() -> void:
	var alpha := 0.35 if _sprite == null or _sprite.visible else 0.1
	draw_circle(Vector2(0, 5), 7.0, Color(GLOW, alpha * 0.5))
	draw_arc(Vector2(0, 5), 7.0, 0.0, TAU, 16, Color(GLOW, alpha + 0.3), 1.0)
