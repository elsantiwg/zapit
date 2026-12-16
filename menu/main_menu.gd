class_name MainMenu
extends Control
## Menú principal (escena principal del proyecto): Jugar, Opciones, Salir.
## Todo se crea desde código; el .tscn solo tiene este nodo.
## Navegación: ratón, flechas + Enter, o cruceta + A. En Opciones, Esc / B vuelve.

# Públicos para que la prueba rápida compruebe el foco.
var play_button: Button
var options_button: Button
var fullscreen_button: Button

var _main: VBoxContainer
var _options: VBoxContainer


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()
	_show_main(play_button)


func is_options_open() -> bool:
	return _options.visible


func _unhandled_input(event: InputEvent) -> void:
	if is_options_open() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_show_main(options_button)


func _show_main(focus: Button) -> void:
	_options.hide()
	_main.show()
	focus.grab_focus()


func _show_options() -> void:
	_main.hide()
	_options.show()
	_update_fullscreen_text()
	fullscreen_button.grab_focus()


func _toggle_fullscreen() -> void:
	Settings.set_fullscreen(not Settings.is_fullscreen())
	_update_fullscreen_text()


func _update_fullscreen_text() -> void:
	fullscreen_button.text = "Pantalla completa: %s" % ("Sí" if Settings.is_fullscreen() else "No")


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color("1d1a26")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	# El Farolero, grande, como adorno.
	var hero := SpriteStrip.make_sprite("res://art/player.png", Vector2i(16, 16), {
		"idle": [[0, 1], 3.0],
	})
	hero.scale = Vector2(4, 4)
	hero.position = Vector2(320, 74)
	add_child(hero)

	_main = UiKit.centered_column(self)
	_main.add_child(Control.new())
	_main.get_child(0).custom_minimum_size = Vector2(0, 96)  # deja sitio al Farolero
	_main.add_child(UiKit.title("Mazmorra Survivors", 24))
	_main.add_child(UiKit.label(_stats_text(), 9, UiKit.MUTED))
	play_button = UiKit.button("Jugar", Game.go_to_camp)
	_main.add_child(play_button)
	options_button = UiKit.button("Opciones", _show_options)
	_main.add_child(options_button)
	if Platform.can_quit():
		_main.add_child(UiKit.button("Salir", Game.quit_game))

	_options = UiKit.centered_column(self)
	_options.add_child(UiKit.title("Opciones"))
	fullscreen_button = UiKit.button("", _toggle_fullscreen)
	fullscreen_button.custom_minimum_size.x = 200
	_options.add_child(fullscreen_button)
	_options.add_child(UiKit.button("Volver", _show_main.bind(options_button)))


func _stats_text() -> String:
	var stats: Dictionary = MetaState.data.stats
	var t := int(stats.best_time)
	@warning_ignore("integer_division")
	return "Partidas: %d   ·   Mejor tiempo: %02d:%02d   ·   Oro: %d" % [
		int(stats.runs), t / 60, t % 60, MetaState.get_gold()]
