# Mazmorra Survivors — reglas para Claude

Juego indie en Godot 4.8 (GDScript): roguelite / survivors-like de mazmorras en pixel art.
Objetivo del MVP: un bucle de 15 minutos divertido con objetos raros que **cambian reglas, no números**.

## Reglas de trabajo
- **No hagas commits ni push.** Los hace Jenpol. Puedes sugerir el mensaje de commit.
- Antes de escribir un sistema nuevo, propón el diseño y espera confirmación.
- Prioriza lo que se pueda probar en 15 minutos de juego. Si algo es demasiado ambicioso, dilo y propón una versión reducida.
- Código con tipos estáticos (`var x: int`, `-> void`). Comentarios en español.
- No edites archivos `.tscn` a mano salvo cambios mínimos; si hacen falta nodos nuevos, créalos desde código o pide a Jenpol que los arme en el editor.
- Después de cambiar código, ejecuta la prueba rápida (ver abajo) y verifica que dice `SMOKE TEST OK`.

## Arquitectura (no romper)
- **Autoloads** (`autoload/`):
  - `EventBus`: solo señales globales.
  - `RunState`: datos de la partida actual + ganchos de objetos. Reglas de conservación en `end_run()`.
  - `MetaState`: Almacén, Oro, Mochila, mejoras permanentes, arma activa elegida. Guardado JSON con `version` (hoy 2) y `_migrate()`. **Es el único sitio que lee `data.upgrades`**: los sistemas preguntan con `get_loadout_slots()`, `get_death_keep_count()`, `get_level_up_rerolls()`, `get_portal_duration()`, `get_active_weapon_id()`. Catálogo de las 5 mejoras (nombre, precio) en `camp/permanent_upgrades.gd`.
  - `Platform`: única puerta a guardado, logros, pantalla completa y salir del juego. **Ningún otro script usa `FileAccess`, `OS` ni APIs de Steam.**
  - `Settings`: opciones del jugador (pantalla completa), guardadas con `Platform` bajo la clave `"settings"` (nunca en `"meta"`).
  - `GameInput`: entrada. Las armas usan `GameInput.get_aim_direction(origin)`; **nunca leas el ratón o el mando directamente.**
  - `ItemDB`: catálogo de objetos raros. Los Legendarios solo salen del cofre del jefe (`roll_boss_item`).
  - `Game`: flujo del juego. **Todos los cambios de escena pasan por `Game`** (`go_to_menu()`, `go_to_camp()`, `start_run()`, `restart_run()`, `quit_game()`); nadie más llama a `change_scene_to_file` ni `reload_current_scene`. Flujo: Menú → Campamento → partida → resumen → Campamento (Reintentar con R salta el Campamento).
