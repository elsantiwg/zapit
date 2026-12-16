extends Node
## Prueba rápida sin ventana. Ejecutar desde la carpeta del proyecto:
##   godot --headless --fixed-fps 60 res://tests/smoke_test.tscn
##
## Recorrido (todo con eventos de entrada reales: ui_down, ui_accept, pause, R…):
## 1. Menú principal: foco inicial, Opciones > pantalla completa (se guarda en "settings").
## 2. Jugar. Partida 1 (~40 s): dispara, menú de pausa, subida de nivel de golpe
##    (3 paneles; Esc no debe abrir la pausa encima), Ancla, Farol, muerte.
## 3. Pantalla final: foco en Reintentar, Esc no abre la pausa, R reintenta.
## 4. Partida 2: élite del minuto 5 (embestida, flecha), cofre + subida de nivel a la vez,
##    Oro, portal que caduca, élite del minuto 10, "Dejarlo", extracción y resumen.
## 5. Partida 3: recibe Oro y un objeto; pausa > Volver al menú > Sí -> reglas de abandono.
##
## Usa un perfil de guardado aparte (Platform.use_test_profile): no toca el guardado real.

## Cuadros que espera con el panel abierto antes de elegir (más que INPUT_DELAY).
const PANEL_WAIT_FRAMES := 30
## Límite total de cuadros: si algo se atasca, falla en vez de colgarse.
const MAX_TOTAL_FRAMES := 15000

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
	_check_chest_roll()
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
	_expect_focus(end.retry_button, "fin: el foco no está en Reintentar")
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

	# Pantalla de fin de la extracción: Reintentar con Enter -> partida 3.
	end = get_tree().get_first_node_in_group("end_screen")
	if end == null or not end.is_shown:
		_fail("extracción: no se mostró la pantalla de fin")
		_finish()
		return
	_expect_focus(end.retry_button, "extracción: el foco no está en Reintentar")
	old_scene_id = get_tree().current_scene.get_instance_id()
	await _tap("ui_accept")
	await _wait_for_scene(Game.RUN_SCENE, old_scene_id)
	await _frames(10)

	# Partida 3: objetos nuevos; luego Oro e item encontrados y abandonar desde la pausa.
	await _test_new_items()
	var gold_before := MetaState.get_gold()
	var storage_before := MetaState.get_storage().duplicate()
	RunState.add_gold(100)
	if not RunState.has_item(&"ancla"):
		RunState.add_item(&"ancla", true)
	pause = get_tree().get_first_node_in_group("pause_menu")
	await _tap("pause")
	await _tap("ui_down")
	await _tap("ui_down")
	await _tap("ui_accept")  # Volver al menú
	if not pause.is_confirming:
		_fail("abandonar: Volver al menú no pidió confirmación")
	_expect_focus(pause.confirm_no_button, "abandonar: la confirmación no empieza en No")
	var unsecured := RunState.gold_unsecured  # en pausa: ya no cambia
	await _tap("ui_down")
	await _tap("ui_accept")  # Sí, abandonar
	await _wait_for_scene(Game.MENU_SCENE)
	await _frames(2)

	var gold_after := MetaState.get_gold()
	var saved: Dictionary = Platform.load_data("meta")
	print("Abandono: Oro %d -> %d (sin asegurar %d) · Almacén %s · partidas %d" % [
		gold_before, gold_after, unsecured, MetaState.get_storage(), int(saved.stats.runs)])
	if gold_after != gold_before + int(unsecured * 0.5):
		_fail("abandonar: se esperaba +%d de Oro y hubo %+d" % [int(unsecured * 0.5), gold_after - gold_before])
	if MetaState.get_storage() != storage_before:
		_fail("abandonar: un objeto encontrado llegó al Almacén")
	if int(saved.stats.runs) != 3:
		_fail("abandonar: el guardado no registró la partida abandonada")
	if RunState.running or get_tree().paused:
		_fail("abandonar: el menú quedó en pausa o con la partida en curso")
	_finish()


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
	RunState.run_time += ExtractionPortal.DURATION + 1.0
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
	var weapon: ActiveWeapon = player.get_node("ActiveWeapon")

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

	# Arcabuz del Verdugo: 3 balas, mucho daño, atraviesa todo; +1 bala al matar un élite.
	var normal_max := weapon.get_max_ammo()
	RunState.add_item(&"arcabuz_verdugo")
	await _frames(2)
	print("Arcabuz: munición %d/%d · daño %d · perforación %d" % [weapon.ammo, weapon.get_max_ammo(),
		roundi(RunState.stat(&"active_damage", weapon.damage)), roundi(RunState.stat(&"active_pierce", weapon.pierce))])
	if weapon.get_max_ammo() >= normal_max or weapon.ammo > weapon.get_max_ammo():
		_fail("arcabuz: no cambió la munición a 3 balas")
	if RunState.stat(&"active_damage", weapon.damage) < 80.0 or RunState.stat(&"active_pierce", weapon.pierce) < 99.0:
		_fail("arcabuz: no subió el daño o la perforación")
	weapon.ammo = 0
	var spawner: EliteSpawner = get_tree().current_scene.find_children("*", "EliteSpawner", true, false).front()
	var elite := spawner.spawn_near_player()
	await _frames(2)
	elite.take_damage(999999)
	await _frames(3)
	if weapon.ammo != 1:
		_fail("arcabuz: matar un élite no dio 1 bala (%d)" % weapon.ammo)
	RunState.remove_item(&"arcabuz_verdugo")
	await _frames(2)
	if weapon.get_max_ammo() != normal_max:
		_fail("arcabuz: al quitarlo el arma no volvió a la normal")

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
