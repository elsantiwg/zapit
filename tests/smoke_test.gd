extends Node
## Prueba rápida sin ventana. Ejecutar desde la carpeta del proyecto:
##   godot --headless --fixed-fps 60 res://tests/smoke_test.tscn
##
## Recorrido (todo con eventos de entrada reales: ui_down, ui_accept, pause, R…):
## 0. Sin escena: sorteos de nivel y de cofre, migración del guardado v1 -> v2.
## 1. Menú principal: foco inicial, Opciones > pantalla completa (se guarda en "settings").
##    Jugar -> Campamento vacío -> Entrar a la mazmorra.
## 2. Partida 1 (~40 s): dispara, menú de pausa, subida de nivel de golpe
##    (3 paneles; Esc no debe abrir la pausa encima), Ancla, Farol, muerte.
## 3. Pantalla final: foco en Al campamento, Esc no abre la pausa, R reintenta.
## 4. Partida 2: élite del minuto 5 (embestida, flecha), cofre + subida de nivel a la vez,
##    Oro, portal que caduca, élite del minuto 10, "Dejarlo", extracción y resumen.
## 5. Campamento: comprar mejoras (Oro, no repetir, sin Oro no), Mochila (2 y 3 ranuras),
##    Frasco de Aceite; todo sobrevive a releer el guardado. Entrar a la mazmorra.
## 6. Partida 3: Mochila [Ancla] activa; Gólem, Arcabuz (sustituye el arma), Portal estable,
##    Frasco, Cambiar opciones, Espejo, Linterna, Reloj; morir con el Bolsillo secreto.
## 7. Partida 4: pausa > Abandonar > Sí -> reglas de abandono -> Campamento; F6.
## 8. Partida 5: Dado del Necio (F8, sorteos, aviso) y el jefe: aviso, aparición a las
##    14:00, barra, flecha, horda, ataques, Linterna al 25 %, fase 2, cofre y victoria.
## 9. Partida 6: llegar al 15:00 con el jefe vivo -> "fled" y se conserva lo encontrado.
##
## Usa un perfil de guardado aparte (Platform.use_test_profile): no toca el guardado real.

## Cuadros que espera con el panel abierto antes de elegir (más que INPUT_DELAY).
const PANEL_WAIT_FRAMES := 30
## Límite total de cuadros: si algo se atasca, falla en vez de colgarse.
const MAX_TOTAL_FRAMES := 30000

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
## true mientras una prueba maneja el panel de nivel a mano (p. ej. Cambiar opciones).
var _manual_panel := false
## Mensajes grandes del HUD (EventBus.hud_message) recibidos.
var _hud_messages: Array[String] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Platform.use_test_profile()
	MetaState.load_game()
	Settings.load_settings()
	EventBus.hud_message.connect(func(text: String, _seconds: float) -> void: _hud_messages.append(text))
	_check_roll()
	_check_chest_roll()
	_check_boss_roll()
	_check_redistribute()
	_check_save_migration()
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
	await _tap("ui_accept")  # Jugar -> Campamento
	var camp: Camp = await _wait_for_scene(Game.CAMP_SCENE)
	if camp == null:
		return
	await _frames(3)
	_expect_focus(camp.enter_button, "campamento: el foco no está en Entrar a la mazmorra")
	if not camp.storage_buttons.is_empty() or camp.slot_buttons.size() != 2:
		_fail("campamento: al empezar debería tener el Almacén vacío y 2 ranuras")
	await _tap("ui_accept")  # Entrar a la mazmorra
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
	# Segundo 40: morir. Se repite unos cuadros porque, si un enemigo acaba de
	# golpear, el jugador está en su breve invulnerabilidad y el golpe no cuenta.
	if _frame >= 2400 and _frame < 2460 and not player.dead:
		player.take_damage(9999)
	if _frame == 2470:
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
	_expect_focus(end.camp_button, "fin: el foco no está en Al campamento")
	await _tap("pause")
	if pause.is_open:
		_fail("fin: Esc abrió el menú de pausa sobre la pantalla final")
	if not get_tree().paused:
		_fail("fin: el juego dejó de estar en pausa en la pantalla final")

	# R = Reintentar -> partida 2 (élites, cofres, portal y extracción).
	var old_scene_id := get_tree().current_scene.get_instance_id()
	await _tap("restart")
	await _wait_for_scene(Game.RUN_SCENE, old_scene_id)
	if get_tree().paused or not RunState.running:
		_fail("reintentar: la partida 2 no empezó bien")
	await _frames(10)
	await _test_elite_flow()

	# Pantalla de fin de la extracción: Enter (Al campamento) -> Campamento.
	end = get_tree().get_first_node_in_group("end_screen")
	if end == null or not end.is_shown:
		_fail("extracción: no se mostró la pantalla de fin")
		_finish()
		return
	_expect_focus(end.camp_button, "extracción: el foco no está en Al campamento")
	old_scene_id = get_tree().current_scene.get_instance_id()
	await _tap("ui_accept")
	if await _wait_for_scene(Game.CAMP_SCENE, old_scene_id) == null:
		_finish()
		return
	await _test_camp()

	# Partida 3: Mochila [Ancla] + Frasco. Objetos nuevos y morir con el Bolsillo secreto.
	await _frames(10)
	if not RunState.has_item(&"ancla") or &"ancla" in RunState.found_items:
		_fail("mochila: el Ancla no está activa o figura como encontrada")
	await _test_new_items()
	await _test_pocket_death()

	# R -> partida 4: Oro encontrado y abandonar desde la pausa -> Campamento.
	end = get_tree().get_first_node_in_group("end_screen")
	old_scene_id = get_tree().current_scene.get_instance_id()
	await _tap("restart")
	await _wait_for_scene(Game.RUN_SCENE, old_scene_id)
	await _frames(10)
	var gold_before := MetaState.get_gold()
	var storage_before := MetaState.get_storage().duplicate()
	RunState.add_gold(100)
	pause = get_tree().get_first_node_in_group("pause_menu")
	await _tap("pause")
	await _tap("ui_down")
	await _tap("ui_down")
	await _tap("ui_accept")  # Abandonar (al campamento)
	if not pause.is_confirming:
		_fail("abandonar: no pidió confirmación")
	_expect_focus(pause.confirm_no_button, "abandonar: la confirmación no empieza en No")
	var unsecured := RunState.gold_unsecured  # en pausa: ya no cambia
	await _tap("ui_down")
	await _tap("ui_accept")  # Sí, abandonar
	var camp: Camp = await _wait_for_scene(Game.CAMP_SCENE)
	await _frames(3)

	var gold_after := MetaState.get_gold()
	var saved: Dictionary = Platform.load_data("meta")
	print("Abandono: Oro %d -> %d (sin asegurar %d) · Almacén %s · partidas %d" % [
		gold_before, gold_after, unsecured, MetaState.get_storage(), int(saved.stats.runs)])
	if gold_after != gold_before + int(unsecured * 0.5):
		_fail("abandonar: se esperaba +%d de Oro y hubo %+d" % [int(unsecured * 0.5), gold_after - gold_before])
	if MetaState.get_storage() != storage_before:
		_fail("abandonar: el Almacén cambió sin objetos encontrados")
	if int(saved.stats.runs) != 4:
		_fail("abandonar: el guardado no registró las 4 partidas (%d)" % int(saved.stats.runs))
	if RunState.running or get_tree().paused:
		_fail("abandonar: el Campamento quedó en pausa o con la partida en curso")

	# F6 en el Campamento: +500 de Oro y todos los objetos (y se guarda).
	if camp:
		var gold_f6 := MetaState.get_gold()
		await _tap("debug_camp_fill")
		MetaState.load_game()
		if MetaState.get_gold() != gold_f6 + Camp.DEBUG_GOLD or MetaState.get_storage().size() != ItemDB.all_items().size():
			_fail("campamento: F6 no dio Oro y todos los objetos (Oro %d -> %d, %d objetos, debug %s, mensaje '%s')" % [
				gold_f6, MetaState.get_gold(), MetaState.get_storage().size(), Platform.is_debug_build(), camp.message])
	await _test_boss_runs()
	_finish()