- **Pausa**: `Game` es el único que cambia `get_tree().paused`. Cada sistema pide pausa con un motivo (`Game.request_pause(&"level_up" | &"pause_menu" | &"run_end")`) y solo quita el suyo. El menú de pausa (acción `pause`: Esc / Start) solo se abre si no hay otro motivo activo. Al cambiar de escena se borran todos los motivos.
- **Abandonar** (reiniciar, volver al menú o cerrar la ventana a mitad de partida) = `RunState.end_run("abandoned")`, con las reglas de muerte.
- **Reloj de partida**: `RunState.run_time` avanza con `RunState.time_scale`. Enemigos y spawner usan `time_scale`; el jugador no. **No usar `Engine.time_scale`** para mecánicas de juego.
- **Objetos raros**: `ItemData` (Resource `.tres` con datos) + script que hereda de `ItemEffect` (lógica). Las armas/enemigos preguntan a `RunState`, que recorre los efectos. Para un gancho nuevo: añádelo a `ItemEffect` con comportamiento neutro y un método en `RunState` que lo recorra. **Nunca** `if item_id == "ancla"` dentro de armas o enemigos.
- **Mejoras de nivel**: `UpgradeData` (`.tres` en `upgrades/data/`, con `StatModifier`) + catálogo `UpgradeDB`. Las armas y el jugador guardan valores base en `@export` y leen el valor final con `RunState.stat(id, base)`; **ninguna mejora modifica un arma a mano**. Las armas nuevas se añaden al jugador vía `weapon_script`. Las mejoras son de partida (nunca tocan `MetaState`).
- **Clases nuevas (`class_name`)**: tras crearlas, ejecutar `--headless --import` (o abrir el editor) para registrarlas antes de la prueba rápida.
- **Guardado**: JSON, IDs (no rutas `res://`), escritura atómica (`.tmp` → `.bak` → final), solo en puntos seguros (fin de partida, campamento). Nunca `ResourceSaver` ni `store_var` de objetos para guardar progreso.
- **Ventanas modales** (subida de nivel, cofre): solo una a la vez. `Game.is_modal_open()`; al cerrar una, `Game.modal_closed` avisa a las que esperan. El cofre va antes que la subida de nivel del mismo cuadro.
- **Recogibles** heredan de `Pickup` (imán + `_collect()`): `XpOrb`, `GoldCoin`. Lo que deba señalarse con flecha fuera de pantalla entra al grupo `tracked` con `indicator_color`.
- **Enemigos**: `Enemy` tiene métodos virtuales (`_make_sprite`, `_compute_velocity`, `_current_contact_damage`, `_drop_loot`); los élites heredan de él (`EliteEnemy`).
- **Objetos que cambian un arma**: gancho `modify_base_stat(id, base)` (cambia el valor base antes de las mejoras), nunca tocando el arma. `can_heal` para bloquear curación.
- **Qué reloj usa cada cosa**: lo del mundo (enemigos, aparición, élites, portal, Gólem, victoria) usa el reloj de partida; lo del jugador (armas, recargas, aliados, interfaz) usa tiempo real. `RunState` recalcula `time_scale` cada cuadro desde 1 con el gancho `modify_time_scale`; nadie más lo asigna.
- **Aliados** (`SkeletonAlly`, grupo `allies`) no son `Enemy`: los enemigos los ignoran y al desaparecer no pasan por `register_kill`.
- **Armas activas**: `ActiveWeapon` es la base (munición, recarga); cada arma (`BallistaWeapon`, `FlaskWeapon`) solo define `_fire()`. Catálogo `ActiveWeaponDB`. El jugador crea la suya por código (nodo `ActiveWeapon`) con `RunState.active_weapon_id()`: la elegida en el Campamento, salvo que un objeto la cambie (gancho `modify_active_weapon`, p. ej. el Arcabuz). Pide el arma con `player.get_active_weapon()`. Para apuntar a un punto: `GameInput.get_aim_point()`.
- **Atajos de depuración** (acciones `debug_*`, F1-F8): solo funcionan si `Platform.is_debug_build()` es true; en la exportación release no existen. Todo atajo nuevo va detrás de esa comprobación.
- **Exportación**: `export_presets.cfg` (Windows Desktop) excluye `tests/*`.
- Renderer: GL Compatibility (necesario para web y móvil).

## Capas de física
1 world · 2 player · 3 enemies · 4 player_projectiles · 5 pickups · 6 enemy_projectiles (proyectiles del jefe: chocan con world y player)

## Diseño acordado del MVP
- Partida de 15 min en una arena cerrada de 3×3 pantallas (1920×1080) con pilares.
- Élites en los minutos 5 y 10 → cofre con objeto raro + portal de extracción de 30 s.
- Jefe en el minuto 14: matarlo = victoria; llegar al 15:00 con él vivo = huida (`fled`, reglas de extracción).
- Armas automáticas + un arma activa apuntada con el ratón (munición limitada).
- Al morir: se pierden los objetos encontrados y el 50 % del Oro; la Mochila nunca se pierde.
- Duplicados → Oro. Mochila de 2 ranuras (máx. 3 con mejora).
- Máx. 5 mejoras permanentes: Ranura de mochila, Bolsillo secreto, Ojo del Cartógrafo, Portal estable, Segunda arma inicial.
- Primeros 6 objetos: Ancla del Torreón (hecho), Arcabuz del Verdugo, Espejo Agrietado, Corazón de Gólem, Reloj del Ermitaño, Linterna de Almas.
- Una sola moneda (Oro). Nada online.

