class_name Player
extends CharacterBody2D
## Jugador: se mueve y recibe daño. Las armas son nodos hijos independientes.
## speed y max_hp son valores base: el valor final con mejoras sale de RunState.stat().

@export var speed := 110.0
@export var max_hp := 100
@export var radius := 6.0
@export var invulnerability_time := 0.5

var hp: int
var move_input := Vector2.ZERO
var dead := false

var _invulnerable_left := 0.0
var _sprite: AnimatedSprite2D


func _ready() -> void:
	hp = max_hp
	add_to_group("player")
	# El Farolero: cuadros 0-1 quieto, 2-5 caminando (ver tools/generate_sprites.gd).
	_sprite = SpriteStrip.make_sprite("res://art/player.png", Vector2i(16, 16), {
		"idle": [[0, 1], 3.0],
		"walk": [[2, 3, 4, 5], 10.0],
	})
	# Subido 3 px para que los pies queden sobre la parte baja del círculo de choque.
	_sprite.offset = Vector2(0, -3)
	add_child(_sprite)
	EventBus.upgrade_chosen.connect(_on_upgrade_chosen)
	EventBus.upgrades_rerolled.connect(_on_upgrades_rerolled)
	# Arma activa elegida en el Campamento (el nodo del .tscn se sustituye).
	_equip_active_weapon(MetaState.get_active_weapon_id())
	# Un objeto puede cambiarla durante la partida (p. ej. el Arcabuz del Verdugo).
	EventBus.item_added.connect(func(_item: ItemData) -> void: refresh_active_weapon())
	EventBus.item_removed.connect(func(_item: ItemData) -> void: refresh_active_weapon())


func get_active_weapon() -> ActiveWeapon:
	return get_node("ActiveWeapon")


## Pone el arma activa que toca ahora (la elegida, o la que imponga un objeto).
## Run la llama al empezar la partida; después, cada vez que se añade o quita un objeto.
func refresh_active_weapon() -> void:
	var id := RunState.active_weapon_id()
	if get_active_weapon().weapon_id != id:
		_equip_active_weapon(id)


func _equip_active_weapon(id: StringName) -> void:
	var old := get_node_or_null("ActiveWeapon")
	if old:
		remove_child(old)
		old.queue_free()
	add_child(ActiveWeaponDB.create(id))


func _physics_process(delta: float) -> void:
	if dead:
		return
	move_input = GameInput.get_move_vector()
	velocity = move_input * RunState.stat(&"player_speed", speed)
	move_and_slide()

	if _invulnerable_left > 0.0:
		_invulnerable_left -= delta


func take_damage(amount: int) -> void:
	if dead or _invulnerable_left > 0.0:
		return
	hp = maxi(hp - amount, 0)
	_invulnerable_left = invulnerability_time
	EventBus.player_damaged.emit(amount)
	if hp == 0:
		_die()


func get_max_hp() -> int:
	return roundi(RunState.stat(&"player_max_hp", max_hp))


## Curación normal: los objetos pueden impedirla (RunState.can_heal, p. ej. Corazón de Gólem).
func heal(amount: int) -> void:
	if dead or not RunState.can_heal(self):
		return
	hp = mini(hp + amount, get_max_hp())


## Recupera toda la vida sin pasar por can_heal (la usa el propio Corazón de Gólem).
func restore_full_hp() -> void:
	if dead:
		return
	hp = get_max_hp()


func _on_upgrade_chosen(upgrade: UpgradeData, _new_level: int) -> void:
	if upgrade.heal > 0:
		heal(upgrade.heal)
	# Armas nuevas (p. ej. Farol Ardiente): se añaden la primera vez que se eligen.
	if upgrade.weapon_script and not _has_weapon(upgrade.weapon_script):
		_add_weapon(upgrade.weapon_script)


## Las mejoras se volvieron a repartir (Dado del Necio): cada arma nueva está solo si
## su mejora tiene nivel; la vida se recorta al nuevo máximo (no cura).
func _on_upgrades_rerolled(_old: Dictionary, new_levels: Dictionary) -> void:
	for upgrade in UpgradeDB.all_upgrades():
		if upgrade.weapon_script == null:
			continue
		var wanted := int(new_levels.get(upgrade.id, 0)) > 0
		if wanted and not _has_weapon(upgrade.weapon_script):
			_add_weapon(upgrade.weapon_script)
		elif not wanted:
			for child in get_children():
				if child.get_script() == upgrade.weapon_script:
					remove_child(child)
					child.queue_free()
	hp = mini(hp, get_max_hp())


func _add_weapon(script: GDScript) -> void:
	var weapon: Node = script.new()
	add_child(weapon)
	move_child(weapon, 0)  # primero en el árbol = se dibuja debajo del sprite


func _has_weapon(script: GDScript) -> bool:
	return get_children().any(func(c: Node) -> bool: return c.get_script() == script)


func _die() -> void:
	dead = true
	EventBus.player_died.emit()


func _draw() -> void:
	# Indicador de hacia dónde apunta el arma activa (por fuera del sprite).
	var aim := GameInput.get_aim_direction(self)
	draw_line(aim * (radius + 5), aim * (radius + 9), Color("f5e6c8"), 2.0)


func _process(_delta: float) -> void:
	queue_redraw()
	_update_sprite()


func _update_sprite() -> void:
	_sprite.play("walk" if move_input != Vector2.ZERO and not dead else "idle")
	if move_input.x != 0.0:
		_sprite.flip_h = move_input.x < 0.0
	# Parpadea mientras es invulnerable.
	_sprite.visible = not (_invulnerable_left > 0.0 and int(_invulnerable_left * 20) % 2 == 0)
