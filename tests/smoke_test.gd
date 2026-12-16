extends Node
## Prueba rápida sin ventana. Ejecutar desde la carpeta del proyecto:
##   godot --headless --fixed-fps 60 res://tests/smoke_test.tscn
##
## Recorrido (todo con eventos de entrada reales: ui_down, ui_accept, pause, R…):
## 1. Menú principal: foco inicial, Opciones > pantalla completa (se guarda en "settings").
## 2. Jugar. Partida 1 (~40 s): dispara, menú de pausa, subida de nivel de golpe
##    (3 paneles; Esc no debe abrir la pausa encima), Ancla, Farol, muerte.
## 3. Pantalla final: foco en Reintentar, Esc no abre la pausa, R reintenta.
## 4. Partida 2: recibe Oro y un objeto; pausa > Volver al menú > Sí -> reglas de abandono.
##
## Usa un perfil de guardado aparte (Platform.use_test_profile): no toca el guardado real.

## Cuadros que espera con el panel abierto antes de elegir (más que INPUT_DELAY).
const PANEL_WAIT_FRAMES := 30
## Límite total de cuadros: si algo se atasca, falla en vez de colgarse.
const MAX_TOTAL_FRAMES := 9000

var _phase := "setup"
var _frame := 0
var _total_frames := 0
var _hold_timeline := false
var _failures: Array[String] = []
var _max_enemies := 0
var _max_projectiles_moving := 0
var _max_projectiles_still := 0

# Panel de subida de nivel
var _panel_ref: LevelUpPanel
var _panel_seen := 0
var _panels_count := 0
var _panel_wait := 0
var _choices := 0
var _time_at_open := 0.0
var _release_action := ""
var _levels_before_burst := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Platform.use_test_profile()
	MetaState.load_game()
	Settings.load_settings()
	_check_roll()
	_start.call_deferred()


## Deja de ser la "escena actual": así los cambios de escena de Game no borran la prueba.
func _start() -> void:
	get_tree().current_scene = null
	await _test_main_menu()
	_phase = "run1"


func _process(_delta: float) -> void:
	_total_frames += 1
	if _total_frames > MAX_TOTAL_FRAMES:
		_fail("la prueba no terminó en %d cuadros (fase %s)" % [MAX_TOTAL_FRAMES, _phase])
		_finish()
		return
	if _release_action != "":
		_send_action(_release_action, false)
		_release_action = ""
	# Mientras el panel está abierto, la línea de tiempo de la prueba no avanza.
	if _handle_level_up_panel():
		return
	if _phase == "run1" and not _hold_timeline:
		_run1_timeline()


# --- 1. Menú principal ---------------------------------------------------------

func _test_main_menu() -> void:
	Game.go_to_menu()
	var menu: MainMenu = await _wait_for_scene(Game.MENU_SCENE)
	if menu == null:
		return
	await _frames(2)
	_expect_focus(menu.play_button, "menú: el foco inicial no está en Jugar")
	await _tap("ui_down")
	_expect_focus(menu.options_button, "menú: flecha abajo no llevó a Opciones")
	await _tap("ui_accept")
	if not menu.is_options_open():
		_fail("menú: Opciones no se abrió con Enter")
	_expect_focus(menu.fullscreen_button, "opciones: el foco no está en pantalla completa")
	await _tap("ui_accept")
	if not Settings.is_fullscreen():
		_fail("opciones: no se activó la pantalla completa")
	if not bool(Platform.load_data("settings").get("fullscreen", false)):
		_fail("opciones: la pantalla completa no se guardó en 'settings'")
	if Platform.load_data("meta").has("fullscreen"):
		_fail("opciones: la pantalla completa se guardó en 'meta'")
	await _tap("ui_accept")
	if Settings.is_fullscreen():
		_fail("opciones: no se desactivó la pantalla completa")
	await _tap("ui_cancel")
	if menu.is_options_open():
		_fail("opciones: Esc no volvió al menú")
	_expect_focus(menu.options_button, "menú: al volver, el foco no está en Opciones")
	await _tap("ui_up")
	await _tap("ui_accept")  # Jugar
	await _wait_for_scene(Game.RUN_SCENE)
	if get_tree().paused:
		_fail("la partida empezó en pausa")


