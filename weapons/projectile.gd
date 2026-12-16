class_name Projectile
extends Area2D
## Proyectil del jugador. Se crea por código con Projectile.spawn(...).

const LAYER_WORLD := 1
const LAYER_ENEMIES := 4
const LAYER_PLAYER_PROJECTILES := 8

var velocity := Vector2.ZERO
var damage := 1
## Cuántos enemigos más puede atravesar (0 = se destruye al primer impacto).
var pierce := 0
var radius := 2.5
var color := Color.WHITE
var lifetime := 2.0

var _already_hit: Array[Node] = []


static func spawn(origin: Vector2, direction: Vector2, speed: float, p_damage: int,
		p_pierce := 0, p_radius := 2.5, p_color := Color.WHITE) -> Projectile:
	var p := Projectile.new()
	p.velocity = direction.normalized() * speed
	p.damage = p_damage
	p.pierce = p_pierce
	p.radius = p_radius
	p.color = p_color
	RunState.world.add_child(p)
	p.global_position = origin
	return p


func _ready() -> void:
	collision_layer = LAYER_PLAYER_PROJECTILES
	collision_mask = LAYER_WORLD | LAYER_ENEMIES
	var shape := CircleShape2D.new()
	shape.radius = radius
	var collision := CollisionShape2D.new()
	collision.shape = shape
	add_child(collision)
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	position += velocity * delta
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()


func _on_body_entered(body: Node2D) -> void:
	if body is Enemy:
		if body in _already_hit:
			return
		_already_hit.append(body)
		(body as Enemy).take_damage(damage)
		pierce -= 1
		if pierce < 0:
			queue_free()
	elif not RunState.on_projectile_hit_wall(self):
		# Chocó con una pared y ningún objeto (p. ej. Espejo Agrietado) lo salvó.
		queue_free()


func _draw() -> void:
	draw_circle(Vector2.ZERO, radius, color)
