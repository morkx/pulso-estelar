# PULSO ESTELAR — Documento de diseño

## 1. Concepto

Un shmup arcade corto e intenso (3 sectores de ~1 minuto + jefe, que se repiten con más dificultad) donde la prioridad número uno es la **satisfacción táctil**: cada disparo, impacto y explosión tiene que dar ganas de hacer otra más.

- **Life Force (Salamander, 1986):** alternancia horizontal/vertical, escenarios orgánicos, barra de power-ups, *options* que siguen a la nave.
- **Alpha Mission (SNK, 1985) / Terra Force (Nichibutsu, 1987):** scroll vertical sobre fortalezas metálicas, blancos de tierra pegados al suelo y armamento que se acumula.

## 1b. Homenaje: ocho facciones

Homenaje a la ciencia ficción televisiva clásica con **diseños originales** (siluetas propias, no copias de naves existentes), generados por piezas.

| Facción | Naves | En el juego |
|---|---|---|
| ALIANZA DE EXPLORACIÓN ESTELAR | cuerpos elípticos, módulos de propulsión externos, cascos blancos, luz azul | escudo energético que absorbe impactos; balas cian más rápidas (precisión) |
| DOMINIO IMPERIAL | flechas angulares grises; acorazados piramidales escalonados con baterías y hangares | sus naves grandes lanzan interceptores desde los hangares |
| RESISTENCIA DE LOS MUNDOS LIBRES | alas articuladas, motores expuestos, desgaste, pintura personalizada | armamento múltiple: disparos triples |
| CLANES GUERREROS | halcones en picada: garras al frente, alas inclinadas, blindaje verde oscuro | balas disruptoras verdes, más grandes |
| COLECTIVO SINTÉTICO | poliedros modulares, circuitos expuestos, luz verde, drones | se regeneran si dejás de dañarlos (parpadeo verde) |
| LEGIÓN DE INTERCEPTORES | cabina central compacta, paneles angulares en V, propulsión doble | ataca en enjambres: escuadrones +50 % y más rápidos |
| CORSARIOS DEL VACÍO | cargueros asimétricos, chatarra, motores sobredimensionados, torretas improvisadas, parches | torretas imprecisas (dispersión) |
| ENJAMBRE BIOMECÁNICO | caparazones, tentáculos, membranas, hueso, sacos de plasma | "respiran"; plasma biológico grande y lento |

Cada vuelta sortea qué facción enfrentás en los sectores 1, 2 y 3; el sector 4 es la batalla contra **todas las flotas**.
El jugador elige su facción al empezar (ver tabla siguiente) y esa facción nunca aparece como enemiga.

### Elegir facción: ventajas y carencias

| Facción | Ventajas | Carencias |
|---|---|---|
| Alianza | escudo energético de 1 golpe que se recarga; balas rápidas y precisas | daño −20 % |
| Dominio | daño +50 %; +1 vida | −1 velocidad; cadencia −15 % |
| Resistencia | disparo cuádruple; misiles recargan 30 % más rápido | FORCE limitado a nivel 2 |
| Clanes | cadencia +25 %; daño +20 % | no usan MISSILE |
| Colectivo | escudo que se regenera cada 5 s; +1 power-up de regalo | −1 velocidad; no puede usar RIPPLE |
| Legión | +1 velocidad; hitbox menor | una vida menos |
| Corsarios | 3 power-ups de regalo; gemas y cápsulas valen el doble | disparos imprecisos |
| Enjambre | disparos perforantes | daño −20 %; no puede usar FORCE |

Además, dentro de la facción, la **nave ligera** suma +1 velocidad y la **pesada** +1 golpe de escudo.
En la barra de power-ups, lo prohibido aparece tachado en rojo y los niveles que la facción no alcanza se ven en violeta.

### Vista lateral vs. vista cenital
- **Sectores verticales:** naves vistas desde arriba (generador por piezas con simetría espejo).
- **Sectores horizontales:** naves **de perfil** (nariz a la derecha), con diseños propios de cada facción: los enemigos se espejan para mirar a la izquierda y cabecean al cambiar de rumbo. Tu nave y tus options también tienen versión de perfil (se ve en el menú).

### Unidades de superficie
- **Torretas de pared** y **tanques** que se arrastran por la superficie en los sectores con paredes (carne y magma): siguen el relieve, giran el cañón hacia tu nave y retroceden al disparar.
- **Tanques terrestres** vistos desde arriba patrullando el piso de la fortaleza.