# --- 8 y 9. Dado del Necio y jefe -----------------------------------------------------

func _test_boss_runs() -> void:
	# Partida 5.
	var old_id := get_tree().current_scene.get_instance_id()
	Game.start_run()
	if await _wait_for_scene(Game.RUN_SCENE, old_id) == null:
		return
	await _frames(10)
	await _test_dice()
	await _test_boss_victory()

	# R -> partida 6: huida a las 15:00.
	var end: EndScreen = get_tree().get_first_node_in_group("end_screen")
	if end == null or not end.is_shown:
		_fail("jefe: no se mostró la pantalla de fin tras la victoria")
		return
	old_id = get_tree().current_scene.get_instance_id()
	await _tap("restart")
	if await _wait_for_scene(Game.RUN_SCENE, old_id) == null:
		return
	await _frames(10)
	await _test_boss_fled()


## Dado del Necio: F8 lo activa; cada sorteo conserva el total de niveles, respeta los
## máximos, recalcula los valores y pone o quita el Farol Ardiente. Aviso y sorteo a los 60 s.
func _test_dice() -> void:
	var player: Player = get_tree().get_first_node_in_group("player")
	await _tap("debug_toggle_dice")
	if not RunState.has_item(&"dado_necio"):
		_fail("dado: F8 no lo activó")
		return
	var dice: ItemEffect = RunState.effects.back()
	for pair: Array in [["cuerda_tensa", 3], ["farol_ardiente", 2], ["botas_de_ratero", 1]]:
		for i in int(pair[1]):
			RunState.apply_upgrade(UpgradeDB.get_upgrade(StringName(pair[0])))
	await _frames(2)
	var total := RunState.total_upgrade_levels()
	if total != 6:
		_fail("dado: la preparación no dio 6 niveles (%d)" % total)
	var farol_seen := {true: false, false: false}
	for i in 12:
		var levels: Dictionary = dice.call("roll_now")
		await _frames(2)
		if RunState.total_upgrade_levels() != total:
			_fail("dado: el sorteo cambió el total de niveles (%d -> %d)" % [total, RunState.total_upgrade_levels()])
		for id: StringName in levels:
			if int(levels[id]) > UpgradeDB.get_upgrade(id).max_level:
				_fail("dado: %s pasó su nivel máximo" % id)
		var expected := pow(0.88, RunState.upgrade_level(&"cuerda_tensa"))
		if absf(RunState.stat(&"auto_cooldown", 1.0) - expected) > 0.0001:
			_fail("dado: los valores no se recalcularon (cadencia %.3f, se esperaba %.3f)" % [
				RunState.stat(&"auto_cooldown", 1.0), expected])
		var has_farol := RunState.upgrade_level(&"farol_ardiente") > 0
		farol_seen[has_farol] = true
		var auras := player.get_children().filter(func(c: Node) -> bool:
			return c is LanternAura and not c.is_queued_for_deletion()).size()
		if auras != (1 if has_farol else 0):
			_fail("dado: el aura del Farol no sigue a su nivel (%d auras, nivel %d)" % [
				auras, RunState.upgrade_level(&"farol_ardiente")])
		if player.hp > player.get_max_hp():
			_fail("dado: la vida quedó por encima del máximo")
	print("Dado: tras 12 sorteos, niveles %s · total %d · Farol visto con/sin %s" % [
		RunState.upgrade_levels, RunState.total_upgrade_levels(), farol_seen])
	# Aviso en los últimos 3 s y sorteo solo a los 60 s de reloj de partida.
	var rolls: int = dice.get("rolls_done")
	_hud_messages.clear()
	RunState.run_time += 57.5
	if not await _wait_until(func() -> bool:
			return _hud_messages.any(func(m: String) -> bool: return "va a rodar" in m), 60):
		_fail("dado: no avisó antes del sorteo")
	if int(dice.get("rolls_done")) != rolls:
		_fail("dado: sorteó antes de los 60 s")
	RunState.run_time += 3.0
	if not await _wait_until(func() -> bool: return int(dice.get("rolls_done")) == rolls + 1, 30):
		_fail("dado: no sorteó a los 60 s")
	if not _hud_messages.any(func(m: String) -> bool: return "Dado rueda" in m):
		_fail("dado: no mostró el resumen del sorteo")
	await _tap("debug_toggle_dice")
	if RunState.has_item(&"dado_necio"):
		_fail("dado: F8 no lo quitó")


