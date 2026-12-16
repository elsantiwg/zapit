class_name Enemy
extends CharacterBody2D
## Enemigo básico: persigue al jugador y le hace daño por contacto.
## Se mueve con RunState.time_scale (reloj de partida), no con el tiempo real.

@export var speed := 42.0
@export var max_hp := 10
@export var contact_damage := 8
@export var xp_value := 1
@export var radius := 6.0
## Tinte del sprite (blanco = colores originales). Útil para variantes como las élites.
@export var tint := Color.WHITE

var hp: int

var _player: Player
var _flash_left := 0.0
var _dead := false
var _sprite: AnimatedSprite2D


func _ready() -> void:
	hp = max_hp
	add_to_group("enemies")
	_player = get_tree().get_first_node_in_group("player")
	# El Mordisco: se estira y se aplasta al avanzar.
	_sprite = SpriteStrip.make_sprite("res://art/enemy.png", Vector2i(16, 16), {
		"walk": [[0, 1], 5.0],
	})
	_sprite.offset = Vector2(0, -2)
	_sprite.modulate = tint
	# Cada uno empieza en un cuadro distinto para que no se muevan todos a la vez.
	_sprite.frame = randi() % 2
	add_child(_sprite)


func _physics_process(delta: float) -> void:
	if _player == null or _player.dead:
		return
	var to_player := _player.global_position - global_position
	velocity = to_player.normalized() * speed * RunState.time_scale
	move_and_slide()

	# La animación también sigue el reloj de partida.
	_sprite.speed_scale = RunState.time_scale
	if to_player.x != 0.0:
		_sprite.flip_h = to_player.x < 0.0

	if to_player.length() < radius + _player.radius:
		_player.take_damage(contact_damage)

	if _flash_left > 0.0:
		_flash_left -= delta
		if _flash_left <= 0.0:
			_sprite.material = null


func take_damage(amount: int) -> void:
	if _dead:
		return
	hp -= amount
	_flash_left = 0.08
	_sprite.material = SpriteStrip.flash_material
	if hp <= 0:
		_die()


func _die() -> void:
	_dead = true
	RunState.register_kill(self)
	XpOrb.spawn(global_position, xp_value)
	queue_free()
