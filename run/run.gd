extends Node2D
## Escena de la partida. Arranca el reloj, conecta jugador y HUD y decide
## cuándo termina la partida:
## - "died": el jugador muere.
## - "extracted": entra en un portal de extracción.
## - "victory": mató al jefe y se cerró el panel de su cofre (y cualquier otra ventana).
## - "fled": llegó el 15:00 con el jefe vivo (se asegura todo, sin recompensa del jefe).
## Esta escena se pausa entera (Game es el dueño de la pausa); el HUD y los menús
## creados aquí se marcan a sí mismos para funcionar en pausa.

@onready var _entities: Node2D = $Entities
@onready var _player: Player = $Entities/Player
@onready var _hud: Hud = $HUD
@onready var _camera: Camera2D = $Entities/Player/Camera2D

var _end_screen: EndScreen
var _elite_spawner: EliteSpawner
var _boss_spawner: BossSpawner
## Se abrió el cofre del jefe: la victoria llega cuando no quede ninguna ventana abierta.
var _victory_pending := false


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
	# Jefe del minuto 14 (aviso a las 13:55).
	_boss_spawner = BossSpawner.new()
	add_child(_boss_spawner)

	RunState.world = _entities
	RunState.player = _player
	_hud.bind_player(_player)
	_camera.limit_right = int(Arena.SIZE.x)
	_camera.limit_bottom = int(Arena.SIZE.y)
	EventBus.player_died.connect(_on_player_died)
	EventBus.player_extracted.connect(_on_player_extracted)
	EventBus.boss_chest_opened.connect(func() -> void: _victory_pending = true)

	RunState.start_run(MetaState.get_loadout())
	# Con la Mochila ya cargada: un objeto (p. ej. el Arcabuz) puede cambiar el arma activa.
	_player.refresh_active_weapon()


func _process(_delta: float) -> void:
	if not RunState.running:
		return
	# (Este nodo no procesa en pausa: si hay un panel abierto, espera a que se cierre.)
	if _victory_pending and not Game.is_modal_open():
		_finish("victory", "¡Derrotaste a %s!" % BossEnemy.DISPLAY_NAME)
	elif RunState.run_time >= RunState.RUN_DURATION and not RunState.boss_defeated:
		_finish("fled", "Huiste de la cripta")


func _unhandled_input(event: InputEvent) -> void:
	# (Reintentar con R lo maneja EndScreen. Este nodo no recibe entrada en pausa.)
	# Atajos de depuración: solo en builds de depuración (editor o exportación "debug").
	# En la versión exportada en modo release no existen.
	if not RunState.running or not Platform.is_debug_build():
		return
	if event.is_action_pressed("debug_toggle_anchor"):
		_toggle_item(&"ancla")  # F1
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
	elif event.is_action_pressed("debug_spawn_boss"):
		_boss_spawner.spawn_near_player()  # F7
	elif event.is_action_pressed("debug_toggle_dice"):
		_toggle_item(&"dado_necio")  # F8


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
