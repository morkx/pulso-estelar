extends Node
## Idioma del juego (autoload "Lang"). El juego está escrito en español y la traducción se aplica al dibujar:
## todo el texto pasa por Lang.t() en hud.gd, score_popup.gd y touch_controls.gd.
##  1. traducción exacta (EXACT)
##  2. plantillas con números o nombres (TEMPLATES: "SECTOR DESPEJADO  +%d" -> "SECTOR CLEARED  +%d")
##  3. prefijos de listas ("+ ", "- ", "> ", "[x] "...) y, por último,
##  4. frases sueltas dentro de nombres compuestos (PHRASES: "NODO CENTRAL DRAMAG" -> "CENTRAL NODE DRAMAG")
## Para agregar un texto nuevo: escribirlo en español en el código y sumar su traducción acá.

var lang := "en"                  # "en" o "es"
var _cache := {}
var _templates: Array = []        # [RegEx, plantilla en inglés]
var _phrases: Array = []          # [RegEx, frase en inglés], de la más larga a la más corta

const EXACT := {
	# --- título y menús
	"UN HOMENAJE A LOS MATAMARCIANOS DE LOS 80": "A TRIBUTE TO THE 80s SHOOT 'EM UPS",
	"1 JUGADOR": "1 PLAYER", "2 JUGADORES": "2 PLAYERS", "RANKING": "HIGH SCORES",
	"OPCIONES": "OPTIONS", "ACERCA DE...": "ABOUT...",
	"J1: FLECHAS + Z/X/C    J2: WASD + F/G/R    (O DOS JOYSTICKS)": "P1: ARROWS + Z/X/C    P2: WASD + F/G/R    (OR TWO GAMEPADS)",
	"ARRIBA/ABAJO  ELEGIR    DISPARO  CONFIRMAR": "UP/DOWN  SELECT    FIRE  CONFIRM",
	"PAUSA": "PAUSED",
	# --- selección
	"ELEGÍ TU FACCIÓN": "CHOOSE YOUR FACTION", "ELEGÍ TU NAVE": "CHOOSE YOUR SHIP",
	"FLECHAS  ELEGIR     DISPARO  CONFIRMAR     X  RANKING": "ARROWS  SELECT     FIRE  CONFIRM     X  HIGH SCORES",
	"< >  ELEGIR     DISPARO  CONFIRMAR": "< >  SELECT     FIRE  CONFIRM",
	"X  OTRAS 3 NAVES     ESC  VOLVER A FACCIONES": "X  3 OTHER SHIPS     ESC  BACK TO FACTIONS",
	"COOPERATIVO": "CO-OP",
	# --- facciones
	"ALIANZA": "ALLIANCE", "DOMINIO": "DOMINION", "RESISTENCIA": "RESISTANCE", "CLANES": "CLANS",
	"COLECTIVO": "COLLECTIVE", "LEGIÓN": "LEGION", "CORSARIOS": "CORSAIRS", "ENJAMBRE": "SWARM",
	"ALIANZA DE EXPLORACIÓN": "EXPLORATION ALLIANCE", "DOMINIO IMPERIAL": "IMPERIAL DOMINION",
	"RESISTENCIA LIBRE": "FREE RESISTANCE", "CLANES GUERREROS": "WARRIOR CLANS",
	"COLECTIVO SINTÉTICO": "SYNTHETIC COLLECTIVE", "LEGIÓN DE INTERCEPTORES": "INTERCEPTOR LEGION",
	"CORSARIOS DEL VACÍO": "VOID CORSAIRS", "ENJAMBRE BIOMECÁNICO": "BIOMECHANICAL SWARM",
	"MIXTA": "MIXED",
	"Escudo energético de 1 golpe que se recarga": "1-hit energy shield that recharges",
	"Balas rápidas y precisas": "Fast, accurate shots",
	"Daño -20%": "Damage -20%",
	"Protocolo de exploración: no usa MISSILE": "Exploration protocol: no MISSILE",
	"Artillería: daño +50%": "Artillery: damage +50%", "+1 vida": "+1 life",
	"Acorazado pesado: no usa SPEED": "Heavy dreadnought: no SPEED", "Cadencia -15%": "Fire rate -15%",
	"Armamento múltiple: disparo cuádruple": "Multiple weapons: quad shot",
	"Misiles recargan 30% más rápido": "Missiles reload 30% faster",
	"Sin tecnología LASER": "No LASER technology",
	"Cadencia +25%": "Fire rate +25%", "Daño +20%": "Damage +20%",
	"Código de honor: no usan MISSILE": "Code of honor: no MISSILE",
	"Escudo de 1 golpe que se regenera cada 5 s": "1-hit shield that regenerates every 5 s",
	"+1 power-up de regalo": "+1 free power-up",
	"Lenta: -1 velocidad": "Slow: -1 speed", "No asimila RIPPLE": "Cannot assimilate RIPPLE",
	"Gran maniobrabilidad: +1 velocidad": "Highly agile: +1 speed",
	"Blanco más chico (hitbox menor)": "Smaller target (smaller hitbox)",
	"Una vida menos": "One less life",
	"Cazas ligeros sin blindaje: no usa FORCE": "Unarmored light fighters: no FORCE",
	"3 power-ups de regalo": "3 free power-ups",
	"Botín: gemas y cápsulas valen el doble": "Loot: gems and capsules are worth double",
	"Disparos imprecisos": "Inaccurate shots",
	"Tecnología de chatarra: no usa LASER": "Scrap technology: no LASER",
	"Disparos de plasma perforantes": "Piercing plasma shots",
	"Sin escudos: no puede usar FORCE": "No shields: cannot use FORCE",
	"CAZA LIGERO": "LIGHT FIGHTER", "CAZA PESADO": "HEAVY FIGHTER",
	"ágil: +1 velocidad": "agile: +1 speed", "robusta: +1 golpe de escudo": "sturdy: +1 shield hit",
	# --- ranking y desbloqueos
	"¡ENTRASTE AL RANKING!": "NEW HIGH SCORE!",
	"ARRIBA/ABAJO  LETRA     IZQ/DER  MOVER": "UP/DOWN  LETTER     LEFT/RIGHT  MOVE",
	"DISPARO  CONFIRMAR": "FIRE  CONFIRM",
	"TODAVÍA NO HAY PUNTAJES": "NO SCORES YET",
	"BENEFICIOS POR RÉCORD": "HIGH SCORE PERKS",
	"¡NUEVO BENEFICIO PARA LA PRÓXIMA PARTIDA!": "NEW PERK FOR YOUR NEXT GAME!",
	"DISPARO  NUEVA PARTIDA": "FIRE  NEW GAME", "X  VOLVER": "X  BACK",
	"VETERANO": "VETERAN", "AS": "ACE", "LEYENDA": "LEGEND", "IMÁN": "MAGNET", "ÉLITE": "ELITE",
	"+1 vida al empezar": "+1 life at start", "+1 golpe de escudo": "+1 shield hit",
	"imán de cápsulas": "capsule magnet", "combo desde x2": "combo starts at x2",
	# --- opciones y "acerca de"
	"MÚSICA": "MUSIC", "EFECTOS DE SONIDO": "SOUND EFFECTS", "PANTALLA COMPLETA": "FULLSCREEN",
	"IDIOMA": "LANGUAGE", "ESPAÑOL": "ESPAÑOL", "ENGLISH": "ENGLISH",
	"VOLVER": "BACK", "SÍ": "YES", "NO": "NO",
	"ARRIBA/ABAJO ELEGIR    IZQ/DER AJUSTAR": "UP/DOWN SELECT    LEFT/RIGHT ADJUST",
	"X (O BOTÓN B) VOLVER": "X (OR B BUTTON) BACK",
	"ACERCA DE PULSO ESTELAR": "ABOUT PULSO ESTELAR",
	"Matamarcianos libre y gratuito, homenaje a Life Force, Alpha Mission y Terra Force y a las series de ciencia ficción. Naves, niveles, sonidos y música se generan por código.":
		"A free and open-source shoot 'em up, a tribute to Life Force, Alpha Mission and Terra Force and to sci-fi TV series. Ships, levels, sounds and music are all generated by code.",
	"Idea, diseño y criterio: Sebastián Valenzuela. Código escrito con asistencia de IA (Claude, de Anthropic). Hecho con Godot. Software libre bajo licencia GPL-3.0 o posterior.":
		"Idea, design and direction: Sebastián Valenzuela. Code written with AI assistance (Claude, by Anthropic). Made with Godot. Free software under the GPL-3.0-or-later license.",
	"CÓMPRAME UNA CERVEZA": "BUY ME A BEER", "¡CÓMPRAME UNA CERVEZA!": "BUY ME A BEER!",
	"Si el juego te gustó, podés invitarme una con el celular:": "If you enjoyed the game, you can buy me one with your phone:",
	"MERCADO PAGO": "MERCADO PAGO", "PAYPAL": "PAYPAL", "(Uruguay)": "(Uruguay)", "(cualquier país)": "(any country)",
	"BUZÓN DE SUGERENCIAS": "SUGGESTION BOX", "CÓDIGO FUENTE": "SOURCE CODE",
	"ABRIR MERCADO PAGO": "OPEN MERCADO PAGO", "ABRIR PAYPAL": "OPEN PAYPAL",
	"ESCRIBIR EN GITHUB": "WRITE ON GITHUB", "ENVIAR UN CORREO": "SEND AN EMAIL",
	"¿Una idea para una nave, un nivel o una facción? ¿Encontraste un error? Contámelo.":
		"Got an idea for a ship, a level or a faction? Found a bug? Tell me.",
	"Por GitHub queda a la vista de todos y podés seguir la respuesta (necesitás una cuenta). Por correo me llega directo.":
		"On GitHub everyone can see it and you can follow the reply (you need an account). By email it reaches me directly.",
	"DISPARO ABRIR    X (O BOTÓN B) VOLVER": "FIRE OPEN    X (OR B BUTTON) BACK",
	# --- en juego
	"EQUIPO": "TEAM", "GAME OVER": "GAME OVER",
	"¡TRANSPORTE CON PRISIONERO!": "TRANSPORT WITH PRISONER!", "¡PRISIONERO LIBERADO!": "PRISONER RESCUED!",
	"¡CRASH!": "CRASH!", "ESCUADRÓN +1000": "SQUADRON +1000",
	"¡EL REACTOR COLAPSA!  ¡ESCAPÁ!": "THE REACTOR IS COLLAPSING!  ESCAPE!",
	"¡FELICITACIONES!": "CONGRATULATIONS!", "¡LA SALIDA!": "THE EXIT!", "AHORA TODO ES MÁS COMPLICADO": "NOW EVERYTHING GETS HARDER",
	"¡ ADVERTENCIA !": "! WARNING !",
	"INMUNE": "IMMUNE", "SIN EFECTO": "NO EFFECT",
	"¡VIDA EXTRA PARA EL EQUIPO!": "EXTRA LIFE FOR THE TEAM!", "¡VIDA EXTRA!": "EXTRA LIFE!",
	"VIDAS AL MÁXIMO  +10000": "MAX LIVES  +10000",
	"¡SUPERNOVA!": "SUPERNOVA!",
	"J1 MANEJA · J2 VUELA": "P1 DRIVES · P2 FLIES", "SALTÁ CON ARRIBA o C": "JUMP WITH UP or C",
	"TODAS LAS FLOTAS": "ALL FLEETS",
	# ataques especiales de los jefes
	"¡LANZA FÁSICA!": "PHASER LANCE!", "¡ESCUADRA DE INTERCEPTORES!": "INTERCEPTOR SQUADRON!",
	"¡SALVA DE MISILES!": "MISSILE SALVO!", "¡EMBESTIDA DEL CLAN!": "CLAN CHARGE!",
	"¡RAYO DE ASIMILACIÓN!": "ASSIMILATION BEAM!", "¡ENJAMBRE!": "SWARM!",
	"¡ANDANADA DE CHATARRA!": "SCRAP BROADSIDE!", "¡ECLOSIÓN!": "HATCHING!",
	# controles táctiles
	"FUEGO": "FIRE", "SALTO": "JUMP",
}

