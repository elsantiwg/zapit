# Mazmorra Survivors (prototipo)

## Cómo abrirlo
1. Descarga **Godot 4.7** (versión estándar, no .NET) desde godotengine.org.
2. Abre Godot → **Import** → selecciona el archivo `project.godot` de esta carpeta.
3. Pulsa **F5** para jugar.

## Controles
| Acción | Teclado y ratón | Mando |
|---|---|---|
| Moverse | WASD / flechas | Stick izquierdo |
| Apuntar arma activa | Ratón | Stick derecho |
| Disparar arma activa | Clic izquierdo (mantener) | Gatillo derecho |
| Reintentar al morir | R | — |
| (Prueba) Activar/quitar Ancla del Torreón | F1 | — |

## Qué hay en este paso
- Arena cerrada de 3×3 pantallas con pilares.
- Arma automática que dispara al enemigo más cercano.
- Arma activa con 5 balas que se recargan solas (clic izquierdo).
- Enemigos que aparecen fuera de la cámara y se vuelven más fuertes con el tiempo.
- Orbes de experiencia y niveles (sin panel de mejoras todavía).
- Primer objeto raro: **Ancla del Torreón** (F1 para probarlo).
- Guardado local en JSON al terminar la partida.

## Estructura
```
autoload/   Sistemas globales (EventBus, RunState, MetaState, Platform, GameInput, ItemDB)
platform/   Backends de plataforma (LocalBackend; luego Steam, etc.)
items/      ItemData, ItemEffect, efectos y datos .tres de cada objeto
player/     Jugador
weapons/    Arma automática, arma activa, proyectil
enemies/    Enemigo, orbe de experiencia, spawner
run/        Escena de partida y arena
ui/         HUD
tests/      Prueba rápida automática
```
