extends Node
## Capa de entrada. Las armas y el jugador preguntan aquí; nunca leen el
## ratón o el mando directamente. Para móvil se añade un stick virtual aquí
## y nada más cambia.

enum Device { MOUSE, GAMEPAD }

const AIM_STICK_DEADZONE := 0.3

var last_device := Device.MOUSE
var _last_aim := Vector2.RIGHT


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		last_device = Device.MOUSE
	elif event is InputEventJoypadMotion and absf(event.axis_value) > AIM_STICK_DEADZONE:
		last_device = Device.GAMEPAD
	elif event is InputEventJoypadButton:
		last_device = Device.GAMEPAD


func get_move_vector() -> Vector2:
	return Input.get_vector("move_left", "move_right", "move_up", "move_down")


## Dirección normalizada hacia donde apunta el jugador desde `origin`.
func get_aim_direction(origin: Node2D) -> Vector2:
	if last_device == Device.GAMEPAD:
		var stick := Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down")
		if stick.length() > AIM_STICK_DEADZONE:
			_last_aim = stick.normalized()
		return _last_aim

	var to_mouse := origin.get_global_mouse_position() - origin.global_position
	if to_mouse.length() > 1.0:
		_last_aim = to_mouse.normalized()
	return _last_aim


## Punto del mundo al que apunta el jugador, a `max_range` como mucho de `origin`
## (para armas que se lanzan a un sitio, como el Frasco de Aceite).
## Ratón: el cursor, recortado al alcance. Mando: en la dirección del stick, al alcance máximo.
func get_aim_point(origin: Node2D, max_range: float) -> Vector2:
	if last_device == Device.GAMEPAD:
		return origin.global_position + get_aim_direction(origin) * max_range
	var to_mouse := origin.get_global_mouse_position() - origin.global_position
	return origin.global_position + to_mouse.limit_length(max_range)


func is_fire_pressed() -> bool:
	return Input.is_action_pressed("fire_active")