## Plantillas: %d, %s, %08d, %.1f... capturan el valor (que a su vez se traduce si hace falta).
const TEMPLATES := [
	["JUGADOR %d: FACCIÓN", "PLAYER %d: FACTION"],
	["JUGADOR %d: NAVE", "PLAYER %d: SHIP"],
	["RÉCORD %d   ·   DESBLOQUEOS %d/%d", "BEST %d   ·   UNLOCKS %d/%d"],
	["RÉCORD %08d", "HI-SCORE %08d"],
	["SEMILLA %d", "SEED %d"],
	["J%d FUERA", "P%d OUT"],
	["PATRULLA LUNAR  ·  %s  ·  %s", "LUNAR PATROL  ·  %s  ·  %s"],
	["%s  ·  SEMILLA %d", "%s  ·  SEED %d"],
	["FLOTA %s", "%s FLEET"],
	["PUNTO DE CONTROL  +%d", "CHECKPOINT  +%d"],
	["SECTOR DESPEJADO  +%d", "SECTOR CLEARED  +%d"],
	["¡Destruiste %s!  ·  +%d", "You destroyed %s!  ·  +%d"],
	["NIVEL DE DIFICULTAD %d", "DIFFICULTY LEVEL %d"],
	["SIN VIDAS EN EL EQUIPO: J%d FUERA", "TEAM OUT OF LIVES: P%d OUT"],
	["¡J%d VUELVE AL COMBATE!", "P%d IS BACK IN THE FIGHT!"],
	["Versión %s", "Version %s"],
	["LA %s", "THE %s"],
]