### Paredes sólidas
- Nadie atraviesa las paredes. Las naves chicas y medianas intentan esquivarlas, pero **si las tocan, explotan** ("¡CRASH!", sin puntos, aunque cuentan para completar el escuadrón). Las naves grandes y los jefes se mantienen dentro del corredor.
- **Tu nave también explota** al chocar una pared; el escudo absorbe el golpe. Al reaparecer tenés unos segundos de gracia.
- Las balas (tuyas y enemigas) chocan contra las paredes con chispas.

## 2. Plataforma recomendada: Godot 4

| Opción | Licencia | A favor | En contra |
|---|---|---|---|
| **Godot 4** ✅ | MIT | Editor completo, 2D pixel-perfect nativo, partículas, shaders, audio con buses y efectos, exporta a Linux/Windows/Mac/Web/Android, GDScript fácil | Binario web algo pesado |
| LÖVE 2D | zlib | Liviano, Lua, gran comunidad de shmups | Sin editor; todo a mano (UI, escenas, audio FX) |
| Pyxel | MIT | Retro auténtico (16 colores, 4 canales) | Muy limitado para el "juice" moderno (shaders, reverb, partículas grandes) |
| Phaser 3 | MIT | Web nativo | JavaScript/TypeScript, sin editor oficial |
| Defold | Licencia propia (código disponible, no OSI) | Muy eficiente | No es software libre en sentido estricto |

**Por qué Godot:** escalado entero a 320×240 con un par de opciones, shaders 2D para el destello de daño, buses de audio con reverb/compresor/limitador en tiempo real (clave para que las explosiones "peguen"), vibración de joystick y exportación a todos lados. Además el mejor editor libre de pixel art, **Pixelorama**, está hecho en Godot.

### Herramientas libres complementarias

- **Pixelorama** (MIT) o **LibreSprite** (GPL): sprites y animaciones.
- **jsfxr / sfxr** (MIT/libre): efectos 8/16 bits rápidos.
- **Audacity** (GPL): capas, ecualización, recorte.
- **Furnace Tracker** (GPL): música chiptune con chips de época (YM2151, como los arcades de Konami).
- **LMMS** (GPL): música más moderna.

## 3. Especificaciones técnicas

- Resolución interna **320×240** (4:3 arcade), ventana 960×720, **escalado entero**, filtro *nearest*, transformaciones con *snap* a píxel.
- Área de juego 320×222 + barra de power-ups abajo.
- Un mismo sistema sirve para niveles horizontales y verticales: todo se calcula con dos vectores, `fwd` (hacia dónde dispara el jugador) y `side` (eje lateral). Los enemigos usan "carril" (0..1) y "profundidad" (píxeles desde el borde de entrada), así un nivel se diseña igual en cualquier orientación.

## 4. Mecánicas

### Nave
- Hitbox de 2.5 px (como los clásicos): muchas balas en pantalla pero se pueden esquivar.
- Disparo automático manteniendo el botón.
- "Alabeo" visual al moverse de costado; llama del motor que parpadea.

### Selección de nave
Al empezar se generan 3 naves (semilla de la partida), cada una de un tipo distinto:

| Tipo | Rasgo |
|---|---|
| Interceptor | VELOZ: +1 nivel de velocidad |
| Delta | ALAS ANCHAS: disparo normal cuádruple |
| Cañonera | BLINDADA: escudo de 1 golpe que se recarga |
| Ala invertida | AGRESIVA: dispara 25 % más rápido |
| Tridente | PERFORANTE: disparos +50 % de daño |

Además cada nave trae **2 power-ups de regalo** sorteados (nivel 1 o 2; nunca RIPPLE y LASER juntos). La piel (paleta, franjas, alas, patrón) y su option son procedurales.

### Barra de power-ups (estilo Gradius / Life Force)
`SPEED · MISSILE · RIPPLE · LASER · FORCE` — cada uno con **4 niveles**.

| Casilla | Nv 1 | Nv 2 | Nv 3 | Nv 4 |
|---|---|---|---|---|
| SPEED | +velocidad | +velocidad | +velocidad | +velocidad |
| MISSILE | 2 misiles teledirigidos | recarga rápida | 4 misiles | explotan en área |
| RIPPLE | abanico de 3 | abanico de 5 | anillos más grandes y rápidos | 7 vías perforantes |
| LASER | haz fino | haz grueso | doble haz | triple haz largo |
| FORCE | escudo de 3 golpes | 5 golpes | se recarga solo | cada golpe libera una onda que borra balas |

RIPPLE y LASER son excluyentes; cada uno guarda su nivel al cambiar de arma.

### Options rescatados (al estilo Terra Force)
El option no se compra en la barra. En cada sector aparecen 1 o 2 **naves transporte** (anunciadas con un cartel) que remolcan un option prisionero en una jaula de energía, escoltadas por cazas. Si destruís el transporte, el option liberado gira, se orienta y vuela a sumarse a tu formación (máximo 3; con el máximo da 5000 puntos). Si el transporte se escapa, lo perdés. Al morir perdés los options.

