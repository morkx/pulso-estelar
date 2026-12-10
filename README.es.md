# PULSO ESTELAR

*[Read in English](README.md)*

Matamarcianos en pixel art y homenaje a **Life Force**, **Alpha Mission** y **Terra Force** (y a las series de
ciencia ficción). Todo se genera por código: naves, enemigos, niveles, sonidos y música. No hay arte ni audio externos.
Está en español e inglés, se juega con teclado, joystick o pantalla táctil, y tiene cooperativo local para 2 jugadores.

**Jugalo en el navegador:** https://morkx.github.io/pulso-estelar/

## El juego

- **8 facciones** para elegir, cada una con sus naves, sus ventajas y un tipo de power-up prohibido.
  Después elegís una de 3 naves generadas al azar, que vienen con 2 power-ups de regalo.
- **6 sectores procedurales por vuelta**, alternando scroll horizontal y vertical: cavernas orgánicas, placas de
  fortaleza, una etapa lunar al estilo Moon Patrol (un vehículo que salta y dispara hacia arriba y adelante), espacio
  profundo, magma y una **estación espacial final** con túneles estrechos que se bifurcan y una huida contra reloj.
  Cada vuelta es más difícil.
- **Barra de power-ups al estilo Gradius** (SPEED, MISSILE, RIPPLE, LASER, FORCE), con 4 niveles cada uno. Las
  cápsulas mueven el cursor. Los OPTION se rescatan de transportes enemigos, al estilo Terra Force.
  - **Las cápsulas violetas con "−"** (powerdowns) quitan un nivel: hay que esquivarlas.
  - Con **tres power-ups al máximo**, la nave se vuelve **SUPERNOVA** durante 10 segundos y después pierde un nivel al azar.
- **Jefes por facción**, cada uno con su ataque especial, y salto al hiperespacio al terminar cada sector.
- **Música interactiva** al estilo del iMUSE de LucasArts. Cada facción tiene su partitura, guardada como archivo
  MIDI estándar y tocada en vivo por un banco de instrumentos chico. Cambia de sección en puntos musicales, y el tema
  del jefe suma capas a medida que le bajás la vida.
- **Cooperativo local** con vidas compartidas. En la etapa lunar un jugador maneja y el otro vuela, al estilo Silkworm.
- Ranking con beneficios desbloqueables, guardado en el equipo.

### Controles

| | Jugador 1 | Jugador 2 |
|---|---|---|
| Mover | Flechas | WASD |
| Disparar | Z / Espacio | F |
| Activar power-up | X | G |
| Saltar (etapa lunar) | C o Arriba | R o W |
| Pausa | Enter / Esc / P | |

También funciona con joysticks (uno por jugador). En pantallas táctiles aparecen un stick y botones en pantalla.

## Correrlo desde el código

1. Instalá **Godot 4.3** (versión estándar, no hace falta .NET).
2. Abrí `project.godot` y apretá F5.

El juego **no usa recursos binarios hechos a mano**: todo lo que hay en `assets/` lo generan los scripts de `tools/`
y está incluido en el repositorio, así que no hace falta Python para jugar ni para editar el juego.

**Prueba automática** (recorre todos los sectores, los jefes, los especiales, la SUPERNOVA y el salto, sin ventana):

```sh
godot --headless --path . -- --smoke      # tiene que terminar con "SMOKE OK"
```

## Mapa del código