## Palabras y frases dentro de nombres compuestos (sectores, estaciones, flotas, naves).
const PHRASES := {
	"ENTRAÑAS": "BOWELS", "GARGANTA": "GULLET", "MEMBRANA": "MEMBRANE", "VÍSCERA": "VISCERA",
	"COLMENA": "HIVE", "FORTALEZA": "FORTRESS", "CIUDADELA": "CITADEL", "ASTILLERO": "SHIPYARD",
	"BASTIÓN": "BASTION", "ARSENAL": "ARSENAL", "MAR": "SEA", "CRÁTER": "CRATER", "LLANURA": "PLAINS",
	"VALLE": "VALLEY", "CORDILLERA": "RIDGE", "NÚCLEO": "CORE", "NEBULOSA": "NEBULA", "CINTURÓN": "BELT",
	"ABISMO": "ABYSS", "CÚMULO": "CLUSTER", "FORJA": "FORGE", "CALDERA": "CAULDRON", "VOLCÁN": "VOLCANO",
	"CRISOL": "CRUCIBLE", "INFIERNO": "INFERNO", "ESTACIÓN": "STATION",
	"BASE ESTELAR": "STARBASE", "FORTALEZA ORBITAL": "ORBITAL FORTRESS", "BASE ASTEROIDE": "ASTEROID BASE",
	"CIUDADELA DEL CLAN": "CLAN CITADEL", "NODO CENTRAL": "CENTRAL NODE", "COLMENA DE HANGARES": "HANGAR HIVE",
	"GUARIDA DE CHATARRA": "SCRAP LAIR", "NIDO MADRE": "MOTHER NEST",
	"VUELTA": "LOOP", "J1": "P1", "J2": "P2",
	"GARRA": "TALON", "UNIDAD": "UNIT", "ESPÉCIMEN": "SPECIMEN",
	"OXIDADA": "RUSTY", "REMIENDO": "PATCHWORK", "CHATARRA": "SCRAP", "BUENA SUERTE": "GOOD LUCK",
	"SEGUNDA MANO": "SECOND HAND", "CANGREJA": "CRAB", "SIN NOMBRE": "NAMELESS",
	"ALIANZA DE EXPLORACIÓN": "EXPLORATION ALLIANCE", "DOMINIO IMPERIAL": "IMPERIAL DOMINION",
	"RESISTENCIA LIBRE": "FREE RESISTANCE", "CLANES GUERREROS": "WARRIOR CLANS",
	"COLECTIVO SINTÉTICO": "SYNTHETIC COLLECTIVE", "LEGIÓN DE INTERCEPTORES": "INTERCEPTOR LEGION",
	"CORSARIOS DEL VACÍO": "VOID CORSAIRS", "ENJAMBRE BIOMECÁNICO": "BIOMECHANICAL SWARM",
}
const PREFIXES := ["+ ", "- ", "> ", "[x] ", "[ ] "]
const LETTER := "A-ZÁÉÍÓÚÑÜa-záéíóúñü"


