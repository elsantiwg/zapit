class_name UpgradeData
extends Resource
## Mejora de partida que se elige al subir de nivel. Se edita desde el Inspector (.tres).
## Se pierde al terminar la partida: nunca toca MetaState.
## No tiene lógica: RunState aplica sus `modifiers` y el jugador añade `weapon_script`.

enum Category { AUTO_WEAPON, ACTIVE_WEAPON, PLAYER, NEW_WEAPON, FALLBACK }

const CATEGORY_NAMES := ["Arma automática", "Arma activa", "Jugador", "Arma nueva", "Consuelo"]
const CATEGORY_COLORS := [
	Color("d9e0ea"), Color("ffcf5a"), Color("5fcf6b"), Color("ff8a3d"), Color("c8c8c8"),
]

@export var id: StringName
@export var display_name: String
@export_multiline var description: String
@export var category: Category = Category.PLAYER
@export_range(1, 5) var max_level := 5
## Qué tan seguido aparece en el sorteo (1 = normal, 2 = el doble).
@export_range(0.0, 10.0, 0.1) var weight := 1.0
## Se aplican todos una vez por cada nivel.
@export var modifiers: Array[StatModifier] = []
## Para armas nuevas: script que se añade como hijo del jugador al elegirla por primera vez.
@export var weapon_script: GDScript
## Vida que cura al elegirla.
@export var heal := 0


## Las mejoras de consuelo (Pan Duro) salen solo cuando no queda nada más y no tienen nivel.
func is_fallback() -> bool:
	return category == Category.FALLBACK


func category_name() -> String:
	return CATEGORY_NAMES[category]


func category_color() -> Color:
	return CATEGORY_COLORS[category]