### Enemigos

| Tipo | Vida | Comportamiento | Tamaño de explosión |
|---|---|---|---|
| Drone (orgánico) | 1 | seno, recto, picada | chica |
| Fighter (metálico) | 3 | curva, picada; dispara apuntado | chica |
| Turret | 10 | flota o va pegada al suelo; abanico de 3 | mediana |
| Carrier | 45 | entra, se queda, anillos de balas; siempre suelta cápsula | grande |
| Jefe "Nautilo" | 700 | 3 fases: abanicos → + espiral → + anillos | secuencia especial |

Patrones de movimiento: `straight`, `sine`, `dive`, `swoop`, `hover`, `ground`.

### Puntaje
- **CHAIN:** cada muerte dentro de 1,3 s suma a la cadena. Multiplicador = 1 + cadena/5.
- Bonus de escuadrón +1000, cápsula +500, gema +50, vida extra cada 50.000.
- Bonus por sector despejado y multiplicador por vuelta.

## 5. La biblia de la satisfacción ("juice")

Esto es lo que hace que el juego se sienta bien. Todo está implementado y es ajustable.

### Al impactar
1. **Destello blanco** del enemigo (shader, ~70 ms).
2. **Sacudida** del sprite (1–2 px).
3. **Chispas** en el punto exacto del impacto.
4. **"Tink" metálico** con tono aleatorio en enemigos blindados; en el jefe el tono **baja** a medida que pierde vida (se siente que se está rompiendo).

### Al matar: la receta en capas
1. **Hitstop**: el juego se congela 18 ms (chico), 45 ms (mediano) o 90 ms (grande). Es el detalle más importante del "impacto".
2. **Explosión procedural en 6 capas:** destello blanco → onda expansiva → bolas de fuego que pasan por blanco → amarillo → naranja → rojo → violeta → chispas rápidas con estela → escombros → humo → **brasas que titilan**.
3. **Temblor de pantalla por "trauma"** (se suma y decae; la amplitud es trauma², así los golpes chicos son sutiles y los grandes violentos).
4. **Sonido en capas:** golpe sub-grave + ruido filtrado estéreo + transitorio + **chisporroteo**.
5. **Tono que sube con la cadena** (+1,4 % por muerte): matar 20 seguidos suena como una escala ascendente. Adictivo.
6. **Puntaje que hace "pop"** (aparece al 170 % y se achica en 0,12 s).
7. **Vibración** del joystick según tamaño.

### El componente ASMR
- Cada explosión tiene una **cola de chisporroteo** (micro-impulsos de 1–6 ms con paneo estéreo aleatorio, densidad que decae exponencialmente), como fuegos artificiales o leña.
- Las explosiones medianas y grandes disparan **chisporroteos extra retrasados** (120–550 ms después), sincronizados con las **brasas que titilan** en pantalla.
- Bus de audio con **reverb corta** (sensación de espacio), **compresor** (todo suena "gordo") y **limitador** (nunca satura aunque exploten 30 cosas).
- 3 variantes de explosión chica + variación de tono ±12 %: nunca suena dos veces igual.
- Las **gemas** suenan con tono ascendente en cadena (como monedas).

### Momentos especiales
- **Muerte del jefe:** cámara lenta (sonidos más graves), 12 explosiones encadenadas, todas las balas se convierten en gemas que vuelan hacia vos, explosión final gigante con destello blanco total, tres olas de chisporroteo.
- **Cambio de fase del jefe:** explosión + destello rojo.
- **Muerte del jugador:** cámara lenta, destello rojo, vibración fuerte.
- **Activar power-up:** destello cian + arpegio + cartel.

- **Salto al hiperespacio** al cerrar cada sector: carga con vibración, estiramiento de la nave, estrellas en líneas, zumbido ascendente y destello blanco.
- **Especial de facción del jefe**: siempre anunciado con su nombre y con aviso visual (línea de puntería, temblor previo a la embestida, huevos que tardan en abrirse) para que sea legible y justo.

### Legibilidad (que el caos no sea injusto)
- Las balas enemigas se dibujan **encima de todo**, en rosa/rojo con centro blanco, y **pulsan**.
- El fondo de blindaje se oscurece un 30 %.
- Los enemigos no disparan a menos de 48 px de la nave.
- Invulnerabilidad parpadeante al reaparecer.

## 6. Niveles

| Sector | Orientación | Ambiente | Inspiración |
|---|---|---|---|
| 1 · Entrañas | Horizontal | paredes de carne que laten | Life Force, nivel 1 |
| 2 · Fortaleza orbital | Vertical | blindaje metálico, torretas de tierra | Alpha Mission / Terra Force |
| 3 · Núcleo estelar | Horizontal | espacio abierto, estrellas con estela | Life Force, niveles finales |
| 4 · Forja | Vertical | ríos de lava, brasas, paredes de roca | Terra Force / Salamander, nivel del volcán |

