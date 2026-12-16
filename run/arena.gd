class_name Arena
extends StaticBody2D
## Arena cerrada de 3×3 pantallas (1920×1080) con muros y pilares.
## Provisional: se dibuja y se crea su colisión desde código. Más adelante se
## sustituye por un TileMapLayer con pixel art sin cambiar el resto del juego.

const SIZE := Vector2(1920, 1080)
const WALL := 16.0
const TILE := 16.0

## Pilares (x, y, ancho, alto). El centro (960, 540) queda libre para el jugador.
const PILLARS: Array[Rect2] = [
	Rect2(400, 260, 48, 48), Rect2(1472, 260, 48, 48),
	Rect2(400, 772, 48, 48), Rect2(1472, 772, 48, 48),
	Rect2(880, 200, 160, 32), Rect2(880, 848, 160, 32),
	Rect2(220, 500, 32, 80), Rect2(1668, 500, 32, 80),
	Rect2(680, 420, 32, 32), Rect2(1208, 420, 32, 32),
	Rect2(680, 628, 32, 32), Rect2(1208, 628, 32, 32),
]


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	for rect in _wall_rects() + PILLARS:
		_add_box(rect)


func get_inner_rect() -> Rect2:
	return Rect2(Vector2(WALL, WALL), SIZE - Vector2(WALL, WALL) * 2.0)


## ¿Está `pos` dentro de la arena y a más de `margin` de muros y pilares?
## Geometría pura (sin física): sirve para colocar enemigos, cofres y portales.
static func is_free(pos: Vector2, margin := 8.0) -> bool:
	var inner := Rect2(Vector2(WALL, WALL), SIZE - Vector2(WALL, WALL) * 2.0).grow(-margin)
	if not inner.has_point(pos):
		return false
	for pillar in PILLARS:
		if pillar.grow(margin).has_point(pos):
			return false
	return true


## El punto libre más cercano a `pos` (busca en anillos crecientes).
static func nearest_free(pos: Vector2, margin := 8.0) -> Vector2:
	if is_free(pos, margin):
		return pos
	for r in range(8, 400, 8):
		for i in 16:
			var candidate := pos + Vector2.from_angle(TAU * i / 16.0) * r
			if is_free(candidate, margin):
				return candidate
	return SIZE / 2.0


## Un punto libre a una distancia entre `min_dist` y `max_dist` de `center`.
## Si no encuentra ninguno en `tries` intentos, devuelve el punto libre más cercano.
static func random_free_point(center: Vector2, min_dist: float, max_dist: float,
		margin := 16.0, tries := 40) -> Vector2:
	for i in tries:
		var candidate := center + Vector2.from_angle(randf() * TAU) * randf_range(min_dist, max_dist)
		if is_free(candidate, margin):
			return candidate
	return nearest_free(center + Vector2.from_angle(randf() * TAU) * min_dist, margin)


func _wall_rects() -> Array[Rect2]:
	return [
		Rect2(0, 0, SIZE.x, WALL),
		Rect2(0, SIZE.y - WALL, SIZE.x, WALL),
		Rect2(0, 0, WALL, SIZE.y),
		Rect2(SIZE.x - WALL, 0, WALL, SIZE.y),
	]


func _add_box(rect: Rect2) -> void:
	var shape := RectangleShape2D.new()
	shape.size = rect.size
	var collision := CollisionShape2D.new()
	collision.shape = shape
	collision.position = rect.get_center()
	add_child(collision)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, SIZE), Color("1d1a26"))
	# Losas del suelo
	var tile_color := Color("26222f")
	for x in range(int(WALL), int(SIZE.x - WALL), int(TILE * 2)):
		for y in range(int(WALL), int(SIZE.y - WALL), int(TILE * 2)):
			@warning_ignore("integer_division")
			if (x / int(TILE * 2) + y / int(TILE * 2)) % 2 == 0:
				draw_rect(Rect2(x, y, TILE * 2, TILE * 2), tile_color)
	for rect in _wall_rects():
		draw_rect(rect, Color("4a4256"))
	for rect in PILLARS:
		draw_rect(rect, Color("5a5068"))
		draw_rect(Rect2(rect.position, Vector2(rect.size.x, 4)), Color("7a6e8a"))
