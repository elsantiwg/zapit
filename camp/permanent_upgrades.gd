class_name PermanentUpgrades
extends RefCounted
## Catálogo de las 5 mejoras permanentes que se compran en el Campamento.
## Solo datos (nombre, descripción, precio). Lo que hace cada una se pregunta
## a MetaState (get_loadout_slots, get_death_keep_count, ...), nunca aquí.
##
## Precios: una partida buena (extraer en el minuto 10) da ~130 de Oro, así que
## cada mejora cuesta entre 2 y 4 partidas buenas (250-450).

const LOADOUT_SLOT := &"ranura_mochila"
const SECRET_POCKET := &"bolsillo_secreto"
const CARTOGRAPHER_EYE := &"ojo_cartografo"
const STABLE_PORTAL := &"portal_estable"
const SECOND_WEAPON := &"segunda_arma"

const ALL := [
	{
		"id": CARTOGRAPHER_EYE, "name": "Ojo del Cartógrafo", "price": 250,
		"description": "Una vez por partida puedes cambiar las opciones del panel de subida de nivel.",
	},
	{
		"id": STABLE_PORTAL, "name": "Portal estable", "price": 250,
		"description": "Los portales de extracción duran 60 s en vez de 30.",
	},
	{
		"id": SECRET_POCKET, "name": "Bolsillo secreto", "price": 300,
		"description": "Al morir o abandonar conservas 1 objeto encontrado (el de mayor rareza).",
	},
	{
		"id": SECOND_WEAPON, "name": "Segunda arma inicial", "price": 350,
		"description": "Desbloquea el Frasco de Aceite: lanzas fuego a un punto y quema la zona.",
	},
	{
		"id": LOADOUT_SLOT, "name": "Ranura de mochila", "price": 450,
		"description": "Llevas 3 objetos en la Mochila en vez de 2.",
	},
]


static func get_info(id: StringName) -> Dictionary:
	for info: Dictionary in ALL:
		if info.id == id:
			return info
	return {}