### Generación procedural (`level_gen.gd`, `sprite_gen.gd`, `background.gd`)

Todo sale de una semilla por partida (sector *n* usa `semilla × 10 + n`):

- **Director de oleadas:** recorre la línea de tiempo (48 s + 4 s por sector) y cada 2,4–3,6 s elige una formación ponderada por la *intensidad* = avance del nivel + sector + vuelta. Formaciones: `sine`, `swoop`, `dive`, `line`, `twin` (escuadrones espejados), `turrets`, `ground` (solo verticales) y `rain` (solo con intensidad alta). Las 3 primeras oleadas siempre dan cápsula; después, 40 %. Cada 13–18 s aparece un Carrier. En sectores avanzados los drones también disparan.
- **Naves dibujadas por algoritmo (por piezas):** diseños originales con estética de ciencia ficción televisiva clásica. Se arman sobre media grilla con fuselaje, alas (en flecha, delta, invertidas), góndolas de motor, cabina, cañones y franjas; se espejan, se sombrean (luz cenital + bordes en sombra) y se contornean. Tipos: interceptor, delta, cañonera, ala invertida, tridente, estación, crucero, transporte y acorazado. Cada sector tiene su paleta, que contrasta con el fondo.
- **Jefes:** acorazados procedurales de 60×52 con reactor central, torretas, góndolas y alas. Cada jefe saca ataques de un mazo barajado (`fan`, `spiral`, `ring`, `stream`, `curtain`, `cross`): 1 en fase 1, 2 en fase 2, 3 más rápidos en fase 3.
- **Paisaje:** paredes con FastNoiseLite (fBm) y **colisión** (te empujan con chispas; los disparos rebotan en chispas); fortaleza por celdas de 16 px con ruido de valor; asteroides poligonales; lava con ruido animado.
- El nombre del sector combina una palabra temática con un nombre alienígena hecho de sílabas.

## 7. Hoja de ruta

### Fase 1 — Prototipo (este proyecto) ✅
Movimiento, armas, power-ups, 4 enemigos, jefe, 3 niveles, todo el juice, sonido sintetizado.

### Fase 2 — Arte y sonido definitivos
- [ ] Redibujar sprites con animación (2–4 frames): drones que palpitan, alas que se mueven.
- [ ] Sprite de explosión dibujado a mano para combinarlo con la procedural.
- [ ] Fuente bitmap pixel (ej. *Press Start 2P*, licencia OFL).
- [ ] Música por sector (Furnace) + tema de jefe.
- [ ] Grabar/mezclar los sonidos en Audacity sobre la base sintetizada.

### Fase 3 — Profundidad
- [x] Colisión con las paredes procedurales.
- [ ] Paredes que **crecen** y se cierran, como en Life Force.
- [ ] Más enemigos: los que salen de las paredes, los que vienen por atrás, minijefes.
- [ ] Un jefe distinto por sector, con puntos débiles.
- [ ] Transiciones horizontal ↔ vertical dentro de un mismo sector.
- [ ] Ítems de Alpha Mission: armadura que se acumula y se gasta.
- [ ] Modo 2 jugadores (Life Force era cooperativo).

### Fase 4 — Pulido y publicación
- [ ] Menú, opciones (volumen, filtro CRT, intensidad de temblor para accesibilidad), tabla de récords.
- [ ] Shader CRT opcional (scanlines + leve curvatura).
- [ ] Exportar a Linux / Windows / Web; publicar en itch.io.

## 8. Ajustes rápidos ("perillas" de satisfacción)

| Qué | Dónde |
|---|---|
| Duración del hitstop | `main.gd` → `on_enemy_killed` |
| Intensidad del temblor | `juice.gd` → `max_shake`, y valores de `Juice.shake()` |
| Cuánto sube el tono por cadena | `main.gd` → `pitch_up` |
| Cantidad de partículas | `explosion.gd` → `setup()` |
| Volumen del chisporroteo | `main.gd` → llamadas `play_delayed("crackle", ...)` |
| Reverb / compresión | `sfx.gd` → `_setup_bus()` |
| Cadencia de disparo | `player.gd` → `_fire()` (`fire_cd`) |
| Dificultad / ritmo de oleadas | `level_gen.gd` → `generate()` y `_emit()`; `enemy.gd` → `KINDS` |
| Grosor de las paredes | `background.gd` → `wall_base`, `wall_amp` |
| Semilla fija | `main.gd` → `FIXED_SEED` |
