extends Node2D
## Escena de la partida. Arranca el reloj, conecta jugador y HUD y decide
## cuándo termina la partida (muerte, extracción o victoria).
## Esta escena se pausa entera (Game es el dueño de la pausa); el HUD y los menús
## creados aquí se marcan a sí mismos para funcionar en pausa.

@onready var _entities: Node2D = $Entities
@onready var _player: Player = $Entities/Player
@onready var _hud: Hud = $HUD
@onready var _camera: Camera2D = $Entities/Player/Camera2D

var _end_screen: EndScreen
var _elite_spawner: EliteSpawner


func _ready() -> void:
	# Menús de la partida: se crean aquí (no en el .tscn) y funcionan con el juego en pausa.
	add_child(LevelUpPanel.new())
	add_child(ChestPanel.new())
	add_child(PauseMenu.new())
	_end_screen = EndScreen.new()
	add_child(_end_screen)
	# Élites a los minutos 5 y 10 (y el portal cuando mueren).
	_elite_spawner = EliteSpawner.new()
	add_child(_elite_spawner)

	RunState.world = _entities
	RunState.player = _player
	_hud.bind_player(_player)
	_camera.limit_right = int(Arena.SIZE.x)
	_camera.limit_bottom = int(Arena.SIZE.y)
	EventBus.player_died.connect(_on_player_died)
	EventBus.player_extracted.connect(_on_player_extracted)

	RunState.start_run(MetaState.get_loadout())
	# Con la Mochila ya cargada: un objeto (p. ej. el Arcabuz) puede cambiar el arma activa.
	_player.refresh_active_weapon()


func _process(_delta: float) -> void:
	if RunState.running and RunState.run_time >= RunState.RUN_DURATION:
		_finish("victory", "¡Sobreviviste 15 minutos!")


func _unhandled_input(event: InputEvent) -> void:
	# (Reintentar con R lo maneja EndScreen. Este nodo no recibe entrada en pausa.)
	if not RunState.running:
		return
	if event.is_action_pressed("debug_toggle_anchor"):
		# Atajo de prueba: activar / desactivar el Ancla en plena partida.
		_toggle_item(&"ancla")
	elif not Platform.is_debug_build():
		return
	elif event.is_action_pressed("debug_toggle_mirror"):
		_toggle_item(&"espejo_agrietado")  # F4
	elif event.is_action_pressed("debug_toggle_clock"):
		_toggle_item(&"reloj_ermitano")  # F5
	elif event.is_action_pressed("debug_toggle_lantern"):
		_toggle_item(&"linterna_almas")  # F6
	elif event.is_action_pressed("debug_spawn_elite"):
		_elite_spawner.spawn_near_player()  # F2
	elif event.is_action_pressed("debug_skip_minute"):
		RunState.run_time += 60.0  # F3


## Atajo de prueba: activa o desactiva un objeto raro sin esperar al cofre.
func _toggle_item(id: StringName) -> void:
	if RunState.has_item(id):
		RunState.remove_item(id)
	else:
		RunState.add_item(id)


func _on_player_died() -> void:
	var t := int(RunState.run_time)
	@warning_ignore("integer_division")
	_finish("died", "Has muerto a los %02d:%02d" % [t / 60, t % 60])


func _on_player_extracted() -> void:
	_finish("extracted", "¡Extracción completada!")


func _finish(result: String, title: String) -> void:
	if not RunState.running:
		return
	RunState.end_run(result)
	Game.request_pause(&"run_end")
	_end_screen.show_summary(title, RunState.last_summary)