func _test_boss_victory() -> void:
	var player: Player = get_tree().get_first_node_in_group("player")
	player.hp = 1000000  # que no muera durante la prueba
	var chest_panel: ChestPanel = get_tree().get_first_node_in_group("chest_panel")
	var hud: Hud = get_tree().current_scene.get_node("HUD")

	# Aviso unos segundos antes y aparición a las 14:00.
	_hud_messages.clear()
	RunState.run_time = BossSpawner.SPAWN_TIME - 4.0
	if not await _wait_until(func() -> bool:
			return _hud_messages.any(func(m: String) -> bool: return "despierta" in m), 60):
		_fail("jefe: no hubo aviso antes de aparecer")
	if get_tree().get_node_count_in_group("boss") > 0:
		_fail("jefe: apareció antes de las 14:00")
	RunState.run_time = BossSpawner.SPAWN_TIME - 0.5
	var boss: BossEnemy = await _wait_for_node("boss", 120)
	if boss == null:
		_fail("jefe: no apareció a las 14:00")
		return
	await _frames(3)
	print("Jefe: vida %d · a %d px del jugador" % [boss.max_hp, boss.global_position.distance_to(player.global_position)])
	if boss.max_hp != EnemySpawner.normal_hp_at(BossSpawner.SPAWN_TIME) * BossEnemy.HP_MULTIPLIER:
		_fail("jefe: vida inesperada (%d)" % boss.max_hp)
	if not hud.is_boss_bar_shown():
		_fail("jefe: no se ve la barra de vida")
	var indicators := _find_indicators()
	if indicators == null or indicators.visible_count < 1:
		_fail("jefe: no hay flecha en el borde de la pantalla")
	var view := Rect2(player.global_position - Vector2(320, 180), Vector2(640, 360))
	var offscreen := get_tree().get_nodes_in_group("enemies").filter(func(e: Node2D) -> bool:
		return not e is BossEnemy and not e.is_queued_for_deletion() and not view.has_point(e.global_position))
	if offscreen.size() > 2:
		_fail("jefe: la horda de fuera de cámara no huyó (%d)" % offscreen.size())

	# Los dos ataques, con sus avisos en el mundo.
	var seen := {"shot": false, "zone": false}
	if not await _wait_until(func() -> bool:
			for h in get_tree().get_nodes_in_group("boss_hazards"):
				if h is BossProjectile: seen.shot = true
				if h is SlamZone: seen.zone = true
			return boss.fans_fired >= 1 and boss.slams_done >= 1, 900):
		_fail("jefe: no hizo abanico y golpe en 15 s (abanicos %d, golpes %d)" % [boss.fans_fired, boss.slams_done])
	if not seen.shot or not seen.zone:
		_fail("jefe: no aparecieron proyectiles o zonas del golpe (%s)" % seen)

	# Los proyectiles del jefe se rompen en los muros aunque lleves el Espejo.
	RunState.add_item(&"espejo_agrietado")
	var shot := BossProjectile.spawn(Vector2(40, 540), Vector2.LEFT, 120.0, 15)
	var shot_id := shot.get_instance_id()
	if not await _wait_until(func() -> bool: return not is_instance_id_valid(shot_id), 60):
		_fail("jefe: su proyectil no se rompió contra el muro (¿rebotó con el Espejo?)")
	RunState.remove_item(&"espejo_agrietado")

	# Linterna: los esqueletos le hacen el 25 % del daño.
	var hp0 := boss.hp
	boss.take_ally_damage(100)
	if hp0 - boss.hp != 25:
		_fail("jefe: el daño de aliados no se redujo al 25 %% (%d)" % (hp0 - boss.hp))

	# Fase 2 al 50 %.
	boss.take_damage(boss.hp - int(boss.max_hp * 0.5))
	if boss.phase != 2:
		_fail("jefe: no pasó a la fase 2 al 50 %% (vida %d/%d)" % [boss.hp, boss.max_hp])

	# Matarlo: Oro, cofre del jefe y la sala se vacía.
	var gold0 := RunState.gold_unsecured
	boss.take_damage(999999)
	var chest: Chest = await _wait_for_node("chests", 30)
	await _frames(2)
	if chest == null or not chest.is_boss:
		_fail("jefe: no soltó su cofre")
		return
	if RunState.gold_unsecured < gold0 + BossEnemy.GOLD_REWARD:
		_fail("jefe: no dio %d de Oro" % BossEnemy.GOLD_REWARD)
	if not RunState.boss_defeated:
		_fail("jefe: RunState no lo marcó como derrotado")
	if get_tree().get_node_count_in_group("enemies") > 0 or get_tree().get_node_count_in_group("boss_hazards") > 0:
		_fail("jefe: quedaron enemigos o ataques tras su muerte")
	await _frames(30)
	if get_tree().get_node_count_in_group("enemies") > 0:
		_fail("jefe: siguieron saliendo enemigos tras su muerte")
	# Con el jefe muerto, el 15:00 ya no es huida.
	RunState.run_time = RunState.RUN_DURATION + 5.0
	await _frames(5)
	if not RunState.running:
		_fail("jefe: la partida terminó a las 15:00 aunque el jefe estaba muerto (%s)" % RunState.last_summary.get("result"))
		return

	# Abrir el cofre -> Legendario o Raro -> al cerrar, victoria.
	player.global_position = chest.global_position
	if not await _wait_until(func() -> bool: return chest_panel.is_open, 60):
		_fail("jefe: su cofre no se abrió")
		return
	var item := chest_panel.current_item
	print("Cofre del jefe: ", item.display_name if item else "Oro")
	if item and item.rarity < ItemData.Rarity.RARE:
		_fail("jefe: el cofre dio un objeto que no es Raro ni Legendario (%s)" % item.id)
	await _frames(25)
	if not RunState.running:
		_fail("jefe: la partida terminó antes de cerrar el cofre")
	await _tap("ui_accept")
	if not await _wait_until(func() -> bool: return not RunState.running, 300):
		_fail("jefe: cerrar el cofre no dio la victoria")
		return
	await _frames(3)
	var s := RunState.last_summary
	print("Victoria: ", s)
	if s.get("result") != "victory":
		_fail("jefe: el resultado no fue 'victory' (%s)" % s.get("result"))
	if item and String(item.id) not in s.secured and String(item.id) not in s.duplicates:
		_fail("jefe: el objeto del cofre no se aseguró")


