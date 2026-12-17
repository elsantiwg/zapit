extends SceneTree
## Herramienta de desarrollo (no forma parte del juego): genera los PNG de art/
## a partir de cuadrículas de texto. Cada letra es un color de PALETTE; "." es transparente.
## Ejecutar desde la carpeta del proyecto:
##   & C:\Godot\Godot_v4.8-stable_win64_console.exe --headless --script res://tools/generate_sprites.gd
## Después hay que reimportar (abrir el editor o usar --import).

const PALETTE := {
	"K": "1e1626", # contorno
	# Farolero (jugador)
	"C": "e8c170", # capa ámbar
	"c": "a87a3c", # sombra de la capa
	"H": "2a1d2e", # sombra dentro de la capucha
	"E": "9ff0ff", # ojos que brillan
	"b": "6b3f2a", # cinturón
	"G": "ffd86b", # hebilla
	"k": "3a3446", # hierro del farol
	"Y": "ffcf4a", # llama encendida
	"y": "ff8a3d", # llama baja
	"B": "8a5a3a", # botas
	# Mordisco (enemigo)
	"R": "b8453a", # cuerpo carmesí
	"r": "7e2a2a", # sombra del cuerpo
	"h": "e8746a", # brillo
	"W": "f5e6c8", # ojo y dientes
	"P": "1e1626", # pupila
	"M": "3a0f1a", # boca
	# Alma (orbe de experiencia)
	"d": "2f7f9a", # borde del alma
	"s": "6fd3e8", # alma
	"S": "e0fbff", # núcleo del alma
	# Carnero de Hierro (élite)
	"I": "6b7388", # hierro
	"i": "454a5c", # hierro en sombra
	"L": "9aa3b8", # placas y remaches
	"O": "d9a93a", # cuerno
	"o": "8a6a1a", # cuerno en sombra
	"e": "ff4b3a", # ojo rojo
	# Cofre y moneda
	"N": "b07a3a", # madera clara
	"n": "7a4f26", # madera
	"u": "c8962a", # oro en sombra
	# Esqueleto aliado (Linterna de Almas)
	"T": "ece6d2", # hueso
	"t": "a89f86", # hueso en sombra
	"F": "3fd0e8", # fuego de alma en los ojos
	# Carcelero Hueco (jefe)
	"A": "4a3a5e", # túnica
	"a": "2e2440", # túnica en sombra
	"V": "8a6bbf", # pliegues claros
	"X": "b06bff", # brillo de las almas presas (ojos y jaula)
	"Z": "f0dcff", # núcleo del brillo
}

# --- Farolero: 16x16, el cuerpo (filas 0-13) y las piernas (filas 14-15) van por separado.
const PLAYER_BODY := [
	"................",
	"......KKKK......",
	".....KCCCCK.....",
	"....KCCCCCCK....",
	"...KCCHHHHCCK...",
	"...KCHHEHEHCK...",
	"...KCcHHHHcCK...",
	"...KcCCCCCCcKK..",
	"...KcCCCCCCCCCK.",
	"...KcbbGbbbcKKk.",
	"...KcCCCCCCcKkYk",
	"...KcCCCCCCcKkYk",
	"...KccCCCCccK.k.",
	"....KKKKKKKK....",
]
const LEGS_STILL := [
	".....KBK.KBK....",
	".....KKK.KKK....",
]
const LEGS_OPEN := [
	"....KBK...KBK...",
	"....KKK...KKK...",
]
const LEGS_CLOSED := [
	"......KBKKBK....",
	"......KKKKKK....",
]

# --- Mordisco: 16x16.
const BITER := [
	"................",
	"................",
	"......KKKK......",
	"....KKhRRRKK....",
	"...KhRRRRRRRK...",
	"..KhRRWWWWRRRK..",
	"..KRRWWPPWWRRK..",
	"..KRRWWPPWWRRK..",
	"..KRRRWWWWRRRK..",
	"..KRRRRRRRRRRK..",
	"..KRMWMWMWMWRK..",
	"..KRMMMMMMMMrK..",
	"..KrRWMWMWMRrK..",
	"..KrrRRRRRRrrK..",
	"...KrrrrrrrrK...",
	"....KKKKKKKK....",
]

