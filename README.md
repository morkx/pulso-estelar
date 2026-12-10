# PULSO ESTELAR

**Jugar en el navegador:** https://morkx.github.io/pulso-estelar/ 

Matamarcianos (shmup) pixel art con **6 sectores procedurales** (incluida una etapa lunar en vehículo y un final dentro de una estación espacial gigante) que alternan scroll **horizontal** (estilo *Life Force*) y **vertical** (estilo *Alpha Mission* / *Terra Force*), barra de power-ups a lo Gradius y todo el énfasis puesto en que **matar se sienta bien**.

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
| 20.000 | VETERANO: +1 vida al empezar (máximo 4 al inicio) |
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
- Puntos de control con bonus, un transporte con prisionero y jefe al final.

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

## Cooperativo local (2 jugadores)

En la presentación elegí **2 JUGADORES**. Cada uno elige su facción y su nave (primero J1, después J2) y juegan juntos en la misma pantalla, como en *Life Force*.

| | Jugador 1 | Jugador 2 |
|---|---|---|
| Mover | Flechas | WASD |
| Fuego | Z / Espacio | F |
| Power | X | G |
| Salto (etapa lunar) | C | R |
| Joystick | el primero que se conecte | el segundo |

- **Vidas compartidas:** el equipo tiene un solo contador (promedio de las vidas iniciales de las dos naves + 2, máximo 6). Cada muerte descuenta del contador; si está en cero, el que muere queda fuera hasta que el equipo gane una vida extra, y entonces vuelve solo. La partida termina cuando los dos están fuera.
- **Barra de power-ups propia** (mitad izquierda J1, mitad derecha J2). Las cápsulas y los prisioneros los agarra quien llegue primero.
- Los enemigos apuntan al jugador más cercano. El puntaje es del equipo y entra al ranking como "COOPERATIVO".
- Las vidas extra van al contador del equipo.
- **Etapa lunar:** el **jugador 1 maneja el vehículo** y el **jugador 2 vuela** escoltándolo (al estilo de los clásicos de jeep y helicóptero). La nave que vuela no puede bajar al suelo: si lo toca, explota.
- Los controles táctiles son sólo para un jugador.

## Nivel final: la estación espacial (Sector 6)

Todo el sector transcurre **dentro de una estación espacial gigante**: un túnel que serpentea y se angosta, paredes sólidas, torretas y tanques en las paredes y **muros de bloques** que hay que romper a tiros para pasar.

La estación pertenece a una facción que todavía no enfrentaste y toma su estética (diseños originales):

| Facción | Estación | Paredes |
|---|---|---|
| Dominio | Fortaleza orbital | paneles grises con ventanas iluminadas |
| Colectivo | Nodo central | circuitos expuestos con nodos verdes |
| Alianza | Base estelar | paneles claros con franjas y luces azules |
| Enjambre | Nido madre | carne con venas que laten |
| Corsarios | Guarida de chatarra | chapa oxidada con franjas de peligro |
| Clanes | Ciudadela del clan | costillas de bronce |
| Legión | Colmena de hangares | franjas diagonales de hangar |
| Resistencia | Base asteroide | roca con vigas de metal |

Al final el túnel se abre en la **cámara del reactor** (el jefe). Al destruirlo, el reactor colapsa: **huida a toda velocidad** entre explosiones por los túneles, la estación explota detrás y aparece **MISIÓN CUMPLIDA**. Después empieza una vuelta nueva, más difícil.

## SUPERNOVA

Si en algún momento quedan **tres power-ups al máximo**, la nave se transforma durante 10 segundos:
crece y brilla, es invulnerable, atraviesa paredes, dispara el doble de rápido con daño triple y balas
perforantes, suma un abanico extra y su aura destruye lo que toca (incluidas las balas enemigas).
Al terminar **pierde un nivel de un power-up al azar**. Se activa al juntar el power-up que completa
el tercer máximo (no se repite en cadena). Código: `player.gd` (`start_nova`, `_nova_update`, `end_nova`).

