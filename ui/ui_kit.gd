class_name UiKit
extends RefCounted
## Piezas de interfaz provisionales con un estilo común (menús, pausa, fin de partida,
## panel de nivel). Todo se crea desde código; no es arte final.

const BG := Color("1e1626")
const BORDER := Color("4a4256")
const ACCENT := Color("ffd86b")
const TEXT := Color("e6dfd2")
const MUTED := Color("8a7f99")
const BUTTON_SIZE := Vector2(160, 24)


static func style(border: Color, width := 1, bg := BG) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(2)
	box.content_margin_left = 6
	box.content_margin_right = 6
	return box


## Fondo oscuro semitransparente que tapa todo (y bloquea los clics al juego).
static func dim(alpha := 0.7) -> ColorRect:
	var rect := ColorRect.new()
	rect.color = Color(0.05, 0.03, 0.08, alpha)
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	return rect


static func label(text: String, font_size := 10, color := TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 3 if font_size < 14 else 4)
	return l


static func title(text: String, font_size := 16) -> Label:
	return label(text, font_size, ACCENT)


## Botón de menú: borde dorado cuando tiene el foco (teclado / mando).
static func button(text: String, on_pressed: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = BUTTON_SIZE
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_size_override("font_size", 11)
	b.add_theme_color_override("font_color", TEXT)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_focus_color", ACCENT)
	b.add_theme_stylebox_override("normal", style(BORDER))
	b.add_theme_stylebox_override("hover", style(TEXT))
	b.add_theme_stylebox_override("pressed", style(ACCENT))
	b.add_theme_stylebox_override("focus", style(ACCENT, 2, Color(0, 0, 0, 0)))
	b.pressed.connect(on_pressed)
	return b


## Columna centrada en la pantalla para títulos y botones.
static func centered_column(parent: Control, separation := 6) -> VBoxContainer:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(center)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", separation)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(column)
	return column