func _test_boss_fled() -> void:
	var player: Player = get_tree().get_first_node_in_group("player")
	player.hp = 1000000
	RunState.add_item(&"espejo_agrietado", true)
	RunState.add_gold(40)
	RunState.run_time = BossSpawner.SPAWN_TIME - 0.5
	if await _wait_for_node("boss", 120) == null:
		_fail("huida: el jefe no apareció")
		return
	var meta_gold := MetaState.get_gold()
	RunState.run_time = RunState.RUN_DURATION - 0.5
	if not await _wait_until(func() -> bool: return not RunState.running, 120):
		_fail("huida: la partida no terminó a las 15:00")
		return
	await _frames(3)
	var s := RunState.last_summary
	print("Huida: ", s)
	if s.get("result") != "fled":
		_fail("huida: el resultado no fue 'fled' (%s)" % s.get("result"))
	if "espejo_agrietado" not in s.secured and "espejo_agrietado" not in s.duplicates:
		_fail("huida: el objeto encontrado no se aseguró")
	if int(s.gold_lost) != 0 or int(s.gold_gained) != RunState.gold_unsecured \
			or MetaState.get_gold() != meta_gold + RunState.gold_unsecured + int(s.duplicate_gold):
		_fail("huida: el Oro no se aseguró completo")
	var end: EndScreen = get_tree().get_first_node_in_group("end_screen")
	if end == null or not end.is_shown:
		_fail("huida: no se mostró la pantalla de fin")


# --- Campamento ---------------------------------------------------------------------

## Comprar, equipar, elegir arma; todo se guarda y sobrevive a releer el disco.
func _test_camp() -> void:
	await _frames(3)
	if MetaState.get_storage().is_empty():
		_fail("campamento: la extracción no dejó nada en el Almacén")
	MetaState.add_gold(2000)
	MetaState.store_items([&"ancla", &"corazon_golem", &"arcabuz_verdugo"])
	MetaState.save_game()
	var camp := await _reenter_camp()

	# Comprar el Ojo del Cartógrafo con el teclado: descuenta 250 y se guarda.
	var gold := MetaState.get_gold()
	camp.shop_buttons[&"ojo_cartografo"].grab_focus()
	await _tap("ui_accept")
	if MetaState.get_gold() != gold - 250 or not MetaState.has_upgrade(&"ojo_cartografo"):
		_fail("tienda: comprar el Ojo no descontó 250 de Oro")
	await _frames(1)
	camp.shop_buttons[&"ojo_cartografo"].grab_focus()
	await _tap("ui_accept")
	if MetaState.get_gold() != gold - 250:
		_fail("tienda: se pudo comprar dos veces la misma mejora")
	# Sin Oro suficiente no se compra.
	var real_gold := MetaState.get_gold()
	MetaState.data.gold = 10
	camp.buy(&"portal_estable")
	if MetaState.has_upgrade(&"portal_estable") or MetaState.get_gold() != 10:
		_fail("tienda: se compró sin Oro suficiente")
	# Cerrar y abrir el juego = volver a leer el guardado del disco.
	MetaState.load_game()
	if not MetaState.has_upgrade(&"ojo_cartografo") or MetaState.get_gold() != real_gold:
		_fail("tienda: la compra no sobrevivió a releer el guardado")

	# Mochila con el teclado: equipar, desequipar y volver a equipar.
	await _frames(1)
	camp.storage_buttons[&"ancla"].grab_focus()
	await _tap("ui_accept")
	if MetaState.get_loadout() != ["ancla"]:
		_fail("mochila: pulsar el Ancla no la equipó (%s)" % [MetaState.get_loadout()])
	await _frames(1)
	camp.storage_buttons[&"ancla"].grab_focus()
	await _tap("ui_accept")
	if not MetaState.get_loadout().is_empty():
		_fail("mochila: pulsar otra vez no la sacó")
	camp.toggle_item(&"ancla")
	if MetaState.equip(&"ancla"):
		_fail("mochila: el mismo objeto se equipó dos veces")
	camp.toggle_item(&"corazon_golem")
	camp.toggle_item(&"arcabuz_verdugo")
	if MetaState.get_loadout().size() != 2 or not "llena" in camp.message:
		_fail("mochila: con 2 ranuras entró un tercer objeto")
	# Ranura de mochila: ahora caben 3.
	camp.buy(&"ranura_mochila")
	camp.toggle_item(&"arcabuz_verdugo")
	if MetaState.get_loadout().size() != 3 or camp.slot_buttons.size() != 3:
		_fail("mochila: con la Ranura no caben 3 objetos")
	camp.clear_slot(2)
	camp.clear_slot(1)
	if MetaState.get_loadout() != ["ancla"]:
		_fail("mochila: vaciar ranuras no funcionó (%s)" % [MetaState.get_loadout()])

	# El resto de mejoras y el Frasco de Aceite.
	for id: StringName in [&"bolsillo_secreto", &"portal_estable", &"segunda_arma"]:
		camp.buy(id)
		if not MetaState.has_upgrade(id):
			_fail("tienda: no se pudo comprar %s" % id)
	await _frames(1)
	if not camp.weapon_button.visible:
		_fail("campamento: no aparece la elección de arma con la Segunda arma")
	camp.weapon_button.grab_focus()
	await _tap("ui_accept")
	if MetaState.get_active_weapon_id() != ActiveWeaponDB.SECOND:
		_fail("campamento: no se pudo elegir el Frasco de Aceite")
	MetaState.load_game()
	print("Campamento: Oro %d · Mochila %s · arma %s · mejoras %s" % [
		MetaState.get_gold(), MetaState.get_loadout(), MetaState.get_active_weapon_id(), MetaState.data.upgrades.keys()])
	if MetaState.get_loadout() != ["ancla"] or MetaState.get_active_weapon_id() != ActiveWeaponDB.SECOND \
			or MetaState.data.upgrades.size() != 5:
		_fail("campamento: la Mochila, el arma o las mejoras no se guardaron")

	# Entrar a la mazmorra.
	await _frames(1)
	camp.enter_button.grab_focus()
	var old_id := camp.get_instance_id()
	await _tap("ui_accept")
	await _wait_for_scene(Game.RUN_SCENE, old_id)


func _reenter_camp() -> Camp:
	var old_id := get_tree().current_scene.get_instance_id()
	Game.go_to_camp()
	var camp: Camp = await _wait_for_scene(Game.CAMP_SCENE, old_id)
	await _frames(3)
	return camp


