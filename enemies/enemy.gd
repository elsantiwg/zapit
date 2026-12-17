class_name Enemy
extends CharacterBody2D
## Enemigo básico: persigue al jugador y le hace daño por contacto.
## Se mueve con RunState.time_scale (reloj de partida), no con el tiempo real.
## Las variantes (p. ej. EliteEnemy) sobrescriben _make_sprite(), _compute_velocity(),
## _current_contact_damage() y _drop_loot().

@export var speed := 42.0
@export var max_hp := 10
@export var contact_damage := 8
@export var xp_value := 1
@export var radius := 6.0
## Probabilidad de soltar 1 de Oro al morir.
@export_range(0.0, 1.0) var gold_drop_chance := 0.04
## Tinte del sprite (blanco = colores originales).
@export var tint := Color.WHITE
## Fracción del daño de los aliados (esqueletos de la Linterna) que recibe.
## Es un rasgo del enemigo: el jefe la baja para que los esqueletos no lo derritan.
@export_range(0.0, 1.0) var ally_damage_taken := 1.0

var hp: int

var _player: Player
var _flash_left := 0.0
var _dead := false
var _sprite: AnimatedSprite2D


func _ready() -> void:
	hp = max_hp
	add_to_group("enemies")
	_player = get_tree().get_first_node_in_group("player")
	_sprite = _make_sprite()
	_sprite.modulate = tint
	add_child(_sprite)


## El Mordisco: se estira y se aplasta al avanzar.
func _make_sprite() -> AnimatedSprite2D:
	var sprite := SpriteStrip.make_sprite("res://art/enemy.png", Vector2i(16, 16), {
		"walk": [[0, 1], 5.0],
	})
	sprite.offset = Vector2(0, -2)
	# Cada uno empieza en un cuadro distinto para que no se muevan todos a la vez.
	sprite.frame = randi() % 2
	return sprite


func _physics_process(delta: float) -> void:
	if _player == null or _player.dead:
		return
	var to_player := _player.global_position - global_position
	velocity = _compute_velocity(to_player, delta)
	move_and_slide()

	# La animación también sigue el reloj de partida.
	_sprite.speed_scale = RunState.time_scale
	if absf(velocity.x) > 0.01:
		_sprite.flip_h = velocity.x < 0.0

	if to_player.length() < radius + _player.radius:
		_player.take_damage(_current_contact_damage())

	if _flash_left > 0.0:
		_flash_left -= delta
		if _flash_left <= 0.0:
			_sprite.material = null


## Velocidad de este cuadro. Por defecto: ir directo hacia el jugador.
func _compute_velocity(to_player: Vector2, _delta: float) -> Vector2:
	return to_player.normalized() * speed * RunState.time_scale


func _current_contact_damage() -> int:
	return contact_damage


func take_damage(amount: int) -> void:
	if _dead:
		return
	hp -= amount
	_flash_left = 0.08
	_sprite.material = SpriteStrip.flash_material
	if hp <= 0:
		_die()


## Daño que hace un aliado (esqueleto): se aplica ally_damage_taken.
func take_ally_damage(amount: int) -> void:
	take_damage(maxi(1, roundi(amount * ally_damage_taken)))


func _die() -> void:
	_dead = true
	RunState.register_kill(self)
	_drop_loot()
	queue_free()


## Lo que suelta al morir.
func _drop_loot() -> void:
	XpOrb.spawn(global_position, xp_value)
	if randf() < gold_drop_chance:
		GoldCoin.spawn(global_position, 1)
