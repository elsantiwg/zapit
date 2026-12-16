extends Node2D
## Escena de la partida. Arranca el reloj, conecta jugador y HUD y decide
## cuándo termina la partida.
## Esta escena se pausa entera (Game es el dueño de la pausa); el HUD y los menús
## creados aquí se marcan a sí mismos para funcionar en pausa.

@onready var _entities: Node2D = $Entities
@onready var _player: Player = $Entities/Player
@onready var _hud: Hud = $HUD
@onready var _camera: Camera2D = $Entities/Player/Camera2D

var _end_screen: EndScreen


func _ready() -> void:
	# Menús de la partida: se crean aquí (no en el .tscn) y funcionan con el juego en pausa.
	add_child(LevelUpPanel.new())
	add_child(PauseMenu.new())
	_end_screen = EndScreen.new()
	add_child(_end_screen)

	RunState.world = _entities
	_hud.bind_player(_player)
	_camera.limit_right = int(Arena.SIZE.x)
	_camera.limit_bottom = int(Arena.SIZE.y)
	EventBus.player_died.connect(_on_player_died)

	RunState.start_run(MetaState.get_loadout())


func _process(_delta: float) -> void:
	if RunState.running and RunState.run_time >= RunState.RUN_DURATION:
		_finish("victory", "¡Sobreviviste 15 minutos!")


func _unhandled_input(event: InputEvent) -> void:
	# (Reintentar con R lo maneja EndScreen. Este nodo no recibe entrada en pausa.)
	if event.is_action_pressed("debug_toggle_anchor") and RunState.running:
		# Atajo de prueba: activar / desactivar el Ancla en plena partida.
		if RunState.has_item(&"ancla"):
			RunState.remove_item(&"ancla")
		else:
			RunState.add_item(&"ancla")


func _on_player_died() -> void:
	var t := int(RunState.run_time)
	@warning_ignore("integer_division")
	_finish("died", "Has muerto a los %02d:%02d" % [t / 60, t % 60])


func _finish(result: String, title: String) -> void:
	var gold_before := MetaState.get_gold()
	RunState.end_run(result)
	Game.request_pause(&"run_end")
	_end_screen.show_result(title, "Oro total en el almacén: %d (+%d)" % [
		MetaState.get_gold(), MetaState.get_gold() - gold_before])
