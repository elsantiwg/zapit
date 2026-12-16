class_name OffscreenIndicators
extends Control
## Flechas en el borde de la pantalla que señalan lo que está fuera de la cámara:
## todo nodo del grupo "tracked" (élites, cofres, portal). El color sale de su
## propiedad `indicator_color`. Solo dibuja; no cambia nada del juego.

const MARGIN := 14.0
const SIZE := 6.0

## Cuántas flechas se dibujaron en el último cuadro (la prueba rápida lo revisa).
var visible_count := 0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	visible_count = 0
	var screen := get_viewport_rect()
	var inner := screen.grow(-MARGIN)
	var center := screen.get_center()
	var pulse := 0.75 + 0.25 * sin(Time.get_ticks_msec() / 150.0)
	for node: Node in get_tree().get_nodes_in_group("tracked"):
		var target := node as Node2D
		if target == null or not target.is_inside_tree():
			continue
		# Posición en pantalla (incluye la cámara).
		var pos := target.get_global_transform_with_canvas().origin
		if screen.has_point(pos):
			continue
		var dir := (pos - center).normalized()
		var edge := _clamp_to_rect(center, dir, inner)
		var color: Color = target.get("indicator_color") if "indicator_color" in target else Color.WHITE
		color.a = pulse
		var side := dir.orthogonal() * SIZE * 0.7
		draw_colored_polygon(PackedVector2Array([
			edge + dir * SIZE, edge - dir * SIZE * 0.6 + side, edge - dir * SIZE * 0.6 - side,
		]), color)
		visible_count += 1


## Punto donde el rayo desde `origin` en dirección `dir` sale del rectángulo.
func _clamp_to_rect(origin: Vector2, dir: Vector2, rect: Rect2) -> Vector2:
	var t := INF
	if dir.x > 0.0: t = minf(t, (rect.end.x - origin.x) / dir.x)
	elif dir.x < 0.0: t = minf(t, (rect.position.x - origin.x) / dir.x)
	if dir.y > 0.0: t = minf(t, (rect.end.y - origin.y) / dir.y)
	elif dir.y < 0.0: t = minf(t, (rect.position.y - origin.y) / dir.y)
	return origin + dir * t
