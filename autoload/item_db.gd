extends Node
## Catálogo de objetos raros. Para añadir uno nuevo:
## 1. Crea su script de efecto en res://items/effects/ (hereda de ItemEffect).
## 2. Crea su .tres en res://items/data/ (clic derecho > Nuevo recurso > ItemData).
## 3. Añádelo a esta lista.

var _items: Array[ItemData] = [
	preload("res://items/data/ancla.tres"),
]

var _by_id: Dictionary = {}


func _ready() -> void:
	for item in _items:
		_by_id[item.id] = item


func get_item(id: StringName) -> ItemData:
	return _by_id.get(id)


func all_items() -> Array[ItemData]:
	return _items


## Oro que da un objeto repetido (se convierte en vez de acumularse).
func duplicate_gold_value(id: StringName) -> int:
	var item := get_item(id)
	if item == null:
		return 0
	return [10, 25, 60, 150][item.rarity]