## Carencias por facción

Cada facción tiene prohibido un tipo de power-up (se ve tachado en la barra):
Alianza y Clanes sin MISSILE, Dominio sin SPEED, Resistencia y Corsarios sin LASER,
Colectivo sin RIPPLE, Legión y Enjambre sin FORCE.

## Salto al hiperespacio

Al derrotar a cada jefe (y al escapar de la estación), la nave salta a la velocidad de la luz:
carga energía retrocediendo y vibrando, se estira y sale disparada dejando una estela, las estrellas
se vuelven líneas y todo termina en un destello blanco. En la etapa lunar el vehículo se transforma
en nave antes de saltar. Lógica en `main.gd::_hyperspace_jump`, `player.gd::_warp` y `background.gd` (`warp`).

## Ataques especiales de los jefes

Cada jefe tiene, además de sus ataques sorteados, un **ataque especial de su facción**, que anuncia
con su nombre cada 7,5 s (5,5 s en la última fase):

| Facción | Especial | Qué hace |
|---|---|---|
| Alianza | Lanza fásica | Línea de aviso que te sigue y luego un rayo de precisión |
| Dominio | Escuadra de interceptores | 6 cazas en formación + andanada lateral |
| Resistencia | Salva de misiles | 8 misiles teledirigidos |
| Clanes | Embestida del clan | Carga contra vos y explota en un anillo disruptor |
| Colectivo | Rayo de asimilación | Te atrae hacia él mientras se repara |
| Legión | Enjambre | 10 interceptores rápidos en dos alas |
| Corsarios | Andanada de chatarra | Escopetazo lento + minas que estallan en anillo |
| Enjambre | Eclosión | Huevos que se abren en criaturas + rocío de plasma |

Código: `enemy.gd` (`SPECIALS`, `_start_special`, `_update_special`) y las balas especiales
`seek` / `mine` / `hatch` en `bullet.gd`. Los jefes de sectores "mixtos" usan la lanza fásica.

## Música interactiva (estilo iMUSE)

Post-rock instrumental movido (136 BPM) tocado **en vivo** por un secuenciador, como el iMUSE de
LucasArts: el juego guarda una partitura (`scripts/music_score.gd`) y un banco de 17 instrumentos
cortos (`assets/music/inst`, WAV sin comprimir, ~2 MB: no hay que decodificar nada al tocar), no pistas grabadas.

- **Sector:** avanza por secciones (intro → bajo y hi-hat → batería y cuerdas → guitarras y melodía, que
  se repite). Los cambios caen siempre al final de un compás.
- **Jefe:** al aparecer, la música termina el compás, toca un puente (redoble, subida de ruido) y entra
  el tema del jefe. Tiene 4 capas que se activan a tempo según el daño: 6 % hi-hat, caja y guitarra en
  trémolo; 32 % guitarras sucias y bombo; 64 % melodía, platillos y doble bombo.
- **Jefe destruido:** acorde final con platillo y explosión grave, y después calma hasta el próximo sector.
- **Sin jugadores vivos:** se calla la batería y las guitarras hasta que alguien reaparece.
- **Game over:** cierre grave y silencio.

Delay, reverb y paneo los hacen los buses de Godot. Código: `scripts/music.gd` (autoload `Music`).
Regenerar los instrumentos: `python3 tools/gen_instruments.py`. Para escuchar una partida simulada:
`godot --path . --write-movie demo.avi --fixed-fps 15 res://tools/music_demo.tscn`.
Cada facción tiene su partitura, con su tonalidad, tempo y estilo de batería, guitarras y arpegio
(`FACTIONS` en `scripts/music_score.gd`). Las melodías que no están escritas a mano se generan a partir
de la armonía y la escala de la facción, siempre iguales. Muestrario de todas:
`godot --path . --write-movie medley.avi --fixed-fps 15 res://tools/music_medley.tscn`.
`tools/gen_music.py` contiene los sintetizadores que usa `gen_instruments.py`.

