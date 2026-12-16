class_name EliteEnemy
extends Enemy
## Élite: el Carnero de Hierro. Se crea desde código (EliteSpawner), sin .tscn.
## Ciclo: perseguir -> aviso (se detiene, parpadea y marca la línea de embestida)
## -> embestida en línea recta (no gira; atraviesa enemigos, choca con muros)
## -> aturdido (vulnerable). Todo con el reloj de partida (time_scale).
## Al morir suelta mucha experiencia, Oro y un cofre (el portal lo abre EliteSpawner).

enum State { CHASE, WINDUP, CHARGE, STUNNED }

const CHASE_TIME := 3.5
const WINDUP_TIME := 0.8
const CHARGE_TIME := 0.7
const STUN_TIME := 1.0
const CHARGE_SPEED := 180.0
const CHARGE_DAMAGE := 30
const LAYER_WORLD := 1
const LAYER_ENEMIES := 4

## Oro que suelta al morir.
var gold_reward := 30
## Color de la flecha del borde de pantalla (OffscreenIndicators).
var indicator_color := Color("ff4b3a")
var state := State.CHASE
## Embestidas completadas (la prueba rápida lo revisa).
var charges_done := 0

var _state_left := CHASE_TIME
var _charge_dir := Vector2.RIGHT


func _init() -> void:
	speed = 35.0
	contact_damage = 20
	xp_value = 15
	radius = 12.0
	gold_drop_chance = 0.0
	collision_layer = LAYER_ENEMIES
	collision_mask = LAYER_WORLD | LAYER_ENEMIES
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	var shape := CircleShape2D.new()
	shape.radius = 10.0
	var collision := CollisionShape2D.new()
	collision.shape = shape
	add_child(collision)


func _ready() -> void:
	super()
	add_to_group("elites")
	add_to_group("tracked")
	EventBus.elite_spawned.emit(self)


func _make_sprite() -> AnimatedSprite2D:
	var sprite := SpriteStrip.make_sprite("res://art/elite.png", Vector2i(24, 24), {
		"walk": [[0, 1], 4.0],
		"crouch": [[2], 1.0],
	})
	sprite.offset = Vector2(0, -6)
	return sprite


func _compute_velocity(to_player: Vector2, delta: float) -> Vector2:
	var ts := RunState.time_scale
	_state_left -= delta * ts
	match state:
		State.CHASE:
			if _state_left <= 0.0:
				# Fija la dirección al empezar el aviso: así se puede esquivar de lado.
				_charge_dir = to_player.normalized()
				_enter(State.WINDUP, WINDUP_TIME)
				return Vector2.ZERO
			return to_player.normalized() * speed * ts
		State.WINDUP:
			queue_redraw()
			_sprite.modulate = Color(1.6, 0.5, 0.5) if int(_state_left * 12) % 2 == 0 else tint
			if _state_left <= 0.0:
				_sprite.modulate = tint
				collision_mask = LAYER_WORLD  # atraviesa a los enemigos normales
				_enter(State.CHARGE, CHARGE_TIME)
			return Vector2.ZERO
		State.CHARGE:
			if _state_left <= 0.0 or _hit_wall():
				collision_mask = LAYER_WORLD | LAYER_ENEMIES
				charges_done += 1
				_enter(State.STUNNED, STUN_TIME)
				return Vector2.ZERO
			return _charge_dir * CHARGE_SPEED * ts
		State.STUNNED:
			if _state_left <= 0.0:
				_enter(State.CHASE, CHASE_TIME)
			return Vector2.ZERO
	return Vector2.ZERO


func _enter(new_state: State, duration: float) -> void:
	state = new_state
	_state_left = duration
	_sprite.play("crouch" if new_state == State.WINDUP else "walk")
	queue_redraw()


func _hit_wall() -> bool:
	for i in get_slide_collision_count():
		if get_slide_collision(i).get_collider() is StaticBody2D:
			return true
	return false


func _current_contact_damage() -> int:
	return CHARGE_DAMAGE if state == State.CHARGE else contact_damage


func _draw() -> void:
	# Aviso de embestida: una franja roja en el suelo con el recorrido.
	if state != State.WINDUP:
		return
	var length := CHARGE_SPEED * CHARGE_TIME
	var alpha := 0.25 + 0.25 * float(int(_state_left * 12) % 2)
	draw_line(Vector2.ZERO, _charge_dir * length, Color(1.0, 0.3, 0.25, alpha), 10.0)
	draw_line(Vector2.ZERO, _charge_dir * length, Color(1.0, 0.5, 0.4, alpha + 0.3), 1.0)


func _drop_loot() -> void:
	XpOrb.spawn(global_position, xp_value)
	GoldCoin.spawn_burst(global_position, gold_reward, 5)
	Chest.spawn(global_position)
	EventBus.elite_killed.emit(self)