## Morir con el Bolsillo secreto: se salva el objeto encontrado de mayor rareza;
## la Mochila sigue intacta.
func _test_pocket_death() -> void:
	var player: Player = get_tree().get_first_node_in_group("player")
	var stored_before := MetaState.get_storage().duplicate()
	RunState.add_item(&"espejo_agrietado", true)  # poco común
	RunState.add_item(&"linterna_almas", true)    # raro
	player.hp = 1
	await _wait_until(func() -> bool:
		player.take_damage(9999)
		return player.dead, 60)
	if not await _wait_until(func() -> bool: return not RunState.running, 30):
		_fail("bolsillo: la partida no terminó al morir")
		return
	await _frames(3)
	var s := RunState.last_summary
	print("Bolsillo: salvado %s · perdido %s" % [s.rescued, s.lost])
	if s.rescued != ["linterna_almas"]:
		_fail("bolsillo: no salvó la Linterna (la de mayor rareza): %s" % [s.rescued])
	if "espejo_agrietado" not in s.lost or "linterna_almas" in s.lost:
		_fail("bolsillo: lo perdido no cuadra: %s" % [s.lost])
	if "linterna_almas" not in MetaState.get_storage():
		_fail("bolsillo: la Linterna no llegó al Almacén")
	if "espejo_agrietado" in MetaState.get_storage() and "espejo_agrietado" not in stored_before:
		_fail("bolsillo: el Espejo (perdido) llegó al Almacén")
	if "ancla" not in MetaState.get_storage() or MetaState.get_loadout() != ["ancla"]:
		_fail("mochila: se perdió al morir")
	var end: EndScreen = get_tree().get_first_node_in_group("end_screen")
	if end == null or not end.is_shown:
		_fail("bolsillo: no se mostró la pantalla de fin")


## Prueba la migración del guardado v1 -> v2 y deja el perfil de prueba vacío.
func _check_save_migration() -> void:
	Platform.save_data("meta", {
		"version": 1, "gold": 77, "storage": ["ancla", "corazon_golem", "espejo_agrietado"],
		"loadout": ["ancla", "ancla", "fantasma", "corazon_golem", "espejo_agrietado"],
		"upgrades": {}, "stats": {"runs": 5, "best_time": 30.0},
	})
	MetaState.load_game()
	var d := MetaState.data
	if int(d.version) != MetaState.SAVE_VERSION or MetaState.get_gold() != 77 or int(d.stats.runs) != 5:
		_fail("migración: no conservó versión, Oro o estadísticas")
	if MetaState.get_active_weapon_id() != ActiveWeaponDB.DEFAULT:
		_fail("migración: el arma activa no es la Ballesta")
	if MetaState.get_loadout() != ["ancla", "corazon_golem"]:
		_fail("migración: la Mochila no se arregló (%s)" % [MetaState.get_loadout()])
	Platform.use_test_profile()
	MetaState.load_game()


# --- Partida 2: élites, cofres, portal y extracción --------------------------------

func _test_elite_flow() -> void:
	var player: Player = get_tree().get_first_node_in_group("player")
	player.hp = 1000000  # que no muera durante la prueba
	var chest_panel: ChestPanel = get_tree().get_first_node_in_group("chest_panel")
	var level_panel: LevelUpPanel = get_tree().get_first_node_in_group("level_up_panel")
	var pause: PauseMenu = get_tree().get_first_node_in_group("pause_menu")

	# Élite del minuto 5 adelantando el reloj.
	RunState.run_time = 299.5
	var elite: EliteEnemy = await _wait_for_node("elites", 120)
	if elite == null:
		_fail("élite: no apareció en el minuto 5")
		return
	await _frames(2)
	var indicators: OffscreenIndicators = _find_indicators()
	if indicators == null or indicators.visible_count < 1:
		_fail("élite: no hay flecha en el borde de la pantalla")
	if not await _wait_until(func() -> bool: return elite.charges_done >= 1, 600):
		_fail("élite: no embistió en 10 s")

	# Matarlo: cofre, portal y Oro.
	var gold_before := RunState.gold_unsecured
	elite.take_damage(999999)
	var chest: Chest = await _wait_for_node("chests", 30)
	var portal: ExtractionPortal = await _wait_for_node("portal", 30)
	if chest == null or portal == null:
		_fail("élite: no soltó cofre o no se abrió el portal")
		return
	var portal_distance := portal.global_position.distance_to(player.global_position)
	if portal_distance < ExtractionPortal.MIN_DISTANCE - 1.0:
		_fail("portal: demasiado cerca del jugador (%d px)" % portal_distance)

	# Cofre y subida de nivel en el mismo cuadro: primero el cofre.
	player.global_position = chest.global_position
	RunState.add_xp(RunState.xp_to_next_level() - RunState.xp)
	if not await _wait_until(func() -> bool: return chest_panel.is_open, 30):
		_fail("cofre: no se abrió al tocarlo")
		print("  cofre válido=%s jugador=%s cofre=%s ventana=%s nivel=%s pausa=%s" % [
			is_instance_valid(chest), player.global_position,
			chest.global_position if is_instance_valid(chest) else Vector2.ZERO,
			Game.is_modal_open(), level_panel.is_open, get_tree().paused])
		return
	if level_panel.is_open:
		_fail("cofre: se abrió el panel de nivel a la vez que el cofre")
	if not Game.is_paused_for(&"chest"):
		_fail("cofre: no pausó el juego")
	var first_item := chest_panel.current_item
	if first_item and (not RunState.has_item(first_item.id) or first_item.id not in RunState.found_items):
		_fail("cofre: el objeto no se activó como encontrado")
	await _tap("pause")
	if pause.is_open:
		_fail("cofre: Esc abrió el menú de pausa encima del cofre")
	await _frames(25)
	await _tap("ui_accept")  # ¡A por ello!
	if chest_panel.is_open:
		_fail("cofre: Enter no cerró el panel")
	if not await _wait_until(func() -> bool: return level_panel.is_open, 10):
		_fail("cofre: la subida de nivel pendiente no se abrió después del cofre")
	await _wait_until(func() -> bool:
		return not level_panel.is_open and RunState.pending_level_ups == 0, 600)
	if not await _wait_until(func() -> bool: return RunState.gold_unsecured >= gold_before + 30, 120):
		_fail("oro: no se recogió el Oro del élite (%d)" % (RunState.gold_unsecured - gold_before))

	# El portal se cierra a los 30 s.
	var portal_id := portal.get_instance_id()
	RunState.run_time += portal.duration + 1.0
	if not await _wait_until(func() -> bool: return not is_instance_id_valid(portal_id), 30):
		_fail("portal: no se cerró a los 30 s")

	# Élite del minuto 10: segundo cofre (si da objeto, se prueba "Dejarlo") y extracción.
	RunState.run_time = 599.5
	elite = await _wait_for_node("elites", 120)
	if elite == null:
		_fail("élite: no apareció en el minuto 10")
		return
	elite.take_damage(999999)
	chest = await _wait_for_node("chests", 30)
	portal = await _wait_for_node("portal", 30)
	if chest == null or portal == null:
		_fail("élite 2: no soltó cofre o no se abrió el portal")
		return
	player.global_position = chest.global_position
	if not await _wait_until(func() -> bool: return chest_panel.is_open, 60):
		_fail("cofre 2: no se abrió")
		return
	var second_item := chest_panel.current_item
	await _frames(25)
	if second_item:
		var gold_b := RunState.gold_unsecured
		await _tap("ui_down")
		await _tap("ui_accept")  # Dejarlo
		if RunState.has_item(second_item.id):
			_fail("cofre: Dejarlo no quitó el objeto")
		if RunState.gold_unsecured != gold_b + ChestPanel.REJECT_GOLD:
			_fail("cofre: Dejarlo no dio %d de Oro" % ChestPanel.REJECT_GOLD)
	else:
		await _tap("ui_accept")
	await _wait_until(func() -> bool:
		return not chest_panel.is_open and not level_panel.is_open and RunState.pending_level_ups == 0, 600)

	# Extracción.
	var found := RunState.found_items.duplicate()
	var meta_gold_before := MetaState.get_gold()
	player.global_position = portal.global_position
	if not await _wait_until(func() -> bool: return not RunState.running, 120):
		_fail("portal: entrar no terminó la partida")
		return
	await _frames(3)
	var s := RunState.last_summary
	print("Extracción: ", s)
	if s.get("result") != "extracted":
		_fail("portal: el resultado no fue 'extracted'")
	for id in found:
		if String(id) not in MetaState.get_storage():
			_fail("extracción: %s no llegó al Almacén" % id)
	if MetaState.get_gold() != meta_gold_before + RunState.gold_unsecured + int(s.duplicate_gold):
		_fail("extracción: el Oro no se aseguró completo")
	if int(s.gold_gained) != RunState.gold_unsecured:
		_fail("extracción: el resumen no muestra el Oro ganado")