### Partituras en MIDI (editables)

La música de cada facción es un archivo MIDI estándar en `assets/music/midi/<facción>.mid` (~21 KB).
Se puede abrir y editar en **MuseScore, LMMS, Rosegarden** o cualquier editor MIDI; el juego toca lo que
haya en el archivo con su banco de instrumentos (`scripts/midi.gd` lo lee). Convenciones:

- **Secciones** con marcadores: `intro`, `a`, `b`, `c` (sector), `fill` (puente al jefe), `boss`,
  `stinger` (jefe destruido), `after`, `fall` (game over). Si el editor pierde los marcadores se usa la
  estructura por defecto: 8, 8, 16, 8, 1, 8, 1, 4 y 2 compases. El tempo sale del archivo.
- **Pistas** con nombre `canal:instrumento:capa` (por ejemplo `gtrL:crunch:5`, `lead:lead:3`).
  Instrumentos: `pluck`, `harm`, `pad`, `drone`, `bass`, `crunch`, `crunch_sus`, `lead`, `riser`,
  `swell`, `boom`. Capas: 0 siempre; 1, 2 y 3 entran con el daño al jefe; 5 es el ritmo (se calla
  mientras no hay jugadores vivos). Si una pista no tiene nombre, el instrumento se deduce del canal MIDI.
- **Batería** en el canal 10 con notas General MIDI (36 bombo, 38 caja, 42 y 46 hi-hat, 49 platillo,
  41–50 toms), en pistas `drums:capa`.

Para regenerar los MIDI desde las partituras por código (`scripts/music_score.gd`; ¡sobrescribe!):
`godot --headless --path . --script res://tools/export_midi.gd [facción ...]`.

## Opciones y "Acerca de..."

Desde la pantalla de título:

- **Opciones:** volumen de música y de efectos (0 a 10, se guardan) y pantalla completa.
- **Acerca de...:** créditos, código fuente, **buzón de sugerencias** (GitHub Issues o correo) y
  **¡Cómprame una cerveza!**, con códigos QR de Mercado Pago y PayPal para escanear con el celular
  (`assets/ui/qr_*.png`, los mismos enlaces de brew-libre).

### Estación final: túneles estrechos y bifurcados

Los túneles de la estación son más angostos (~118 px de alto en promedio) y en tramos (~38 % del
recorrido) una isla de muros los parte en dos pasajes de al menos 28 px. Las torretas pueden ir montadas
sobre la isla, y un muro de bloques cierra solo uno de los dos caminos. Las bifurcaciones se cierran en la
cámara del reactor y durante la huida final. Ver `background.gd` (`island`, `lateral_limits`).

### Huida de la estación

Al destruir el reactor hay que escapar durante **22 segundos** (cuenta regresiva en pantalla): el túnel
se derrumba y se angosta, todo acelera de 1,6× a 2,7×, llueven escombros desde adelante, salen chorros de
fuego de las paredes y siguen apareciendo torretas. Al salir: **"¡Felicitaciones! ¡Destruiste <estación>!"**
y luego **"Ahora todo es más complicado"** con el nuevo nivel de dificultad (la siguiente vuelta).

### Powerdowns

Algunos enemigos destruidos (4 %, un poco más en cada vuelta) sueltan una **cápsula violeta con un "−"**:
si la tocás perdés un nivel de un power-up al azar. No la atrae el imán y es más chica: hay que esquivarla.
Durante la SUPERNOVA no tiene efecto.

### Enemigos y paredes

Los enemigos pilotean: cerca de una pared se desvían y, si su trayectoria los empuja, se deslizan a lo
largo de ella. Solo chocan y explotan si el túnel se cierra más que su tamaño.