func _ready() -> void:
	for tp in TEMPLATES:
		var rx := RegEx.new()
		var src := str(tp[0]).replace("%08d", "\u0001").replace("%.1f", "\u0001").replace("%d", "\u0001").replace("%s", "\u0001")
		var pat := "^" + _escape(src).replace("\u0001", "(.+?)") + "$"
		rx.compile(pat)
		_templates.append([rx, str(tp[1])])
	var keys: Array = PHRASES.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return a.length() > b.length())
	for k in keys:
		var rx2 := RegEx.new()
		rx2.compile("(?<![%s])%s(?![%s])" % [LETTER, _escape(k), LETTER])
		_phrases.append([rx2, PHRASES[k]])


## Idioma inicial: el guardado; si no hay, el del sistema (español si el sistema está en español).
func init_from(saved: String) -> void:
	if saved == "es" or saved == "en":
		lang = saved
	else:
		lang = "es" if OS.get_locale_language() == "es" else "en"
	_cache.clear()


func set_lang(code: String) -> void:
	lang = code
	_cache.clear()


func is_en() -> bool:
	return lang == "en"


func t(s: String) -> String:
	if lang == "es" or s == "":
		return s
	if _cache.has(s):
		return _cache[s]
	var out := _translate(s)
	if _cache.size() > 3000:
		_cache.clear()
	_cache[s] = out
	return out