## Corazón de Gólem y Arcabuz del Verdugo.
func _test_new_items() -> void:
	var player: Player = get_tree().get_first_node_in_group("player")
	var weapon: ActiveWeapon = player.get_active_weapon()

	# Corazón de Gólem: no cura, pero a los 60 s recupera toda la vida.
	RunState.add_item(&"corazon_golem")
	player.hp = 40
	player.heal(30)
	if player.hp != 40:
		_fail("gólem: dejó curarse (%d)" % player.hp)
	RunState.run_time += 61.0
	if not await _wait_until(func() -> bool: return player.hp == player.get_max_hp(), 300):
		_fail("gólem: no recuperó toda la vida a los 60 s")
	RunState.remove_item(&"corazon_golem")
	player.hp = 40
	player.heal(10)
	if player.hp != 50:
		_fail("gólem: al quitarlo no se puede volver a curar")

	# Arcabuz del Verdugo: sustituye el arma elegida (aquí el Frasco) por la Ballesta
	# con 3 balas enormes que atraviesan todo; +1 bala al matar un élite.
	var chosen := weapon.weapon_id
	RunState.add_item(&"arcabuz_verdugo")
	await _frames(2)
	weapon = player.get_active_weapon()
	print("Arcabuz: arma %s · munición %d/%d · daño %d · perforación %d" % [weapon.weapon_id, weapon.ammo,
		weapon.get_max_ammo(), weapon.get_damage(), roundi(RunState.stat(&"active_pierce", float(weapon.get("pierce"))))])
	if not weapon is BallistaWeapon:
		_fail("arcabuz: no sustituyó el arma activa")
	elif weapon.get_max_ammo() != 3 or weapon.get_damage() < 80 \
			or RunState.stat(&"active_pierce", float(weapon.get("pierce"))) < 99.0:
		_fail("arcabuz: no cambió a 3 balas con mucho daño y perforación")
	weapon.ammo = 0
	var spawner: EliteSpawner = get_tree().current_scene.find_children("*", "EliteSpawner", true, false).front()
	var elite := spawner.spawn_near_player()
	await _frames(2)
	elite.take_damage(999999)
	await _frames(3)
	if weapon.ammo != 1:
		_fail("arcabuz: matar un élite no dio 1 bala (%d)" % weapon.ammo)
	# Portal estable: el portal de ese élite dura 60 s.
	var portal: ExtractionPortal = await _wait_for_node("portal", 30)
	if portal == null or portal.duration != MetaState.STABLE_PORTAL_DURATION or portal.time_left() < 55.0:
		_fail("portal estable: el portal no dura 60 s")
	elif portal:
		print("Portal estable: %.1f s" % portal.time_left())
		portal.queue_free()
	RunState.remove_item(&"arcabuz_verdugo")
	await _frames(2)
	if player.get_active_weapon().weapon_id != chosen:
		_fail("arcabuz: al quitarlo no volvió el arma elegida (%s)" % player.get_active_weapon().weapon_id)

	await _test_flask(player)
	await _test_reroll()
	await _test_mirror()
	await _test_lantern(player)
	await _test_clock()


## Reloj del Ermitaño: quieto = mundo lento (con depósito), moverse = normal.
func _test_clock() -> void:
	RunState.add_item(&"reloj_ermitano")
	var clock: ItemEffect = RunState.effects.back()
	var overlay: TimeSlowOverlay = get_tree().current_scene.find_children("*", "TimeSlowOverlay", true, false).front()
	# Quieto: en menos de 0,5 s el mundo baja a ~30 %.
	if not await _wait_until(func() -> bool: return RunState.time_scale < 0.35, 30):
		_fail("reloj: quieto, time_scale no bajó (%.2f)" % RunState.time_scale)
	var run_before := RunState.run_time
	await _frames(60)  # 1 s real
	var advanced := RunState.run_time - run_before
	print("Reloj: quieto, 1 s real = %.2f s de partida · capa %.2f · %s" % [advanced, overlay.strength, clock.hud_status()])
	if advanced > 0.4:
		_fail("reloj: el reloj de partida no se ralentizó (%.2f s)" % advanced)
	if overlay.strength < 0.9 or not overlay.is_visible_in_tree() or overlay.size.x < 100.0:
		_fail("reloj: no se ve la capa de mundo ralentizado")
	# Depósito: tras 4 s quieto vuelve al 100 % aunque sigas quieto.
	if not await _wait_until(func() -> bool: return RunState.time_scale > 0.99, 240):
		_fail("reloj: al gastar el depósito el mundo no volvió a la normalidad")
	# Moverse rellena el depósito y el mundo sigue normal; al parar, vuelve a ir lento.
	_send_action("move_right", true)
	await _frames(60)
	if RunState.time_scale < 0.99:
		_fail("reloj: moviéndote el mundo va lento")
	_send_action("move_right", false)
	if not await _wait_until(func() -> bool: return RunState.time_scale < 0.35, 40):
		_fail("reloj: moverse no recargó el depósito")
	RunState.remove_item(&"reloj_ermitano")
	await _frames(2)
	if RunState.time_scale != 1.0:
		_fail("reloj: al quitarlo time_scale no volvió a 1")