# --- Carnero de Hierro: 24x24, mira a la derecha. Cuerpo (filas 0-21) y patas (22-23).
const RAM_BODY := [
	"........................",
	"........................",
	"........................",
	"........................",
	"........................",
	"........................",
	"........................",
	"........................",
	"........................",
	"........................",
	"........................",
	"...............KKKKK....",
	"..............KiiiiiK...",
	"....KKKKKKKKKKOOOiiIIK..",
	"...KLLLLLLLLKOooOKIIIIK.",
	"..KLIIIIIIIIKOoKoOKIIeIK",
	"..KLIIiIIIIIKOoooOKIIIIK",
	"..KLIIIILIIIKKOOOKiIIIK.",
	"..KiIIIIIIIIIIKKKiiiiK..",
	"..KiiIIIIIIIIIIiiK......",
	"..KiiiiiiiiiiiiiiK......",
	"...KKKKKKKKKKKKKK.......",
]
const RAM_LEGS_A := [
	"....KiK.KiK..KiK.KiK....",
	"....KKK.KKK..KKK.KKK....",
]
const RAM_LEGS_B := [
	"...KiK..KiK.KiK...KiK...",
	"...KKK..KKK.KKK...KKK...",
]

# --- Cofre: 12x10, cerrado y abierto.
const CHEST_CLOSED := [
	"............",
	"..KKKKKKKK..",
	".KNNNNNNNNK.",
	".KnnnnnnnnK.",
	"KKKKKGGKKKKK",
	"KNNNNGGNNNNK",
	"KnnnnKKnnnnK",
	"KnnnnnnnnnnK",
	"KnnnnnnnnnnK",
	"KKKKKKKKKKKK",
]
const CHEST_OPEN := [
	"..KKKKKKKK..",
	".KnnnnnnnnK.",
	".KKKKKKKKKK.",
	"KYYGYYGYYYYK",
	"KNNNNNNNNNNK",
	"KnnnnnnnnnnK",
	"KnnnnnnnnnnK",
	"KnnnnnnnnnnK",
	"KnnnnnnnnnnK",
	"KKKKKKKKKKKK",
]

# --- Moneda: 6x6, de frente y de canto (gira).
const COIN_A := [
	".KKKK.",
	"KGGGuK",
	"KGuGuK",
	"KGuGuK",
	"KuuuuK",
	".KKKK.",
]
const COIN_B := [
	"..KK..",
	".KGuK.",
	".KGuK.",
	".KGuK.",
	".KuuK.",
	"..KK..",
]

# --- Alma: 6x6, dos cuadros.
const SOUL_A := [
	"..dd..",
	".dssd.",
	"dsSSsd",
	"dsSSsd",
	".dssd.",
	"..dd..",
]
const SOUL_B := [
	"......",
	"..ss..",
	".sSSs.",
	".sSSs.",
	"..ss..",
	"......",
]


# --- Esqueleto aliado (Linterna de Almas): 16x16. Cuerpo (filas 0-12) y piernas (13-15).
const SKELETON_BODY := [
	"................",
	".....KKKKKK.....",
	"....KTTTTTTK....",
	"...KTTTTTTTTK...",
	"...KTKFKKFKTK...",
	"...KTKFKKFKTK...",
	"...KtTTKKTTtK...",
	"....KtTTTTtK....",
	".....KTKTKTK....",
	"..KK..KTTK..KK..",
	".KTtKKTtTTKKtTK.",
	"..KK.KTTtTK.KK..",
	"......KtTK......",
]
const SKELETON_LEGS_A := [
	".....KTKKTK.....",
	"....KTK..KTK....",
	"....KK....KK....",
]
const SKELETON_LEGS_B := [
	"......KTTK......",
	"......KTTK......",
	"......KKKK......",
]
# --- Carcelero Hueco (jefe): 32x32. Se dibuja la mitad izquierda (16 columnas)
# y _mirror() la refleja. Cuerpo (filas 0-27) y piernas (28-31, completas).
const BOSS_HALF := [
	"................",
	"...........KKKKK",
	".........KKAAAAA",
	"........KAAVVVVV",
	".......KAAVVAAAA",
	".......KAVAaaaaa",
	"......KAVAaKKKKK",
	"......KAVaKXXKKK",
	"......KAVaKKKKKK",
	"......KAAVaaKKKK",
	".....KKAAAVaaaaa",
	"....KIIKAAAAAAAA",
	"...KILLIKAAAKKKK",
	"...KIIIIKAAKiIiI",
	"..KIiiIKAAAKIXiX",
	"..KKKKKKAAAKiXZX",
	"..KAAK.KAAAKIXiX",
	"..KAAK.KAAAKiIiI",
	"..KAVK.KAAAAKKKK",
	"..KAAK.KAAOAAAAA",
	"..KLLK.KAAOOAAAA",
	"..KLLK.KAAAAAAAA",
	"...KK..KaAAAAAAA",
	".......KaaAAAAAA",
	".......KaaaAAAAA",
	"......KaaaaaAAAA",
	"......KaaaaaaaAA",
	"......KKKKKKKKKK",
]
const BOSS_LEGS_A := [
	"..........KiiK......KiiK........",
	"..........KiiK......KiiK........",
	".........KIIIK......KIIIK.......",
	".........KKKKK......KKKKK.......",
]
const BOSS_LEGS_B := [
	"...........KiiK....KiiK.........",
	"..........KiiK......KiiK........",
	"..........KIIIK....KIIIK........",
	"..........KKKKK....KKKKK........",
]


