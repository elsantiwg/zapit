class_name ItemData
extends Resource
## Datos de un objeto raro. Se edita desde el Inspector de Godot (.tres).
## La lógica vive en `effect_script`, no aquí.

enum Rarity { COMMON, UNCOMMON, RARE, LEGENDARY }

const RARITY_NAMES := ["Común", "Poco común", "Raro", "Legendario"]
const RARITY_COLORS := [
	Color("c8c8c8"), Color("5fcf6b"), Color("4f8fe8"), Color("e8a33a"),
]

@export var id: StringName
@export var display_name: String
@export var rarity: Rarity = Rarity.COMMON
@export_multiline var description: String
## Script que hereda de ItemEffect y define qué regla cambia el objeto.
@export var effect_script: GDScript


func create_effect() -> ItemEffect:
	var effect: ItemEffect = effect_script.new()
	effect.data = self
	return effect


func rarity_name() -> String:
	return RARITY_NAMES[rarity]


func rarity_color() -> Color:
	return RARITY_COLORS[rarity]