## Frasco de Aceite (elegido en el Campamento): dispara un charco y el charco quema.
func _test_flask(player: Player) -> void:
	var flask := player.get_active_weapon()
	if not flask is FlaskWeapon:
		_fail("frasco: el arma elegida en el Campamento no llegó a la partida (%s)" % flask.weapon_id)
		return
	var ammo_before := flask.ammo
	Input.action_press("fire_active")
	await _frames(2)
	Input.action_release("fire_active")
	if await _wait_for_node("fire_pools", 5) == null or flask.ammo >= ammo_before:
		_fail("frasco: disparar no lanzó un frasco")
	# Un charco encima de un enemigo le quita vida.
	var target := _spawn_test_enemy(player.global_position + Vector2(0, -70), 100000)
	await _frames(2)
	FirePool.spawn(target.global_position, target.global_position, flask.get_damage(), flask.pool_radius)
	if not await _wait_until(func() -> bool: return target.hp < target.max_hp, 60):
		_fail("frasco: el charco no quemó al enemigo")
	target.queue_free()


## Ojo del Cartógrafo: el panel ofrece cambiar las opciones una vez.
func _test_reroll() -> void:
	var panel: LevelUpPanel = get_tree().get_first_node_in_group("level_up_panel")
	_manual_panel = true
	RunState.add_xp(RunState.xp_to_next_level() - RunState.xp)
	if not await _wait_until(func() -> bool: return panel.is_open, 30):
		_fail("ojo: no se abrió el panel de nivel")
		_manual_panel = false
		return
	if not panel.reroll_button.visible or RunState.rerolls_left != 1:
		_fail("ojo: el panel no ofrece Cambiar opciones")
	await _frames(25)  # más que INPUT_DELAY
	var opened := panel.times_opened
	await _tap("reroll")
	if RunState.rerolls_left != 0 or panel.reroll_button.visible:
		_fail("ojo: la tecla 4 no gastó el cambio de opciones")
	if not panel.is_open or panel.options.is_empty() or panel.times_opened != opened:
		_fail("ojo: el panel no siguió abierto con opciones nuevas")
	await _tap("choose_1")
	_manual_panel = false
	await _wait_until(func() -> bool:
		return not panel.is_open and RunState.pending_level_ups == 0, 600)


## Espejo Agrietado: un proyectil lanzado contra la cara izquierda de un pilar.
func _test_mirror() -> void:
	var pillar: Rect2 = Arena.PILLARS[8]
	var origin := Vector2(pillar.position.x - 40.0, pillar.get_center().y)
	# Sin Espejo: muere contra el pilar (atraviesa enemigos para que solo cuente el muro).
	var p := Projectile.spawn(origin, Vector2.RIGHT, 220.0, 0, 99)
	var id := p.get_instance_id()
	await _wait_until(func() -> bool: return not is_instance_id_valid(id), 40)
	if is_instance_id_valid(id):
		_fail("espejo: sin el objeto el proyectil no murió contra el pilar")

	RunState.add_item(&"espejo_agrietado")
	p = Projectile.spawn(origin, Vector2.RIGHT, 220.0, 0, 99)
	id = p.get_instance_id()
	await _wait_until(_bounced_or_gone.bind(id), 40)
	if not is_instance_id_valid(id):
		_fail("espejo: el proyectil murió al chocar con el pilar")
	elif p.bounces != 1 or p.velocity.x >= 0.0:
		_fail("espejo: no rebotó bien (rebotes %d, velocidad %s)" % [p.bounces, p.velocity])
	else:
		print("Espejo: rebotó con velocidad %s" % p.velocity)
		p.queue_free()

	# Límites: automático muere en el 4.º choque y el arma activa en el 2.º.
	for case: Array in [[Projectile.SOURCE_AUTO, 3], [Projectile.SOURCE_ACTIVE, 1]]:
		p = Projectile.spawn(origin, Vector2.RIGHT, 220.0, 0, 99, 2.5, Color.WHITE, case[0])
		p.bounces = case[1]
		id = p.get_instance_id()
		await _wait_until(func() -> bool: return not is_instance_id_valid(id), 40)
		if is_instance_id_valid(id):
			_fail("espejo: un proyectil %s rebotó más de %d veces" % case)
			p.queue_free()
	p = Projectile.spawn(origin, Vector2.RIGHT, 380.0, 0, 99, 2.5, Color.WHITE, Projectile.SOURCE_ACTIVE)
	id = p.get_instance_id()
	await _wait_until(_bounced_or_gone.bind(id), 40)
	if not is_instance_id_valid(id):
		_fail("espejo: el arma activa no rebotó ni una vez")
	else:
		p.queue_free()
	RunState.remove_item(&"espejo_agrietado")


## Linterna de Almas: los muertos se levantan, atacan, se deshacen y tienen tope.
func _test_lantern(player: Player) -> void:
	player.hp = 1000000
	for enemy in get_tree().get_nodes_in_group("enemies"):
		enemy.queue_free()
	await _frames(2)
	RunState.add_item(&"linterna_almas")
	var victim := _spawn_test_enemy(player.global_position + Vector2(60, 0), 1)
	await _frames(2)
	victim.take_damage(999)
	var ally: SkeletonAlly = await _wait_for_node("allies", 5)
	if ally == null:
		_fail("linterna: matar un enemigo no levantó un esqueleto")
		RunState.remove_item(&"linterna_almas")
		return
	if ally.is_in_group("enemies"):
		_fail("linterna: el esqueleto está en el grupo de enemigos")
	var target := _spawn_test_enemy(ally.global_position + Vector2(25, 0), 100000)
	if not await _wait_until(func() -> bool:
			return is_instance_valid(target) and target.hp < target.max_hp, 90):
		_fail("linterna: el esqueleto no atacó al enemigo cercano")
	# No es un Enemy: al deshacerse no pasa por register_kill (ni experiencia ni levantarse).
	var ally_node: Variant = ally
	if ally_node is Enemy:
		_fail("linterna: el esqueleto es un Enemy")
	var ally_id := ally.get_instance_id()
	if not await _wait_until(func() -> bool: return not is_instance_id_valid(ally_id), 330):
		_fail("linterna: el esqueleto no se deshizo a los 5 s")
	if is_instance_valid(target):
		target.queue_free()

	# Tope: 20 muertes en el mismo cuadro -> como mucho 10 esqueletos.
	var many: Array[Enemy] = []
	for i in 20:
		many.append(_spawn_test_enemy(player.global_position + Vector2(100, 0).rotated(TAU * i / 20.0), 1))
	await _frames(2)
	for enemy in many:
		enemy.take_damage(999)
	await _frames(3)
	var allies := get_tree().get_nodes_in_group("allies").size()
	print("Linterna: esqueletos tras 20 muertes a la vez: %d" % allies)
	if allies > 10 or allies == 0:
		_fail("linterna: tope de esqueletos roto (%d)" % allies)
	RunState.remove_item(&"linterna_almas")
	for a in get_tree().get_nodes_in_group("allies"):
		a.queue_free()


