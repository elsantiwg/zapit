class_name BossProjectile
extends Area2D
## Proyectil del jefe: daña al jugador. Va en su propia capa (enemy_projectiles).
## - Es del mundo: se mueve y caduca con el reloj de partida (RunState.time_scale),
##   así que el Reloj del Ermitaño también lo frena.
## - No es un Projectile: no pasa por los ganchos de los objetos (el Espejo Agrietado
##   no lo hace rebotar) y los proyectiles del jugador no chocan con él.
## - Se rompe contra muros y pilares: los pilares sirven de escudo.

const LAYER_WORLD := 1
const LAYER_PLAYER := 2
const LAYER_ENEMY_PROJECTILES := 32
const COLOR := Color("b06bff")
const CORE := Color("f0dcff")

var velocity := Vector2.ZERO
var damage := 15
var radius := 4.0
## Segundos de reloj de partida que vive.
var lifetime := 3.0


static func spawn(origin: Vector2, direction: Vector2, speed: float, p_damage: int) -> BossProjectile:
	var p := BossProjectile.new()
	p.velocity = direction.normalized() * speed
	p.damage = p_damage
	RunState.world.add_child(p)
	p.global_position = origin
	return p


func _ready() -> void:
	add_to_group("boss_hazards")
	collision_layer = LAYER_ENEMY_PROJECTILES
	collision_mask = LAYER_WORLD | LAYER_PLAYER
	var shape := CircleShape2D.new()
	shape.radius = radius
	var collision := CollisionShape2D.new()
	collision.shape = shape
	add_child(collision)
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	var step := delta * RunState.time_scale
	position += velocity * step
	lifetime -= step
	if lifetime <= 0.0:
		queue_free()


func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		(body as Player).take_damage(damage)
	# Jugador, muro o pilar: el proyectil se rompe.
	queue_free()


func _draw() -> void:
	draw_circle(Vector2.ZERO, radius + 1.5, Color(COLOR, 0.35))
	draw_circle(Vector2.ZERO, radius, COLOR)
	draw_circle(Vector2.ZERO, radius * 0.45, CORE)
