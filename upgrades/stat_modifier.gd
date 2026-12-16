class_name StatModifier
extends Resource
## Un cambio sobre un valor de la partida, aplicado una vez por cada nivel de la mejora.
## Valor final = (base + suma de `add`) × producto de `mult`.
## Los nombres de los valores (`stat`) están listados en RunState.stat().

@export var stat: StringName
## Se suma por nivel (p. ej. +1 de munición).
@export var add := 0.0
## Se multiplica por nivel (p. ej. 0.88 = 12 % menos tiempo entre disparos).
@export var mult := 1.0