func _translate(s: String) -> String:
	if EXACT.has(s):
		return EXACT[s]
	for tp in _templates:
		var m: RegExMatch = (tp[0] as RegEx).search(s)
		if m != null:
			return _fill(str(tp[1]), m)
	# espacios al principio (filas de menú alineadas) y marco de selección "> ... <"
	var lead := s.length() - s.lstrip(" ").length()
	if lead > 0 and lead < s.length():
		return s.substr(0, lead) + _translate(s.substr(lead))
	if s.begins_with("> ") and s.ends_with(" <") and s.length() > 4:
		return "> " + _translate(s.substr(2, s.length() - 4)) + " <"
	for pre in PREFIXES:
		if s.begins_with(pre) and s.length() > pre.length():
			return pre + _translate(s.substr(pre.length()))
	var out := s
	for ph in _phrases:
		out = (ph[0] as RegEx).sub(out, str(ph[1]), true)
	return out


## Rellena una plantilla en inglés con los valores capturados (traducidos a su vez).
func _fill(tpl: String, m: RegExMatch) -> String:
	var out := ""
	var gi := 1
	var i := 0
	while i < tpl.length():
		if tpl[i] == "%":
			var j := i + 1
			while j < tpl.length() and not (tpl[j] in ["d", "s", "f"]):
				j += 1
			out += _translate(m.get_string(gi)) if gi <= m.get_group_count() else ""
			gi += 1
			i = j + 1
		else:
			out += tpl[i]
			i += 1
	return out


func _escape(s: String) -> String:
	var out := ""
	for ch in s:
		if ch in ["\\", ".", "^", "$", "|", "?", "*", "+", "(", ")", "[", "]", "{", "}"]:
			out += "\\" + ch
		else:
			out += ch
	return out