func _bounced_or_gone(id: int) -> bool:
	var p := instance_from_id(id) as Projectile
	return p == null or p.bounces > 0


func _spawn_test_enemy(pos: Vector2, hp: int) -> Enemy:
	var enemy: Enemy = EnemySpawner.ENEMY_SCENE.instantiate()
	enemy.max_hp = hp
	enemy.speed = 0.0
	enemy.gold_drop_chance = 0.0
	RunState.world.add_child(enemy)
	enemy.global_position = pos
	return enemy


## Sorteo del cofre sin abrir una partida: proporciones de rareza, sin repetir activos.
func _check_chest_roll() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var all := ItemDB.all_items()
	var present := [false, false, false, false]
	for item in all:
		present[item.rarity] = true
	var total := 0.0
	for r in 4:
		if present[r]:
			total += ItemDB.CHEST_RARITY_WEIGHTS[r]
	var counts := [0, 0, 0, 0]
	var none: Array[StringName] = []
	for i in 3000:
		var id := ItemDB.roll_chest_item(none, rng)
		if id == &"":
			_fail("cofre: el sorteo no dio objeto con todos disponibles")
			return
		counts[ItemDB.get_item(id).rarity] += 1
	print("Cofre: sorteos por rareza (común, poco común, raro, legendario) ", counts)
	for r in 4:
		if present[r]:
			var expected: float = ItemDB.CHEST_RARITY_WEIGHTS[r] / total
			if absf(counts[r] / 3000.0 - expected) > 0.03:
				_fail("cofre: rareza %d sale %.2f y se esperaba %.2f" % [r, counts[r] / 3000.0, expected])
	var exclude: Array[StringName] = [all[0].id]
	for i in 500:
		if ItemDB.roll_chest_item(exclude, rng) == all[0].id:
			_fail("cofre: ofreció un objeto que ya está activo")
			break
	var every: Array[StringName] = []
	for item in all:
		every.append(item.id)
	if ItemDB.roll_chest_item(every, rng) != &"":
		_fail("cofre: con todo activo no dio Oro")


## Cofre del jefe: 25 % Legendario, si no Raro; si falta una rareza, la otra; si no, Oro.
## El cofre normal nunca da Legendarios.
func _check_boss_roll() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var none: Array[StringName] = []
	var legendary := 0
	for i in 2000:
		var item := ItemDB.get_item(ItemDB.roll_boss_item(none, rng))
		if item == null or item.rarity < ItemData.Rarity.RARE:
			_fail("cofre del jefe: dio algo que no es Raro ni Legendario")
			return
		if item.rarity == ItemData.Rarity.LEGENDARY:
			legendary += 1
	print("Cofre del jefe: Legendario %.1f %%" % (legendary / 20.0))
	if absf(legendary / 2000.0 - ItemDB.BOSS_LEGENDARY_CHANCE) > 0.03:
		_fail("cofre del jefe: Legendario sale %.2f y se esperaba %.2f" % [legendary / 2000.0, ItemDB.BOSS_LEGENDARY_CHANCE])
	var rares: Array[StringName] = []
	var all_ids: Array[StringName] = []
	for item in ItemDB.all_items():
		all_ids.append(item.id)
		if item.rarity == ItemData.Rarity.RARE:
			rares.append(item.id)
	for i in 50:
		var id := ItemDB.roll_boss_item(rares, rng)
		if id == &"" or ItemDB.get_item(id).rarity != ItemData.Rarity.LEGENDARY:
			_fail("cofre del jefe: sin Raros libres no dio el Legendario")
			break
	if ItemDB.roll_boss_item(all_ids, rng) != &"":
		_fail("cofre del jefe: con todo activo no dio Oro")
	for i in 2000:
		var id := ItemDB.roll_chest_item(none, rng)
		if ItemDB.get_item(id).rarity == ItemData.Rarity.LEGENDARY:
			_fail("cofre normal: dio un Legendario")
			break


## Dado del Necio (función pura): el total se conserva y nadie pasa su máximo.
func _check_redistribute() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var capacity := 0
	for u in UpgradeDB.all_upgrades():
		capacity += u.max_level
	for total: int in [0, 1, 6, 20, capacity, capacity + 5]:
		for attempt in 20:
			var levels := UpgradeDB.redistribute(total, rng)
			var sum := 0
			for id: StringName in levels:
				sum += int(levels[id])
				if int(levels[id]) > UpgradeDB.get_upgrade(id).max_level:
					_fail("dado: redistribute pasó el máximo de %s" % id)
			if sum != mini(total, capacity):
				_fail("dado: redistribute(%d) repartió %d niveles" % [total, sum])
				return


# --- Panel de subida de nivel ----------------------------------------------------

## Devuelve true si el panel está abierto. Revisa sus opciones y elige con una tecla real.
## Además prueba que Esc no abre la pausa encima del panel.
func _handle_level_up_panel() -> bool:
	var panel: LevelUpPanel = get_tree().get_first_node_in_group("level_up_panel")
	if panel == null or not panel.is_open:
		return false
	if _manual_panel:
		return true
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


## Espera hasta `frames` cuadros a que haya un nodo en `group` (que no se esté borrando).
func _wait_for_node(group: String, frames: int) -> Node:
	for i in frames:
		for node in get_tree().get_nodes_in_group(group):
			if not node.is_queued_for_deletion():
				return node
		await get_tree().process_frame
	return null


## Espera hasta `frames` cuadros a que `condition` sea verdadera. Devuelve si lo fue.
func _wait_until(condition: Callable, frames: int) -> bool:
	for i in frames:
		if condition.call():
			return true
		await get_tree().process_frame
	return condition.call()


func _find_indicators() -> OffscreenIndicators:
	var hud := get_tree().current_scene.get_node_or_null("HUD")
	if hud == null:
		return null
	return hud.find_children("*", "OffscreenIndicators", true, false).front() as OffscreenIndicators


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