# --- 2. Partida 1 ----------------------------------------------------------------

func _run1_timeline() -> void:
	_frame += 1
	var run_state := RunState
	var player: Player = get_tree().get_first_node_in_group("player")
	if player == null:
		return

	_max_enemies = maxi(_max_enemies, get_tree().get_node_count_in_group("enemies"))

	if _frame == 2:
		Input.action_press("fire_active")
	# Segundo 5: menú de pausa.
	if _frame == 300:
		_hold_timeline = true
		_test_pause_menu()
	# Segundo 10: experiencia para 3 niveles de golpe -> 3 paneles seguidos (teclas 1, 2, 3).
	if _frame == 600:
		_levels_before_burst = run_state.level
		var amount: int = -run_state.xp
		for i in 3:
			amount += 5 + (run_state.level - 1 + i) * 4  # igual que RunState.xp_to_next_level()
		run_state.add_xp(amount)
	if _frame == 601 and run_state.level - _levels_before_burst != 3:
		_fail("la experiencia de golpe no subió 3 niveles")
	if _frame == 900:
		Input.action_release("fire_active")
	# Segundos 15-20: moviéndose sin Ancla.
	if _frame == 900:
		Input.action_press("move_right")
	if _frame > 900 and _frame < 1200:
		_max_projectiles_moving = maxi(_max_projectiles_moving, _count_projectiles())
	if _frame == 1200:
		Input.action_release("move_right")
		run_state.add_item(&"ancla")
	# Segundos 20-30: quieto con Ancla -> debe disparar en 8 direcciones.
	if _frame > 1260 and _frame < 1800:
		_max_projectiles_still = maxi(_max_projectiles_still, _count_projectiles())
	# Segundo 31: el Farol Ardiente debe añadir su aura al jugador.
	if _frame == 1850:
		run_state.apply_upgrade(load("res://upgrades/data/farol_ardiente.tres"))
	if _frame == 1860:
		var auras := player.get_children().filter(func(c: Node) -> bool: return c is LanternAura)
		if auras.size() != 1:
			_fail("el Farol Ardiente no añadió exactamente un aura (%d)" % auras.size())
	if _frame == 2400:
		player.take_damage(9999)
	if _frame == 2410:
		_phase = "after_run1"
		_check_run1(run_state)
		_test_end_and_abandon()


func _test_pause_menu() -> void:
	var menu: PauseMenu = get_tree().get_first_node_in_group("pause_menu")
	var t0 := RunState.run_time
	await _tap("pause")
	if not menu.is_open or not get_tree().paused:
		_fail("pausa: Esc no abrió el menú de pausa")
	_expect_focus(menu.continue_button, "pausa: el foco no está en Continuar")
	await _frames(20)
	if not is_equal_approx(RunState.run_time, t0):
		_fail("pausa: el reloj de partida avanzó en pausa")
	await _tap("pause")
	if menu.is_open or get_tree().paused:
		_fail("pausa: Esc no cerró el menú de pausa")
	await _tap("pause")
	await _tap("ui_accept")  # Continuar
	if menu.is_open or get_tree().paused:
		_fail("pausa: Continuar no reanudó el juego")
	_hold_timeline = false


# --- 3 y 4. Pantalla final y abandono ----------------------------------------------