| Ruta | Qué hace |
|---|---|
| `scripts/main.gd` | Controlador del juego: estados, niveles, apariciones, colisiones, puntaje, cooperativo, menús. |
| `scripts/player.gd` | Nave del jugador, power-ups, SUPERNOVA, vehículo lunar, salto al hiperespacio. |
| `scripts/enemy.gd` | Tipos de enemigos y patrones de vuelo, esquive de paredes, jefes y sus ataques especiales. |
| `scripts/level_gen.gd` | Generador de sectores (temas, "director" de oleadas, eventos). |
| `scripts/sprite_gen.gd` | Naves y sprites procedurales, datos de facciones (ventajas y carencias), modelos del jugador. |
| `scripts/background.gd` | Fondos con scroll y paredes sólidas (incluidos los túneles bifurcados de la estación). |
| `scripts/lunar.gd` | Terreno, cráteres y puntos de control de la etapa lunar. |
| `scripts/hud.gd` | Todo lo que se dibuja: HUD, título, menús, opciones, "Acerca de". |
| `scripts/music.gd`, `music_score.gd`, `midi.gd` | Motor de música interactiva, partituras procedurales y lector/escritor de MIDI. |
| `scripts/sfx.gd`, `juice.gd` | Efectos de sonido y sensación de juego (hitstop, temblor, destellos, vibración). |
| `scripts/lang.gd` | Español/inglés: el código está en español y el texto se traduce al dibujarse. |
| `scripts/save_data.gd` | Ranking, desbloqueos y opciones (`user://pulso_estelar.save`). |

Hay más notas de diseño en [DISEÑO.md](DISEÑO.md).

## Regenerar los recursos

Hace falta Python 3 con `numpy`, `scipy` y `pillow`, y además `ffmpeg` para el banco de instrumentos.

```sh
python3 tools/gen_assets.py          # sprites y efectos de sonido -> assets/sprites, assets/sfx
python3 tools/gen_instruments.py     # instrumentos de la música -> assets/music/inst (WAV)
godot --headless --path . --script res://tools/export_midi.gd   # partituras -> assets/music/midi/*.mid (¡sobrescribe!)
```

**Editar la música:** abrí `assets/music/midi/<facción>.mid` en MuseScore, LMMS, Rosegarden o similar.
- **Secciones:** van marcadas con marcadores MIDI (`intro`, `a`, `b`, `c`, `fill`, `boss`, `stinger`, `after`, `fall`).
- **Pistas:** se llaman `canal:instrumento:capa`. Las capas 1 a 3 entran con el daño al jefe y la 5 se calla
  mientras no hay jugadores vivos.
- **Batería:** usa General MIDI en el canal 10.

Las convenciones completas están al principio de `scripts/midi.gd`.

## Traducir

Cada texto nuevo en pantalla se traduce en `scripts/lang.gd`. Hay tres tipos:
- **Textos fijos:** se traducen tal cual.
- **Plantillas:** textos con números, como `"SECTOR DESPEJADO  +%d"`.
- **Frases:** partes de nombres compuestos (sectores, estaciones, flotas).

## Publicación

- **GitHub Pages:** cada push a `main` ejecuta `.github/workflows/web.yml`. Exporta la versión web (preset `Web`,
  sin hilos, así que no necesita SharedArrayBuffer), corre la prueba automática y publica en GitHub Pages.
- **Zip descargable:** la misma ejecución deja la versión web como artefacto `pulso-estelar-web`, listo para itch.io.
- **itch.io (opcional):** si están configurados el secreto `BUTLER_API_KEY` y la variable `ITCH_GAME`
  (por ejemplo `usuario/pulso-estelar`), también la sube a itch.io con butler en el canal `html5`.

## Licencia

Copyright © 2026 Sebastián Valenzuela.

Pulso Estelar es software libre: podés usarlo, estudiarlo, modificarlo y redistribuirlo bajo los términos de la
[Licencia Pública General de GNU, versión 3](LICENSE) o (a tu elección) cualquier versión posterior. Las versiones
modificadas que distribuyas deben mantener la misma licencia y publicar su código fuente. El motor Godot se distribuye
bajo la licencia MIT.

## Créditos y apoyo

Idea, diseño y criterio: **Sebastián Valenzuela**. Código escrito con asistencia de IA (Claude, de Anthropic).
Hecho con [Godot](https://godotengine.org), software libre.

Sugerencias y errores: [GitHub Issues](https://github.com/morkx/pulso-estelar/issues) o *Acerca de → Buzón de
sugerencias* en el juego. Si te gustó, invitame una cerveza:
[Mercado Pago](https://link.mercadopago.com.uy/svalenztech) (Uruguay) ·
[PayPal](https://www.paypal.com/donate/?business=S3NTS4TC4Z8MQ&no_recurring=0&currency_code=USD).
