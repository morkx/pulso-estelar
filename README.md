# PULSO ESTELAR

**Jugar en el navegador:** https://morkx.github.io/pulso-estelar/ (se publica solo con cada push a `main`)

Matamarcianos (shmup) pixel art con **5 sectores procedurales** (incluida una etapa lunar en vehículo) que alternan scroll **horizontal** (estilo *Life Force*) y **vertical** (estilo *Alpha Mission* / *Terra Force*), barra de power-ups a lo Gradius y todo el énfasis puesto en que **matar se sienta bien**.

Motor: **Godot 4.3 o superior** (libre, licencia MIT). Todo en GDScript.

## Cómo abrirlo

1. Instalá Godot 4 (versión estándar, no hace falta la .NET): desde godotengine.org, Flathub (`flatpak install flathub org.godotengine.Godot`) o el gestor de paquetes de tu distro.
2. Abrí Godot → **Importar** → elegí `project.godot` de esta carpeta.
3. La primera vez Godot importa sprites y sonidos (unos segundos).
4. **F5** para jugar.

> Los assets ya vienen generados. Si querés regenerarlos o modificarlos desde código:
> `python3 tools/gen_assets.py` (requiere `numpy` y `pillow`).

## Controles

| Acción | Teclado | Joystick |
|---|---|---|
| Mover | Flechas / WASD | Stick izq. / cruceta |
| Disparar (mantener) | Z / J / Espacio | A |
| Activar power-up · (en el menú) generar otras 3 naves | X / K / Shift | B / X |
| Pausa | Enter / Esc / P | Start |

## Cómo se juega

- El juego es un **homenaje a la ciencia ficción televisiva clásica** con naves originales de **8 facciones** (Alianza, Dominio, Resistencia, Clanes, Colectivo, Legión, Corsarios y Enjambre), cada una con estilo y comportamiento propios. Ver `DISEÑO.md`.
- **Al empezar elegís tu facción** (8 opciones, cada una con **ventajas y carencias**: por ejemplo, el Dominio pega fuerte pero es lento; el Enjambre perfora pero no puede usar escudos). Después elegís **una de 3 naves** de esa facción, ligera o pesada, con piel procedural y 2 power-ups de regalo (los Corsarios y el Colectivo traen 3). **X** genera otras 3 naves; **Esc** vuelve a la elección de facción. Tu facción nunca aparece como enemiga.
- Los **escuadrones** marcados sueltan una **cápsula** si los matás enteros. Los enemigos grandes siempre sueltan una.
- Cada cápsula avanza el cursor de la barra: `SPEED → MISSILE → RIPPLE → LASER → FORCE`. Apretá **power** para activar la casilla iluminada. **Cada power-up sube hasta nivel 4** (los puntitos debajo de cada casilla).
- Los **options** no están en la barra: en cada sector aparecen 1 o 2 **transportes que llevan un option prisionero** en una jaula de energía. Destruí el transporte y el option liberado se suma a tu formación (máx. 3). Si se escapa, lo perdés.
- Matar seguido arma una **CHAIN**: sube el multiplicador y el tono de las explosiones.
- Al matar un jefe (o al reaparecer), todas las balas enemigas se convierten en **gemas** que vuelan hacia vos.

## Generación procedural

Cada partida usa una **semilla** (se muestra al empezar cada sector). De ella salen:
- el **nombre** del sector, el **paisaje** (paredes, fortaleza, asteroides, lava),
- las **oleadas** (el "director" elige formaciones según una intensidad que sube con el avance),
- el **aspecto** de cada tipo de enemigo y del jefe, y los **ataques** que usa el jefe.

Para repetir siempre la misma partida, poné un número en `FIXED_SEED` al principio de `scripts/main.gd`.

| Sector | Scroll | Paisaje |
|---|---|---|
| 1 | horizontal | carne: paredes que laten (colisión) |
| 2 | vertical | fortaleza: placas, bloques, luces y huecos al vacío; torretas de tierra |
| 3 | horizontal | espacio: nebulosas y asteroides que giran |
| 4 | vertical | magma: ríos de lava animados, brasas, paredes de roca incandescentes (colisión) |

Después del sector 4 vuelve al 1 con otra semilla y más dificultad.

## Estructura

```
project.godot          configuración (320×240, escalado entero, filtro "nearest")
main.tscn              escena raíz (todo lo demás se arma por código)
scripts/
  main.gd              niveles, oleadas, colisiones, puntaje, combos, secuencia del jefe
  level_gen.gd         generador de niveles: temas, nombres, oleadas ("director"), ataques del jefe
  sprite_gen.gd        generador de naves por piezas: jugador, options, enemigos, transportes y jefes
  player.gd            nave, armas, options, escudo
  enemy.gd             tipos de enemigo, patrones de movimiento, jefe con 3 fases
  bullet.gd            proyectiles (disparo, ripple, láser perforante, misil teledirigido)
  pickup.gd            cápsulas (con imán) y gemas
  explosion.gd         explosiones procedurales en capas
  score_popup.gd       puntajes flotantes
  background.gd        paisaje procedural: carne, fortaleza, asteroides, magma (paredes con colisión)
  hud.gd               puntaje, vidas, cadena, barra de jefe, barra de power-ups
  juice.gd  (autoload) temblor, hitstop, cámara lenta, destellos, vibración
  sfx.gd    (autoload) pool de audio, variantes, variación de tono, bus con reverb+compresor
  game_input.gd (autoload) mapeo de controles
shaders/flash.gdshader destello blanco al recibir daño
assets/sprites/        PNG pixel art (paleta Sweetie-16)
assets/sfx/            WAV estéreo sintetizados
tools/gen_assets.py    generador de sprites y sonidos
DISEÑO.md              documento de diseño completo + hoja de ruta
```

