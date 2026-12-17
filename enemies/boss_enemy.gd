class_name BossEnemy
extends Enemy
## Jefe del minuto 14: el Carcelero Hueco. Se crea desde código (BossSpawner), sin .tscn.
## Hereda de Enemy y NO de EliteEnemy: al morir no abre portal ni cuenta como élite
## (el Arcabuz no da bala).
##
## Ciclo: perseguir -> ataque (alterna abanico y golpe en el suelo) -> cansado (ventana
## para castigarlo) -> perseguir. Cada ataque tiene un aviso visual antes.
## - Abanico: se para, parpadea y marca en el suelo las 7 líneas; luego dispara.
## - Golpe en el suelo: marca círculos (uno sobre el jugador) que explotan tras un retraso.
## Fase 2 (≤ 50 % de vida): avisos y esperas un 30 % más cortos, abanico doble
## (la segunda ráfaga tapa los huecos de la primera) y cada golpe va seguido de un abanico.
## Todo va con el reloj de partida (time_scale), como el resto del mundo.

enum State { CHASE, FAN_WINDUP, FAN_FOLLOWUP, SLAM_WINDUP, RECOVER }

const DISPLAY_NAME := "El Carcelero Hueco"
## Vida = esta cantidad × la de un enemigo normal en ese momento (~1570 en el minuto 14).
const HP_MULTIPLIER := 28
const GOLD_REWARD := 100
const PHASE2_RATIO := 0.5
## En fase 2 los avisos y las esperas duran esto (× 0,7 = un 30 % menos).
const PHASE2_TIME_FACTOR := 0.7

const CHASE_TIME := 2.0
const RECOVER_TIME := 0.8

const FAN_WINDUP_TIME := 0.8
const FAN_COUNT := 7
## Separación entre proyectiles del abanico (15°): 7 × 15° = 90° en total.
const FAN_STEP := PI / 12.0
const FAN_SPEED := 120.0
const FAN_DAMAGE := 15
## Fase 2: segunda ráfaga, girada medio hueco, tras esta espera.
const FAN_FOLLOWUP_DELAY := 0.35
## Largo de las líneas de aviso del abanico.
const FAN_TELEGRAPH_LENGTH := 70.0

const SLAM_DELAY := 1.2
const SLAM_RADIUS := 30.0
const SLAM_DAMAGE := 25
## Círculos por golpe en fase 1 y fase 2.
const SLAM_COUNT: Array[int] = [4, 6]
const SLAM_SPREAD_MIN := 40.0
const SLAM_SPREAD_MAX := 110.0

const LAYER_WORLD := 1
const LAYER_ENEMIES := 4
const TELEGRAPH_COLOR := Color("b06bff")

## Color de la flecha del borde de pantalla (OffscreenIndicators).
var indicator_color := Color("b06bff")
var phase := 1
var state := State.CHASE
## Contadores para la prueba rápida.
var fans_fired := 0
var slams_done := 0

var _state_left := CHASE_TIME + 0.5  # un poco más al aparecer: que dé tiempo a verlo
var _fan_dir := Vector2.RIGHT
var _next_is_slam := false


func _init() -> void:
	speed = 30.0
	contact_damage = 20
	xp_value = 0  # la recompensa es el cofre y el Oro (la partida termina enseguida)
	radius = 16.0
	gold_drop_chance = 0.0
	ally_damage_taken = 0.25
	collision_layer = LAYER_ENEMIES
	# Solo choca con el mundo: atraviesa la horda en vez de quedarse atascado.
	collision_mask = LAYER_WORLD
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	var shape := CircleShape2D.new()
	shape.radius = 14.0
	var collision := CollisionShape2D.new()
	collision.shape = shape
	add_child(collision)


func _ready() -> void:
	super()
	add_to_group("boss")
	add_to_group("tracked")
	EventBus.boss_spawned.emit(self)


func _make_sprite() -> AnimatedSprite2D:
	var sprite := SpriteStrip.make_sprite("res://art/boss.png", Vector2i(32, 32), {
		"walk": [[0, 1], 3.0],
		"crouch": [[2], 1.0],
	})
	sprite.offset = Vector2(0, -10)
	return sprite


