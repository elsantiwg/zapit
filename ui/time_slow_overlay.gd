class_name TimeSlowOverlay
extends ColorRect
## Capa a pantalla completa que muestra que el mundo va más lento
## (RunState.time_scale < 1): desatura y tiñe de azul lo que hay debajo.
## No sabe qué objeto lo causa; solo lee time_scale. El HUD la pone debajo de sus textos.

## time_scale con el que el efecto se ve al máximo.
const FULL_AT := 0.3

## Intensidad actual (0-1), pública para la prueba rápida.
var strength := 0.0

var _material: ShaderMaterial


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_material = ShaderMaterial.new()
	_material.shader = preload("res://ui/time_slow.gdshader")
	material = _material
	hide()


func _process(_delta: float) -> void:
	strength = clampf((1.0 - RunState.time_scale) / (1.0 - FULL_AT), 0.0, 1.0)
	visible = strength > 0.01
	if visible:
		_material.set_shader_parameter(&"strength", strength)