func _init() -> void:
	# Farolero: idle 0-1, caminar 2-5.
	var player_frames: Array = [
		_player_frame(0, LEGS_STILL, "Y"),
		_player_frame(1, LEGS_STILL, "y"),
		_player_frame(0, LEGS_OPEN, "Y"),
		_player_frame(1, LEGS_STILL, "Y"),
		_player_frame(0, LEGS_CLOSED, "y"),
		_player_frame(1, LEGS_STILL, "y"),
	]
	_save_strip(player_frames, "res://art/player.png")
	# Mordisco: estirado y aplastado.
	_save_strip([BITER, _squash(BITER, 9)], "res://art/enemy.png")
	_save_strip([SOUL_A, SOUL_B], "res://art/xp_orb.png")
	# Carnero de Hierro: caminar 0-1, agacharse antes de embestir 2.
	var ram_a: Array = RAM_BODY.duplicate()
	ram_a.append_array(RAM_LEGS_A)
	var ram_b: Array = RAM_BODY.duplicate()
	ram_b.append_array(RAM_LEGS_B)
	_save_strip([ram_a, ram_b, _squash(ram_a, 19)], "res://art/elite.png")
	_save_strip([CHEST_CLOSED, CHEST_OPEN], "res://art/chest.png")
	_save_strip([COIN_A, COIN_B], "res://art/coin.png")
	# Esqueleto: caminar 0-1, levantarse del suelo 2 (medio enterrado).
	var skel_a: Array = SKELETON_BODY.duplicate()
	skel_a.append_array(SKELETON_LEGS_A)
	var skel_b: Array = SKELETON_BODY.duplicate()
	skel_b.append_array(SKELETON_LEGS_B)
	var skel_rise: Array = []
	for i in 7:
		skel_rise.append("................")
	for i in 9:
		skel_rise.append(skel_a[i])
	_save_strip([skel_a, skel_b, skel_rise], "res://art/skeleton.png")
	# Carcelero Hueco: caminar 0-1, agacharse antes de atacar 2.
	var boss_body := _mirror(BOSS_HALF)
	var boss_a: Array = boss_body.duplicate()
	boss_a.append_array(BOSS_LEGS_A)
	var boss_b: Array = boss_body.duplicate()
	boss_b.append_array(BOSS_LEGS_B)
	_save_strip([boss_a, boss_b, _squash(_squash(boss_a, 24), 24)], "res://art/boss.png")
	print("Sprites generados en res://art/")
	quit()


## Arma un cuadro del Farolero: baja el cuerpo `bob` píxeles, pone las piernas
## y cambia el color de la llama.
func _player_frame(bob: int, legs: Array, flame: String) -> Array:
	var rows: Array = []
	for i in bob:
		rows.append("................")
	for i in PLAYER_BODY.size() - bob:
		rows.append((PLAYER_BODY[i] as String).replace("Y", flame))
	rows.append_array(legs)
	return rows


## Completa cada fila reflejándola: "ab" -> "abba" (sprites simétricos).
func _mirror(half: Array) -> Array:
	var rows: Array = []
	for line: String in half:
		rows.append(line + line.reverse())
	return rows


## Aplasta un cuadro: quita la fila `row` y agrega una fila vacía arriba,
## así el cuerpo baja sin que cambie la base.
func _squash(frame: Array, row: int) -> Array:
	var rows: Array = frame.duplicate()
	rows.remove_at(row)
	rows.push_front(".".repeat((frame[0] as String).length()))
	return rows


## Guarda varios cuadros del mismo tamaño en una tira horizontal.
func _save_strip(frames: Array, path: String) -> void:
	var h: int = (frames[0] as Array).size()
	var w: int = (frames[0][0] as String).length()
	var image := Image.create_empty(w * frames.size(), h, false, Image.FORMAT_RGBA8)
	for f in frames.size():
		var rows: Array = frames[f]
		assert(rows.size() == h, "%s cuadro %d: %d filas, se esperaban %d" % [path, f, rows.size(), h])
		for y in h:
			var line: String = rows[y]
			assert(line.length() == w, "%s cuadro %d fila %d: %d columnas, se esperaban %d" % [path, f, y, line.length(), w])
			for x in w:
				var ch := line[x]
				if ch == ".":
					continue
				assert(PALETTE.has(ch), "Color desconocido '%s' en %s" % [ch, path])
				image.set_pixel(f * w + x, y, Color(PALETTE[ch]))
	var err := image.save_png(path)
	assert(err == OK, "No se pudo guardar %s" % path)
