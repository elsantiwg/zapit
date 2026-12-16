class_name Projectile
extends Area2D
## Proyectil del jugador. Se crea por código con Projectile.spawn(...).
## Al chocar con un muro pregunta a los objetos (RunState.on_projectile_hit_wall)
## si sobrevive; un objeto puede hacerlo rebotar con bounce_off_wall().

const LAYER_WORLD := 1
const LAYER_ENEMIES := 4
const LAYER_PLAYER_PROJECTILES := 8

## De qué arma salió: así los objetos tratan distinto cada tipo de disparo.
const SOURCE_AUTO := &"auto"
const SOURCE_ACTIVE := &"active"

var velocity := Vector2.ZERO
var damage := 1
## Cuántos enemigos más puede atravesar (0 = se destruye al primer impacto).
var pierce := 0
var radius := 2.5
var color := Color.WHITE
var lifetime := 2.0
var source: StringName = SOURCE_AUTO
## Cuántas veces ha rebotado en muros.
var bounces := 0

var _already_hit: Array[Node] = []
var _last_delta := 1.0 / 60.0


static func spawn(origin: Vector2, direction: Vector2, speed: float, p_damage: int,
		p_pierce := 0, p_radius := 2.5, p_color := Color.WHITE,
		p_source: StringName = SOURCE_AUTO) -> Projectile:
	var p := Projectile.new()
	p.velocity = direction.normalized() * speed
	p.damage = p_damage
	p.pierce = p_pierce
	p.radius = p_radius
	p.color = p_color
	p.source = p_source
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
	# Por forma (no por cuerpo): la arena es un solo cuerpo con muchos muros y pilares,
	# y así cada muro nuevo que toca avisa aunque siga tocando otro.
	body_shape_entered.connect(_on_body_shape_entered)


func _physics_process(delta: float) -> void:
	_last_delta = delta
	position += velocity * delta
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()


## Rebota en el muro que acaba de tocar. Lanza un rayo corto desde un poco antes
## de su posición, en la dirección en la que viajaba, para saber qué cara tocó
## (la normal). Devuelve false si no encontró la cara (y entonces debe destruirse).
func bounce_off_wall() -> bool:
	var dir := velocity.normalized()
	var back := velocity.length() * _last_delta * 2.0 + radius * 2.0
	var query := PhysicsRayQueryParameters2D.create(
			global_position - dir * back, global_position + dir * radius * 2.0, LAYER_WORLD)
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return false
	var normal: Vector2 = hit.normal
	velocity = velocity.bounce(normal)
	# Se coloca justo fuera del muro para no volver a tocarlo en el siguiente cuadro.
	global_position = hit.position + normal * (radius + 1.0)
	bounces += 1
	# Tras rebotar puede volver a golpear a los mismos enemigos.
	_already_hit.clear()
	return true


func _on_body_shape_entered(_rid: RID, body: Node2D, _body_shape: int, _local_shape: int) -> void:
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
