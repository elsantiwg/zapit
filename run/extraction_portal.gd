class_name ExtractionPortal
extends Node2D
## Portal de extracción: aparece al morir un élite, lejos del jugador, y dura
## duration segundos de reloj de partida (30, o 60 con la mejora Portal estable). Si el jugador entra, la partida termina
## con "extracted" (Run escucha EventBus.player_extracted).

const ENTER_RADIUS := 14.0
const MIN_DISTANCE := 300.0
const MAX_DISTANCE := 450.0
const COLOR := Color("6fd3e8")

## Color de la flecha del borde de pantalla (OffscreenIndicators).
var indicator_color := COLOR
## Segundos que dura (lo dice MetaState: mejora Portal estable).
var duration := MetaState.get_portal_duration()

var _opened_at := 0.0
var _player: Player
var _used := false


static func spawn(pos: Vector2) -> ExtractionPortal:
	var portal := ExtractionPortal.new()
	RunState.world.add_child.call_deferred(portal)
	portal.position = pos
	return portal


func _ready() -> void:
	add_to_group("portal")
	add_to_group("tracked")
	_opened_at = RunState.run_time
	_player = get_tree().get_first_node_in_group("player")


func time_left() -> float:
	return maxf(duration - (RunState.run_time - _opened_at), 0.0)


func _process(_delta: float) -> void:
	queue_redraw()
	if not RunState.running or _used:
		return
	if time_left() <= 0.0:
		queue_free()
		return
	if _player and not _player.dead \
			and global_position.distance_to(_player.global_position) < ENTER_RADIUS:
		_used = true
		EventBus.player_extracted.emit()


func _draw() -> void:
	# Anillos que giran y laten; parpadea en los últimos 5 segundos.
	var t := RunState.run_time
	var left := time_left()
	var alpha := 1.0 if left > 5.0 or int(left * 6) % 2 == 0 else 0.4
	draw_circle(Vector2.ZERO, 16.0, Color(COLOR, 0.15 * alpha))
	for i in 3:
		var r := 6.0 + i * 5.0 + sin(t * 3.0 + i) * 1.5
		var start := t * (2.0 - i * 0.6)
		draw_arc(Vector2.ZERO, r, start, start + TAU * 0.7, 24, Color(COLOR, (0.9 - i * 0.2) * alpha), 1.5)
	var font := ThemeDB.fallback_font
	var text := "%d" % ceili(left)
	draw_string_outline(font, Vector2(-10, -22), text, HORIZONTAL_ALIGNMENT_CENTER, 20, 12, 3, Color.BLACK)
	draw_string(font, Vector2(-10, -22), text, HORIZONTAL_ALIGNMENT_CENTER, 20, 12, Color.WHITE)