func _test_end_and_abandon() -> void:
	var end: EndScreen = get_tree().get_first_node_in_group("end_screen")
	var pause: PauseMenu = get_tree().get_first_node_in_group("pause_menu")
	if end == null or not end.is_shown:
		_fail("fin: no se mostró la pantalla de fin de partida")
		_finish()
		return
	_expect_focus(end.retry_button, "fin: el foco no está en Reintentar")
	await _tap("pause")
	if pause.is_open:
		_fail("fin: Esc abrió el menú de pausa sobre la pantalla final")
	if not get_tree().paused:
		_fail("fin: el juego dejó de estar en pausa en la pantalla final")

	# R = Reintentar -> partida 2.
	var old_scene_id := get_tree().current_scene.get_instance_id()
	await _tap("restart")
	await _wait_for_scene(Game.RUN_SCENE, old_scene_id)
	if get_tree().paused or not RunState.running:
		_fail("reintentar: la partida 2 no empezó bien")

	# Partida 2: Oro e item encontrados, luego abandonar desde la pausa.
	await _frames(10)
	var gold_before := MetaState.get_gold()
	RunState.add_gold(100)
	RunState.add_item(&"ancla", true)
	pause = get_tree().get_first_node_in_group("pause_menu")
	await _tap("pause")
	await _tap("ui_down")
	await _tap("ui_down")
	await _tap("ui_accept")  # Volver al menú
	if not pause.is_confirming:
		_fail("abandonar: Volver al menú no pidió confirmación")
	_expect_focus(pause.confirm_no_button, "abandonar: la confirmación no empieza en No")
	await _tap("ui_down")
	await _tap("ui_accept")  # Sí, abandonar
	await _wait_for_scene(Game.MENU_SCENE)
	await _frames(2)

	var gold_after := MetaState.get_gold()
	var saved: Dictionary = Platform.load_data("meta")
	print("Abandono: Oro %d -> %d · Almacén %s · partidas %d" % [
		gold_before, gold_after, MetaState.get_storage(), int(saved.stats.runs)])
	if gold_after != gold_before + 50:
		_fail("abandonar: se esperaba +50 de Oro y hubo %+d" % (gold_after - gold_before))
	if "ancla" in MetaState.get_storage():
		_fail("abandonar: el objeto encontrado llegó al Almacén")
	if int(saved.stats.runs) != 2:
		_fail("abandonar: el guardado no registró la partida abandonada")
	if RunState.running or get_tree().paused:
		_fail("abandonar: el menú quedó en pausa o con la partida en curso")
	_finish()


# --- Panel de subida de nivel ----------------------------------------------------

## Devuelve true si el panel está abierto. Revisa sus opciones y elige con una tecla real.
## Además prueba que Esc no abre la pausa encima del panel.
func _handle_level_up_panel() -> bool:
	var panel: LevelUpPanel = get_tree().get_first_node_in_group("level_up_panel")
	if panel == null or not panel.is_open:
		return false
	if panel != _panel_ref or panel.times_opened != _panel_seen:
		# Panel nuevo.
		_panel_ref = panel
		_panel_seen = panel.times_opened
		_panels_count += 1
		_panel_wait = 0
		_time_at_open = RunState.run_time
		_check_options(panel.options)
	_panel_wait += 1
	if _panel_wait == 5:
		_send_action("pause", true)
		_release_action = "pause"
	if _panel_wait == PANEL_WAIT_FRAMES:
		var pause: PauseMenu = get_tree().get_first_node_in_group("pause_menu")
		if pause and pause.is_open:
			_fail("Esc abrió el menú de pausa encima del panel de nivel")
		if not get_tree().paused:
			_fail("el juego no se pausó con el panel abierto")
		if not is_equal_approx(RunState.run_time, _time_at_open):
			_fail("el reloj de partida avanzó con el panel abierto")
		var key := (_choices % 3) + 1
		if key > panel.options.size():
			key = 1
		_choices += 1
		_send_action("choose_%d" % key, true)
		_release_action = "choose_%d" % key
	return true


func _check_options(options: Array[UpgradeData]) -> void:
	if options.is_empty():
		_fail("el panel salió sin opciones")
	var ids: Array[StringName] = []
	for upgrade in options:
		if upgrade.id in ids:
			_fail("el panel repitió %s" % upgrade.id)
		ids.append(upgrade.id)
		if not upgrade.is_fallback() and RunState.upgrade_level(upgrade.id) >= upgrade.max_level:
			_fail("el panel ofreció %s ya al máximo" % upgrade.id)


## Prueba el sorteo sin abrir el panel.
func _check_roll() -> void:
	var all := UpgradeDB.all_upgrades()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	for n in 200:
		var opts := UpgradeDB.roll({}, 3, rng)
		if opts.size() != 3:
			_fail("el sorteo normal no dio 3 opciones")
			break
		if opts[0] == opts[1] or opts[0] == opts[2] or opts[1] == opts[2]:
			_fail("el sorteo repitió una mejora")
			break
	# Todo al máximo menos dos -> solo esas dos.
	var levels := {}
	for u in all:
		levels[u.id] = u.max_level
	levels[all[0].id] = 0
	levels[all[1].id] = all[1].max_level - 1
	var two := UpgradeDB.roll(levels, 3, rng)
	if two.size() != 2 or not (all[0] in two and all[1] in two):
		_fail("con 2 mejoras disponibles el sorteo dio %d" % two.size())
	# Todo al máximo -> Pan Duro.
	levels[all[0].id] = all[0].max_level
	levels[all[1].id] = all[1].max_level
	var none := UpgradeDB.roll(levels, 3, rng)
	if none.size() != 1 or none[0] != UpgradeDB.FALLBACK:
		_fail("con todo al máximo no salió la mejora de consuelo")