## Reemplazar assets

Cada sprite y sonido se carga por nombre. Para cambiar el arte, dibujá encima del PNG en **Pixelorama** o **LibreSprite** manteniendo el nombre y (idealmente) el tamaño. Lo mismo con los sonidos: reemplazá el `.wav` con lo que hagas en **jsfxr** o **Audacity**.


## Ranking y desbloqueos

- Al terminar la partida, si tu puntaje entra en el **top 10**, ingresás tus iniciales al estilo arcade (arriba/abajo cambia la letra, izquierda/derecha mueve, disparo confirma).
- En la pantalla de facciones, **X** muestra el ranking.
- Superar ciertos récords **desbloquea beneficios permanentes** que se aplican al iniciar las partidas siguientes:

| Récord | Beneficio |
|---|---|
| 20.000 | VETERANO: +1 vida al empezar |
| 50.000 | AS: +1 golpe de escudo |
| 100.000 | LEYENDA: +1 power-up de regalo |
| 200.000 | IMÁN: las cápsulas se atraen desde más lejos |
| 400.000 | ÉLITE: la cadena de combo arranca en x2 |

El ranking se guarda en `user://pulso_estelar.save` (en Linux: `~/.local/share/godot/app_userdata/Pulso Estelar/`; en la versión web, en el navegador). Para reiniciarlo, borrá ese archivo.

## Versión para navegador (HTML5)

Godot exporta el juego tal cual a HTML5, sin reescribir nada. El proyecto ya trae el preset "Web" configurado **sin hilos**, así funciona en itch.io y en cualquier hosting estático sin cabeceras especiales.

1. En Godot: **Editor → Administrar plantillas de exportación → Descargar e instalar** (una sola vez).
2. **Proyecto → Exportar → Web → Exportar proyecto**, o desde la terminal: `sh tools/exportar_web.sh`.
3. Probalo localmente: `cd export/web && python3 -m http.server 8000` y abrí `http://localhost:8000`.
4. Para publicarlo en itch.io: comprimí el contenido de `export/web/` en un .zip y subilo como juego HTML (tamaño de ventana sugerido: 960×720).

El audio está forzado al modo "Stream" para que la reverb y el compresor de las explosiones también funcionen en el navegador.

### Publicación automática (GitHub Pages)

`.github/workflows/web.yml` exporta el juego con Godot 4.3 y lo publica en GitHub Pages en cada push a `main`.
Para activarlo (una sola vez): **Settings → Pages → Build and deployment → Source: GitHub Actions**.

## Etapa lunar (Sector 3)

Homenaje a las patrullas lunares de los arcades: manejás un **vehículo de seis ruedas** sobre terreno procedural.

- **Izquierda/derecha** frenan y aceleran. **Arriba** o **C** saltan. **Disparo** tira a la vez hacia adelante (alcance corto) y hacia arriba.
- Saltá los **cráteres** (caer es morir, salvo que el escudo te rescate) y las **rocas**; las chicas se rompen de un tiro y las grandes aguantan más.
- Las **naves bombarderas** sueltan bombas que **abren cráteres nuevos** delante tuyo; los **tanques** avanzan por el suelo disparando.
- Puntos de control **A–E** con bonus, un transporte con prisionero y jefe al final.

## Pantalla de presentación

Logo en pixel art con letras de 5×7 dibujadas a mano que caen con rebote y ondulan, naves de las 8 facciones cruzando el fondo, menú JUGAR / RANKING y modo demostración que alterna con el ranking.

## Prueba automática

`godot --headless --path . -- --smoke` recorre presentación, selección y los 5 sectores con su jefe, con la nave invulnerable y disparando sola. El workflow de GitHub la corre en cada push y no publica si aparece un error de script.

## Controles táctiles (celular / tablet)

Se activan solos al tocar la pantalla (también en la versión web) y se ocultan si usás teclado o joystick físico.

- **Joystick flotante:** tocá en cualquier lugar de la mitad izquierda y arrastrá. Es analógico; en los menús, cada inclinación cuenta como una pulsación.
- **FUEGO** (mantener) · **POWER** (activa el power-up marcado; en los menús, X) · **SALTO** (etapa lunar).
- **AUTO:** disparo automático, encendido por defecto.
- Arriba a la derecha: **pausa** y **pantalla completa**.
- En pantallas táctiles el juego escala para llenar la pantalla. Jugalo con el celular **horizontal**.