func _compute_velocity(to_player: Vector2, delta: float) -> Vector2:
	var ts := RunState.time_scale
	_state_left -= delta * ts
	match state:
		State.CHASE:
			if _state_left <= 0.0:
				_start_next_attack(to_player)
				return Vector2.ZERO
			return to_player.normalized() * speed * ts
		State.FAN_WINDUP:
			_blink()
			if _state_left <= 0.0:
				_fire_fan(0.0)
				if phase == 2:
					_enter(State.FAN_FOLLOWUP, FAN_FOLLOWUP_DELAY)
				else:
					_enter(State.RECOVER, _t(RECOVER_TIME))
		State.FAN_FOLLOWUP:
			if _state_left <= 0.0:
				_fire_fan(0.5)
				_enter(State.RECOVER, _t(RECOVER_TIME))
		State.SLAM_WINDUP:
			_blink()
			if _state_left <= 0.0:
				slams_done += 1
				if phase == 2:
					_start_fan(to_player)  # combinado: tras el golpe, abanico
				else:
					_enter(State.RECOVER, _t(RECOVER_TIME))
		State.RECOVER:
			if _state_left <= 0.0:
				_enter(State.CHASE, _t(CHASE_TIME))
	return Vector2.ZERO


## Tiempo de un aviso o espera según la fase.
func _t(seconds: float) -> float:
	return seconds * (PHASE2_TIME_FACTOR if phase == 2 else 1.0)


func _start_next_attack(to_player: Vector2) -> void:
	if _next_is_slam:
		_start_slam()
	else:
		_start_fan(to_player)
	_next_is_slam = not _next_is_slam


## Fija la dirección al empezar el aviso: las líneas marcan exactamente por dónde irán.
func _start_fan(to_player: Vector2) -> void:
	_fan_dir = to_player.normalized() if to_player.length() > 0.1 else Vector2.DOWN
	_enter(State.FAN_WINDUP, _t(FAN_WINDUP_TIME))


func _fire_fan(offset_steps: float) -> void:
	fans_fired += 1
	for dir in _fan_directions(offset_steps):
		BossProjectile.spawn(global_position + dir * radius, dir, FAN_SPEED, FAN_DAMAGE)


func _fan_directions(offset_steps: float) -> Array[Vector2]:
	var dirs: Array[Vector2] = []
	for i in FAN_COUNT:
		dirs.append(_fan_dir.rotated((i - (FAN_COUNT - 1) / 2.0 + offset_steps) * FAN_STEP))
	return dirs


## Un círculo sobre el jugador y el resto alrededor; todos explotan a la vez.
func _start_slam() -> void:
	var delay := _t(SLAM_DELAY)
	var center := _player.global_position
	SlamZone.spawn(center, SLAM_RADIUS, delay, SLAM_DAMAGE)
	for i in SLAM_COUNT[phase - 1] - 1:
		var pos := Arena.random_free_point(center, SLAM_SPREAD_MIN, SLAM_SPREAD_MAX, 8.0)
		SlamZone.spawn(pos, SLAM_RADIUS, delay, SLAM_DAMAGE)
	_enter(State.SLAM_WINDUP, delay)


func _enter(new_state: State, duration: float) -> void:
	state = new_state
	_state_left = duration
	_sprite.modulate = tint
	var crouch := new_state == State.FAN_WINDUP or new_state == State.SLAM_WINDUP
	_sprite.play("crouch" if crouch else "walk")
	queue_redraw()


## Parpadeo de aviso mientras prepara un ataque.
func _blink() -> void:
	queue_redraw()
	_sprite.modulate = Color(1.6, 0.8, 1.9) if int(_state_left * 12.0) % 2 == 0 else tint


func take_damage(amount: int) -> void:
	super(amount)
	if not _dead and phase == 1 and hp <= max_hp * PHASE2_RATIO:
		phase = 2
		tint = Color(1.3, 0.75, 0.85)  # se enrojece
		_sprite.modulate = tint
		EventBus.boss_phase_changed.emit(phase)


func _draw() -> void:
	# Aviso del abanico: las líneas por donde saldrán los proyectiles.
	if state != State.FAN_WINDUP:
		return
	var alpha := 0.25 + 0.3 * float(int(_state_left * 12.0) % 2)
	for dir in _fan_directions(0.0):
		draw_line(dir * radius, dir * FAN_TELEGRAPH_LENGTH, Color(TELEGRAPH_COLOR, alpha), 3.0)
	if phase == 2:
		# La segunda ráfaga, más tenue.
		for dir in _fan_directions(0.5):
			draw_line(dir * radius, dir * FAN_TELEGRAPH_LENGTH * 0.7, Color(TELEGRAPH_COLOR, alpha * 0.5), 1.0)


func _drop_loot() -> void:
	# El Oro va directo (no en monedas): la partida termina poco después y no se perdería nada.
	RunState.add_gold(GOLD_REWARD)
	Chest.spawn(global_position, true)
	EventBus.boss_killed.emit(self)