## Revisa que cada mejora elegida cambió de verdad su valor en RunState.stat().
func _check_upgrades_applied(run_state: Node) -> void:
	var levels: Dictionary = run_state.upgrade_levels
	print("Mejoras elegidas: ", levels)
	if _panels_count < 3:
		_fail("se esperaban al menos 3 paneles (subida de golpe) y hubo %d" % _panels_count)
	if _choices != run_state.level - 1:
		_fail("se subieron %d niveles pero se eligieron %d mejoras" % [run_state.level - 1, _choices])
	if run_state.pending_level_ups != 0:
		_fail("quedaron %d subidas de nivel sin resolver" % run_state.pending_level_ups)
	for upgrade in UpgradeDB.all_upgrades():
		if not levels.has(upgrade.id):
			continue
		for mod in upgrade.modifiers:
			if is_equal_approx(run_state.stat(mod.stat, 10.0), 10.0):
				_fail("%s no cambió %s" % [upgrade.id, mod.stat])


func _check_run1(run_state: Node) -> void:
	print("Tiempo de partida: %.1f s" % run_state.run_time)
	print("Enemigos máximos en pantalla: ", _max_enemies)
	print("Bajas: ", run_state.kills, "  Nivel: ", run_state.level)
	print("Proyectiles máx. moviéndose / quieto con Ancla: ", _max_projectiles_moving, " / ", _max_projectiles_still)
	if _max_enemies == 0: _fail("no aparecieron enemigos")
	if run_state.kills == 0: _fail("no murió ningún enemigo")
	if run_state.running: _fail("la partida no terminó al morir")
	if _max_projectiles_still <= _max_projectiles_moving: _fail("el Ancla no multiplicó los disparos")
	print("Paneles de nivel: ", _panels_count, "  elecciones: ", _choices)
	if _choices == 0: _fail("no salió ningún panel de subida de nivel")
	_check_upgrades_applied(run_state)

	var save: Dictionary = Platform.load_data("meta")
	print("Guardado: ", JSON.stringify(save))
	if save.is_empty() or int(save.stats.runs) != 1:
		_fail("el guardado no registró la partida")


# --- Utilidades ------------------------------------------------------------------

func _finish() -> void:
	if _phase == "done":
		return
	_phase = "done"
	if _failures.is_empty():
		print("SMOKE TEST OK")
	else:
		print("SMOKE TEST FALLÓ: ", ", ".join(_failures))
	get_tree().quit(0 if _failures.is_empty() else 1)


## Espera a que la escena actual sea `path` (y no la de id `previous_id`). Devuelve la escena.
## Se compara por id porque la escena anterior puede estar ya borrada.
func _wait_for_scene(path: String, previous_id := 0) -> Node:
	for i in 300:
		var scene := get_tree().current_scene
		if scene != null and scene.get_instance_id() != previous_id and scene.scene_file_path == path:
			await _frames(2)
			return scene
		await get_tree().process_frame
	_fail("no se llegó a la escena %s" % path)
	_finish()
	return null


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## Pulsa y suelta una acción, como una tecla real.
func _tap(action: String) -> void:
	_send_action(action, true)
	await _frames(1)
	_send_action(action, false)
	await _frames(2)


## Envía una acción como evento de entrada real (pasa por _input, como una tecla).
func _send_action(action: String, pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	Input.parse_input_event(event)


func _expect_focus(button: Control, reason: String) -> void:
	if button == null or get_viewport().gui_get_focus_owner() != button:
		_fail(reason)


func _fail(reason: String) -> void:
	if reason not in _failures:
		_failures.append(reason)


func _count_projectiles() -> int:
	var n := 0
	for child in RunState.world.get_children():
		if child is Projectile:
			n += 1
	return n