## Comandos
- Godot 4.8 instalado en `C:\Godot\`. Para comandos usa la versión de consola:
  `C:\Godot\Godot_v4.8-stable_win64_console.exe`
  (necesita `Godot_v4.8-stable_win64.exe` en la misma carpeta; la de consola solo lo lanza).
- Ejecutar el juego: F5 en el editor.
- Prueba rápida sin ventana (PowerShell, desde la carpeta del proyecto):
  `& C:\Godot\Godot_v4.8-stable_win64_console.exe --headless --fixed-fps 60 res://tests/smoke_test.tscn`
  Recorre menú → partida → pausa → fin → abandono. Usa `Platform.use_test_profile()` (`user://saves_test/`): nunca toca el guardado real.

## Estado
- [x] Paso 1: jugador, arma automática, arma activa con ratón, enemigos, spawner por reloj de partida, arena, HUD, guardado, `ItemEffect` + Ancla.
- [x] Pixel art de jugador (Farolero), enemigo (Mordisco) y orbe; se generan con `tools/generate_sprites.gd`.
- [x] Paso 2: panel de subida de nivel (elegir 1 de 3): 10 mejoras + Pan Duro (consuelo), cola de subidas, ratón / teclas 1-2-3 / mando, gancho `on_level_up(options)`, arma nueva Farol Ardiente (aura). El Ancla se combina con Dagas Gemelas (8 × abanico).
  - Pendiente para más adelante: Polillas de Llama (proyectil orbital); curar vía gancho cuando llegue el Corazón de Gólem.
- [x] Paso 2.5: menú principal (Jugar, Opciones con pantalla completa, Salir), menú de pausa con confirmación al abandonar, pantalla de fin con Reintentar / Menú / R. Ratón, teclado y mando. Autoloads `Game` y `Settings`.
- [x] Paso 3: élites (Carnero: embiste con aviso) en 5:00 y 10:00 con flecha al borde de la pantalla → Oro + cofre (60/30/10, sin repetir activos; si no queda nada, Oro; `Dejarlo (+15 Oro)`) + portal de extracción de 30 s (reloj de partida). Monedas de Oro, HUD `A salvo` / `En riesgo`, resumen al terminar. Objetos: Corazón de Gólem y Arcabuz del Verdugo. Depuración: F2 élite al lado, F3 +1 minuto (solo en debug).
- [x] Paso 4: Espejo Agrietado (rebotes: 3 automáticas / 1 arma activa, normal por rayo), Linterna de Almas (esqueletos aliados 5 s, máx. 10, en cadena), Reloj del Ermitaño (quieto = mundo al 30 % con depósito de 4 s que se recarga moviéndose; capa azul desaturada). Depuración: F4 Espejo, F5 Reloj, F6 Linterna.
- [x] Paso 5a: Campamento (`camp/`): Almacén, Mochila (2-3 ranuras), Oro, tienda con las 5 mejoras permanentes (Ojo 250, Portal 250, Bolsillo 300, Segunda arma 350, Ranura 450; una partida buena da ~130 de Oro), elección de arma activa (Ballesta o Frasco de Aceite) y Entrar a la mazmorra. Guardado v2. F6 en el Campamento: +500 Oro y todos los objetos.
- [x] Paso 5b: jefe del minuto 14, el Carcelero Hueco (`enemies/boss_*.gd`, `slam_zone.gd`). Aviso a las 13:55, aparece a las 14:00 fuera de cámara (flecha y barra con nombre). Al aparecer, la horda de fuera de cámara huye; mientras vive sale 1 enemigo/s (máx. 40). Vida = enemigo normal × 28 (~1570). Ataques con aviso: abanico de 7 proyectiles (15 de daño) y golpe en el suelo (4 círculos, 1,2 s, 25 de daño). Fase 2 al 50 %: avisos un 30 % más cortos, abanico doble y golpe + abanico. Los esqueletos le hacen el 25 % (`Enemy.ally_damage_taken`). Al morir: +100 Oro, se vacía la sala y cae su cofre (25 % Legendario, si no Raro); al cerrar el panel, `victory`. 15:00 con el jefe vivo = `fled` (se asegura todo, sin recompensa). Primer Legendario: Dado del Necio (cada 60 s de reloj de partida reparte al azar tus niveles de mejora, Farol incluido; `RunState.set_upgrade_levels`). Depuración: F7 jefe al lado, F8 Dado.
