extends Node2D
## HUD dibujado a mano: puntaje (con contador rodante), vidas, options, cadena,
## vida del jefe, barra de power-ups con niveles (●●○○) y pantalla de selección de nave.

const SpriteGen := preload("res://scripts/sprite_gen.gd")
const SaveData := preload("res://scripts/save_data.gd")
const SW := 320.0
const SH := 240.0
const SLOT_LABELS := ["SPEED", "MISSL", "RIPPL", "LASER", "FORCE"]
const OUTLINE := Color("1a1c2c")

var game
var font: Font
var t := 0.0
var banner_text := ""
var banner_time := 0.0
var banner_alert := false
var banner_sub := ""
var chain_pop := 0.0
var meter_pop := 0.0
var boss_hit := 0.0
var intro_t := 0.0

## Letras del logo en pixel art (5x7), dibujadas a mano.
const GLYPHS := {
	"P": ["####.", "#...#", "#...#", "####.", "#....", "#....", "#...."],
	"U": ["#...#", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
	"L": ["#....", "#....", "#....", "#....", "#....", "#....", "#####"],
	"S": [".####", "#....", "#....", ".###.", "....#", "....#", "####."],
	"O": [".###.", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
	"E": ["#####", "#....", "#....", "####.", "#....", "#....", "#####"],
	"T": ["#####", "..#..", "..#..", "..#..", "..#..", "..#..", "..#.."],
	"A": [".###.", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
	"R": ["####.", "#...#", "#...#", "####.", "#.#..", "#..#.", "#...#"],
}
const LOGO_COLORS := [Color("f4f4f4"), Color("ffcd75"), Color("ffcd75"), Color("ef7d57"), Color("ef7d57"), Color("b13e53"), Color("b13e53")]


func _ready() -> void:
	font = ThemeDB.fallback_font


func banner(text: String, seconds: float, alert := false, sub := "") -> void:
	banner_text = text
	banner_time = seconds
	banner_alert = alert
	banner_sub = sub


func title_intro() -> void:
	intro_t = 0.0


func pop_chain() -> void:
	chain_pop = 1.0


func pop_meter() -> void:
	meter_pop = 1.0


func _process(delta: float) -> void:
	t += delta
	intro_t += delta
	banner_time -= delta
	chain_pop = maxf(0.0, chain_pop - delta * 6.0)
	meter_pop = maxf(0.0, meter_pop - delta * 5.0)
	boss_hit = maxf(0.0, boss_hit - delta * 10.0)
	queue_redraw()


func _txt(pos: Vector2, s: String, size: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	s = Lang.t(s)     # todo el texto en pantalla pasa por acá: se traduce al dibujar
	draw_string_outline(font, pos, s, align, width, size, 4, OUTLINE)
	draw_string(font, pos, s, align, width, size, col)


func _wrap(s: String, width: float, size: int) -> Array:
	s = Lang.t(s)     # se traduce antes de cortar en líneas
	var lines := []
	var cur := ""
	for word in s.split(" "):
		var test := word if cur == "" else cur + " " + word
		if font.get_string_size(test, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width and cur != "":
			lines.append(cur)
			cur = word
		else:
			cur = test
	if cur != "":
		lines.append(cur)
	return lines


func _draw() -> void:
	if game == null:
		return
	if game.state == "title":
		_draw_title()
		if game.show_ranking:
			_draw_ranking(-1)
		return
	if game.state == "select":
		_draw_select()
		if game.show_ranking:
			_draw_ranking(-1)
		return
	if game.state == "options":
		_draw_options()
		return
	if game.state == "about":
		_draw_about()
		return
	if game.state == "name_entry":
		_draw_name_entry()
		return
	if game.state == "ranking":
		_draw_ranking(game.new_rank)
		return

	_txt(Vector2(4, 11), "%08d" % int(game.shown_score), 8, Color("f4f4f4"))
	if game.coop:
		_draw_player_status(game.player, false)
		_draw_player_status(game.player2, true)
		_draw_team_lives()
	else:
		# options rescatados y vidas (mini versión de tu nave)
		var otex: Texture2D = game.player.model.get("option_tex", null)
		if otex:
			var n_opt: int = game.player.options
			for i in n_opt:
				draw_texture_rect(otex, Rect2(52 + i * 10, 3, 8, 8), false)
		var ptex: Texture2D = game.player.model.get("tex", null)
		if ptex:
			var nl: int = maxi(0, int(game.player.lives))
			for i in nl:
				draw_texture_rect(ptex, Rect2(SW - 12 - i * 10, 2, 9, 9), false)

	if game.chain >= 2:
		var size := 8 + int(chain_pop * 6.0)
		var col := Color("f4f4f4")
		if game.chain >= 20:
			col = Color("73eff7")
		elif game.chain >= 10:
			col = Color("ffcd75")
		_txt(Vector2(0, 11 + chain_pop * 2.0), "%d CHAIN  x%d" % [game.chain, game.multiplier()], size, col, HORIZONTAL_ALIGNMENT_CENTER, SW)

	if game.is_lunar() and game.lunar.active and game.boss == null:
		_draw_lunar_progress()
	if game.state == "escape" and game.escape_left > 0.0:
		var col := Color("ef7d57") if int(t * 6.0) % 2 == 0 else Color("ffcd75")
		_txt(Vector2(0, 34), "ESCAPE  %.1f" % maxf(0.0, game.escape_left), 16, col, HORIZONTAL_ALIGNMENT_CENTER, SW)

	var b = game.boss
	if b != null and is_instance_valid(b) and not b.dead and b.active:
		var r: float = clampf(b.hp / b.max_hp, 0.0, 1.0)
		var bar := Rect2(60, 16, 200, 4)
		draw_rect(bar.grow(1), OUTLINE)
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * r, bar.size.y)), Color("f4f4f4") if boss_hit > 0.0 else Color("b13e53"))

	# barra de power-ups con niveles (en cooperativo, una mitad por jugador)
	if game.coop:
		_draw_power_bar(game.player, 2.0, 156.0, true)
		_draw_power_bar(game.player2, 162.0, 156.0, true)
	else:
		_draw_power_bar(game.player, 4.0, 312.0, false)

	if banner_time > 0.0 and banner_text != "":
		var show := true
		var col2 := Color("f4f4f4")
		if banner_alert:
			show = int(t * 6.0) % 2 == 0
			col2 = Color("b13e53")
		if show:
			_txt(Vector2(0, 112), banner_text, 16, col2, HORIZONTAL_ALIGNMENT_CENTER, SW)
			if banner_sub != "":
				_txt(Vector2(0, 128), banner_sub, 8, Color("94b0c2"), HORIZONTAL_ALIGNMENT_CENTER, SW)

	if game.get_tree().paused:
		_txt(Vector2(0, 112), "PAUSA", 16, Color("ffcd75"), HORIZONTAL_ALIGNMENT_CENTER, SW)


func _draw_select() -> void:
	if game.select_phase == "faction":
		_draw_factions()
	else:
		_draw_ships()


## Paso 1: grilla de 8 facciones + panel con ventajas y carencias de la marcada.
func _draw_factions() -> void:
	var head := "ELEGÍ TU FACCIÓN"
	if game.coop:
		head = "JUGADOR %d: FACCIÓN" % game.select_player
	_txt(Vector2(0, 16), head, 16, Color("ffcd75") if game.select_player == 1 else Color("73eff7"), HORIZONTAL_ALIGNMENT_CENTER, SW)
	var keys: Array = game.faction_keys
	var cw := 76.0
	var ch := 50.0
	for i in keys.size():
		var fk: String = keys[i]
		var f: Dictionary = SpriteGen.FACTIONS[fk]
		var col := i % 4
		var row := i / 4
		var cell := Rect2(6.0 + col * (cw + 2.0), 24.0 + row * (ch + 2.0), cw, ch)
		var sel: bool = i == game.faction_idx
		var border := Color("29366f")
		if sel:
			border = Color("ef7d57") if int(t * 6.0) % 2 == 0 else Color("ffcd75")
			if meter_pop > 0.0:
				cell = cell.grow(meter_pop * 2.0)
		draw_rect(cell, Color(0.06, 0.07, 0.12, 0.85))
		draw_rect(cell, border, false, 1.0)
		var icon: Texture2D = game.faction_icons.get(fk, null)
		if icon:
			var bob := sin(t * 3.0) * 1.5 if sel else 0.0
			var c := Vector2(cell.position.x + cw / 2.0, cell.position.y + 20.0 + bob)
			draw_texture_rect(icon, Rect2(c - Vector2(16, 16), Vector2(32, 32)), false)
		_txt(Vector2(cell.position.x, cell.position.y + ch - 4.0), f["short"], 8,
			Color("f4f4f4") if sel else Color("94b0c2"), HORIZONTAL_ALIGNMENT_CENTER, cw)

	# panel de detalle
	var fsel: Dictionary = SpriteGen.FACTIONS[game.chosen_faction()]
	var pl: Dictionary = fsel["player"]
	var panel := Rect2(6, 130, 308, 80)
	draw_rect(panel, Color(0.06, 0.07, 0.12, 0.9))
	draw_rect(panel, Color("29366f"), false, 1.0)
	var ly := 141.0
	_txt(Vector2(12, ly), fsel["name"], 8, Color("73eff7"))
	ly += 11
	for pro in pl["pros"]:
		for line in _wrap("+ " + str(pro), 294.0, 8):
			_txt(Vector2(12, ly), line, 8, Color("a7f070"))
			ly += 9
	for con in pl["cons"]:
		for line in _wrap("- " + str(con), 294.0, 8):
			_txt(Vector2(12, ly), line, 8, Color("ef7d57"))
			ly += 9

	_txt(Vector2(0, 222), "FLECHAS  ELEGIR     DISPARO  CONFIRMAR     X  RANKING", 8, Color("f4f4f4"), HORIZONTAL_ALIGNMENT_CENTER, SW)
	_txt(Vector2(0, 235), "RÉCORD %d   ·   DESBLOQUEOS %d/%d" % [int(game.save_d.get("best", 0)),
		SaveData.unlocked_count(game.save_d), SaveData.UNLOCKS.size()], 8, Color("ffcd75"), HORIZONTAL_ALIGNMENT_CENTER, SW)


## Paso 2: tres naves procedurales de la facción elegida.
func _draw_ships() -> void:
	var fsel: Dictionary = SpriteGen.FACTIONS[game.chosen_faction()]
	_txt(Vector2(0, 14), str(fsel["name"]), 8, Color("73eff7"), HORIZONTAL_ALIGNMENT_CENTER, SW)
	var head2 := "ELEGÍ TU NAVE"
	if game.coop:
		head2 = "JUGADOR %d: NAVE" % game.select_player
	_txt(Vector2(0, 27), head2, 16, Color("ffcd75") if game.select_player == 1 else Color("73eff7"), HORIZONTAL_ALIGNMENT_CENTER, SW)
	var cw := 100.0
	var n_models: int = game.models.size()
	for i in n_models:
		var m: Dictionary = game.models[i]
		var x: float = 8.0 + i * (cw + 4.0)
		var card := Rect2(x, 34, cw, 172)
		var sel: bool = i == game.select_idx
		var border := Color("29366f")
		if sel:
			border = Color("ef7d57") if int(t * 6.0) % 2 == 0 else Color("ffcd75")
			if meter_pop > 0.0:
				card = card.grow(meter_pop * 3.0)
		draw_rect(card, Color(0.06, 0.07, 0.12, 0.85))
		draw_rect(card, border, false, 1.0)

		var tex: Texture2D = m["tex"]
		var bob := sin(t * 3.0 + i) * 2.0 if sel else 0.0
		var c := Vector2(x + cw / 2.0, 74 + bob)
		if sel:
			var fl := 4.0 + randf() * 6.0
			draw_rect(Rect2(c + Vector2(-2, 22), Vector2(4, fl)), Color("ef7d57"))
			draw_rect(Rect2(c + Vector2(-1, 22), Vector2(2, fl * 0.6)), Color("ffcd75"))
		draw_texture_rect(tex, Rect2(c - Vector2(24, 24), Vector2(48, 48)), false)
		var otex: Texture2D = m["option_tex"]
		draw_texture_rect(otex, Rect2(c + Vector2(30, 8), Vector2(20, 20)), false, Color(1, 1, 1, 0.5))
		# vista de perfil (la que se usa en los sectores horizontales)
		var stex: Texture2D = m.get("tex_side", null)
		if stex:
			draw_texture_rect(stex, Rect2(Vector2(x + cw / 2.0 - 18.0, 100), Vector2(36, 24)), false)

		var ly := 132.0
		_txt(Vector2(x, ly), m["name"], 8, Color("f4f4f4"), HORIZONTAL_ALIGNMENT_CENTER, cw)
		ly += 11
		_txt(Vector2(x, ly), m["arch_name"], 8, Color("94b0c2"), HORIZONTAL_ALIGNMENT_CENTER, cw)
		ly += 10
		for line in _wrap(str(m["ship_trait"]), cw - 8.0, 8):
			_txt(Vector2(x, ly), line, 8, Color("a7f070"), HORIZONTAL_ALIGNMENT_CENTER, cw)
			ly += 9
		ly += 4
		for p in m["perks"]:
			_txt(Vector2(x, ly), "+ %s Lv%d" % [p[0], p[1]], 8, Color("ffcd75"), HORIZONTAL_ALIGNMENT_CENTER, cw)
			ly += 9

	_txt(Vector2(0, 216), "< >  ELEGIR     DISPARO  CONFIRMAR", 8, Color("f4f4f4"), HORIZONTAL_ALIGNMENT_CENTER, SW)
	_txt(Vector2(0, 227), "X  OTRAS 3 NAVES     ESC  VOLVER A FACCIONES", 8, Color("94b0c2"), HORIZONTAL_ALIGNMENT_CENTER, SW)
	_txt(Vector2(0, 238), "SEMILLA %d" % game.run_seed, 8, Color("566c86"), HORIZONTAL_ALIGNMENT_CENTER, SW)


## Ingreso de iniciales al estilo arcade.
func _draw_name_entry() -> void:
	draw_rect(Rect2(0, 0, SW, SH), Color(0, 0, 0, 0.6))
	_txt(Vector2(0, 50), "¡ENTRASTE AL RANKING!", 16, Color("ffcd75"), HORIZONTAL_ALIGNMENT_CENTER, SW)
	_txt(Vector2(0, 74), "%08d" % int(game.score), 16, Color("f4f4f4"), HORIZONTAL_ALIGNMENT_CENTER, SW)
	var name_s: String = game.entry_name()
	for i in 3:
		var box := Rect2(SW / 2.0 - 39.0 + i * 28.0, 96, 22, 26)
		var sel: bool = i == game.entry_pos
		draw_rect(box, Color(0.06, 0.07, 0.12, 0.95))
		var bc := Color("29366f")
		if sel:
			bc = Color("ef7d57") if int(t * 6.0) % 2 == 0 else Color("ffcd75")
		draw_rect(box, bc, false, 1.0)
		_txt(Vector2(box.position.x, box.position.y + 19), name_s.substr(i, 1), 16, Color("f4f4f4"), HORIZONTAL_ALIGNMENT_CENTER, box.size.x)
		if sel:
			_txt(Vector2(box.position.x, box.position.y - 3), "^", 8, Color("94b0c2"), HORIZONTAL_ALIGNMENT_CENTER, box.size.x)
	_txt(Vector2(0, 150), "ARRIBA/ABAJO  LETRA     IZQ/DER  MOVER", 8, Color("94b0c2"), HORIZONTAL_ALIGNMENT_CENTER, SW)
	_txt(Vector2(0, 162), "DISPARO  CONFIRMAR", 8, Color("f4f4f4"), HORIZONTAL_ALIGNMENT_CENTER, SW)


## Tabla de puntajes + beneficios desbloqueados.
func _draw_ranking(highlight: int) -> void:
	draw_rect(Rect2(0, 0, SW, SH), Color(0.03, 0.03, 0.06, 0.92))
	_txt(Vector2(0, 18), "RANKING", 16, Color("ffcd75"), HORIZONTAL_ALIGNMENT_CENTER, SW)
	var r: Array = game.save_d.get("ranking", [])
	if r.is_empty():
		_txt(Vector2(0, 60), "TODAVÍA NO HAY PUNTAJES", 8, Color("94b0c2"), HORIZONTAL_ALIGNMENT_CENTER, SW)
	for i in r.size():
		var e: Dictionary = r[i]
		var y := 34.0 + i * 10.0
		var col := Color("f4f4f4")
		if i == highlight:
			col = Color("73eff7") if int(t * 6.0) % 2 == 0 else Color("ffcd75")
		elif i == 0:
			col = Color("ffcd75")
		_txt(Vector2(24, y), "%2d." % (i + 1), 8, col)
		_txt(Vector2(48, y), str(e.get("name", "???")), 8, col)
		_txt(Vector2(82, y), "%08d" % int(e.get("score", 0)), 8, col)
		_txt(Vector2(150, y), str(e.get("faction", "")), 8, Color("94b0c2"))
		_txt(Vector2(250, y), "S%d" % int(e.get("sector", 1)), 8, Color("94b0c2"))

	# beneficios
	var by := 146.0
	_txt(Vector2(0, by), "BENEFICIOS POR RÉCORD", 8, Color("73eff7"), HORIZONTAL_ALIGNMENT_CENTER, SW)
	var best := int(game.save_d.get("best", 0))
	for i in SaveData.UNLOCKS.size():
		var u: Dictionary = SaveData.UNLOCKS[i]
		var y2 := by + 11.0 + i * 10.0
		var ok := best >= int(u["score"])
		var is_new: bool = game.new_unlocks.has(u["name"])
		var c2 := Color("a7f070") if ok else Color("566c86")
		if is_new and int(t * 6.0) % 2 == 0:
			c2 = Color("ffcd75")
		_txt(Vector2(14, y2), ("[x] " if ok else "[ ] ") + str(u["name"]), 8, c2)
		_txt(Vector2(90, y2), str(u["desc"]), 8, c2)
		_txt(Vector2(262, y2), "%d" % int(u["score"]), 8, c2)

	if not game.new_unlocks.is_empty():
		_txt(Vector2(0, 216), "¡NUEVO BENEFICIO PARA LA PRÓXIMA PARTIDA!", 8, Color("ffcd75"), HORIZONTAL_ALIGNMENT_CENTER, SW)
	var foot := "DISPARO  NUEVA PARTIDA" if game.state == "ranking" else "X  VOLVER"
	_txt(Vector2(0, 232), foot, 8, Color("f4f4f4"), HORIZONTAL_ALIGNMENT_CENTER, SW)


# ===================================================================== presentación
func _draw_logo_word(word: String, center_x: float, y: float, px: float, delay: float) -> void:
	var lw := 5.0 * px
	var gap := px
	var total := word.length() * (lw + gap) - gap
	var x0 := center_x - total / 2.0
	for i in word.length():
		var ch := word.substr(i, 1)
		if not GLYPHS.has(ch):
			continue
		# cada letra cae desde arriba con rebote, después ondula
		var lt := intro_t - delay - i * 0.07
		if lt < 0.0:
			continue
		var drop := 0.0
		if lt < 0.45:
			var k := lt / 0.45
			drop = -120.0 * pow(1.0 - k, 2.0) + sin(k * PI) * -6.0
		var wave := sin(t * 3.0 + i * 0.5) * 2.0 if lt > 0.45 else 0.0
		var ox := x0 + i * (lw + gap)
		var oy := y + drop + wave
		var rows: Array = GLYPHS[ch]
		# sombra y contorno
		for r in rows.size():
			var row: String = rows[r]
			for c in 5:
				if row[c] == "#":
					var cell := Rect2(ox + c * px, oy + r * px, px, px)
					draw_rect(Rect2(cell.position + Vector2(px * 0.6, px * 0.6), cell.size), Color("5d275d"))
					draw_rect(cell.grow(1.0), OUTLINE)
		for r in rows.size():
			var row2: String = rows[r]
			for c in 5:
				if row2[c] == "#":
					var col: Color = LOGO_COLORS[r]
					# brillo que recorre las letras
					if int(t * 10.0 - i * 1.5) % 24 == r:
						col = Color("f4f4f4")
					draw_rect(Rect2(ox + c * px, oy + r * px, px, px), col)


func _draw_title() -> void:
	# naves cruzando
	for sh in game.title_ships:
		var tex: Texture2D = sh[0]
		var p: Vector2 = sh[1]
		var v: float = sh[2]
		var sz := tex.get_size()
		var rect := Rect2(p - sz, sz * 2.0)
		draw_texture_rect(tex, rect, false, Color(1, 1, 1, 0.9 if v > 70.0 else 0.6))
	_draw_logo_word("PULSO", SW / 2.0, 22.0, 6.0, 0.0)
	_draw_logo_word("ESTELAR", SW / 2.0, 70.0, 4.0, 0.45)
	if intro_t > 1.3:
		_txt(Vector2(0, 116), "UN HOMENAJE A LOS MATAMARCIANOS DE LOS 80", 8, Color("94b0c2"), HORIZONTAL_ALIGNMENT_CENTER, SW)
		var items: Array = game.TITLE_ITEMS
		for i in items.size():
			var sel: bool = i == game.title_sel
			var label: String = items[i]
			if sel:
				label = "> " + label + " <"
			var col := Color("ffcd75") if sel else Color("566c86")
			if sel and int(t * 4.0) % 2 == 0:
				col = Color("f4f4f4")
			_txt(Vector2(0, 134 + i * 13), label, 8 if not sel else 16, col, HORIZONTAL_ALIGNMENT_CENTER, SW)
		if game.title_sel == 1:
			_txt(Vector2(0, 208), "J1: FLECHAS + Z/X/C    J2: WASD + F/G/R    (O DOS JOYSTICKS)", 8, Color("94b0c2"), HORIZONTAL_ALIGNMENT_CENTER, SW)
		_txt(Vector2(0, 226), "RÉCORD %08d" % int(game.save_d.get("best", 0)), 8, Color("ffcd75"), HORIZONTAL_ALIGNMENT_CENTER, SW)
		_txt(Vector2(0, 237), "ARRIBA/ABAJO  ELEGIR    DISPARO  CONFIRMAR", 8, Color("566c86"), HORIZONTAL_ALIGNMENT_CENTER, SW)


## Etapa lunar: barra de recorrido con las marcas de los puntos de control.
func _draw_lunar_progress() -> void:
	var bar := Rect2(70, 15, 180, 3)
	draw_rect(bar.grow(1), OUTLINE)
	draw_rect(bar, Color("29366f"))
	var pr: float = game.lunar.progress()
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * pr, bar.size.y)), Color("73eff7"))
	for i in 5:     # marcas de los puntos de control (sin letras)
		var x := bar.position.x + bar.size.x * (float(i) / 5.0)
		var reached: bool = i <= int(game.lunar.checkpoint)
		draw_rect(Rect2(x - 1, 13, 2, 7), Color("ffcd75") if reached else Color("566c86"))
	var mx := bar.position.x + bar.size.x * pr
	draw_rect(Rect2(mx - 2, 11, 4, 3), Color("f4f4f4"))


# ===================================================================== cooperativo
const SHORT_LABELS := ["SP", "MS", "RP", "LS", "FC"]


## Etiqueta y options de cada jugador en cooperativo (J1 a la izquierda, J2 a la derecha).
func _draw_player_status(p, right: bool) -> void:
	var otex: Texture2D = p.model.get("option_tex", null)
	var no: int = p.options
	var col := Color("73eff7") if not right else Color("ffcd75")
	var x := SW - 22.0 if right else 4.0
	if p.out:
		_txt(Vector2(SW - 52.0 if right else 4.0, 22), "J%d FUERA" % p.pid, 8, Color("566c86"))
		return
	_txt(Vector2(x, 22), "J%d" % p.pid, 8, col)
	for i in no:
		if otex:
			var ox := SW - 34.0 - i * 9.0 if right else 18.0 + i * 9.0
			draw_texture_rect(otex, Rect2(ox, 15, 7, 7), false)


## Vidas compartidas del equipo (arriba a la derecha), con las naves de los dos alternadas.
func _draw_team_lives() -> void:
	var t1: Texture2D = game.player.model.get("tex", null)
	var t2: Texture2D = game.player2.model.get("tex", null)
	var n: int = game.team_lives
	_txt(Vector2(SW - 96, 11), "EQUIPO", 8, Color("94b0c2"))
	for i in n:
		var tex: Texture2D = t1 if i % 2 == 0 else t2
		if tex:
			draw_texture_rect(tex, Rect2(SW - 12 - i * 9, 2, 8, 8), false)


## Barra de power-ups de un jugador.
func _draw_power_bar(p, x0: float, width: float, short: bool) -> void:
	var y := 224.0
	if p.nova > 0.0:
		# SUPERNOVA: barra dorada que se vacía en lugar de la barra de power-ups
		var k: float = p.nova / p.NOVA_TIME
		var r := Rect2(x0, y, width - 3.0, 15)
		draw_rect(r.grow(1), OUTLINE)
		draw_rect(r, Color("1a1c2c"))
		draw_rect(Rect2(r.position, Vector2(r.size.x * k, r.size.y)), Color.from_hsv(fmod(t * 0.9, 1.0), 0.55, 1.0))
		_txt(Vector2(r.position.x, r.position.y + 11), "SUPERNOVA  %.1f" % p.nova, 8, Color("1a1c2c") if k > 0.5 else Color("f4f4f4"),
				HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		return
	var w := width / SLOT_LABELS.size()
	for i in SLOT_LABELS.size():
		var slot: String = game.slot_name(i)
		var x := x0 + i * w
		var rect := Rect2(x, y, w - 3.0, 15)
		var selected: bool = int(p.power_cursor) == i
		var maxed: bool = p.slot_maxed(slot)
		var lv: int = p.slot_level(slot)
		var active_weapon: bool = p.weapon == slot.to_lower()
		var fill := Color("29366f")
		if p.out:
			fill = Color("1a1c2c")
		if selected:
			fill = Color("ef7d57") if int(t * 8.0) % 2 == 0 else Color("b13e53")
			if meter_pop > 0.0:
				rect = rect.grow(meter_pop * 2.0)
		var banned: bool = p.slot_banned(slot)
		if banned:
			fill = Color("1a1c2c")
		draw_rect(rect.grow(1), OUTLINE)
		draw_rect(rect, fill)
		if banned:   # la facción no puede usar este power-up
			draw_line(rect.position + Vector2(2, 2), rect.end - Vector2(2, 2), Color("b13e53"), 1.0)
		var tc := Color("566c86") if maxed else Color("f4f4f4")
		var label: String = SHORT_LABELS[i] if short else SLOT_LABELS[i]
		_txt(Vector2(rect.position.x, rect.position.y + 8), label, 8, tc, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x)
		var pw := 4.0 if short else 5.0
		var px := rect.position.x + rect.size.x / 2.0 - pw * 2.0 + 1.0
		var cap: int = p.slot_cap(slot)
		for k in 4:
			var on := k < lv
			var pc := Color("1a1c2c") if k < cap else Color("5d275d")
			if on:
				pc = Color("73eff7") if (active_weapon or not (slot == "RIPPLE" or slot == "LASER")) else Color("566c86")
			draw_rect(Rect2(px + k * pw, rect.position.y + 11, pw - 2.0, 2), pc)



# ===================================================================== opciones y "acerca de"
const QR_MP := preload("res://assets/ui/qr_mercadopago.png")
const QR_PAYPAL := preload("res://assets/ui/qr_paypal.png")


func _menu(items: Array, sel_i: int, y0: float, step: float) -> void:
	for i in items.size():
		var sel: bool = i == sel_i
		var label: String = items[i]
		if sel:
			label = "> " + label + " <"
		var col := Color("ffcd75") if sel else Color("94b0c2")
		if sel and int(t * 4.0) % 2 == 0:
			col = Color("f4f4f4")
		_txt(Vector2(0, y0 + i * step), label, 8, col, HORIZONTAL_ALIGNMENT_CENTER, SW)


func _draw_options() -> void:
	draw_rect(Rect2(0, 0, SW, 240), Color(0.06, 0.07, 0.12, 0.92))
	_txt(Vector2(0, 34), "OPCIONES", 16, Color("ffcd75"), HORIZONTAL_ALIGNMENT_CENTER, SW)
	var rows := [["MÚSICA", "music_vol"], ["EFECTOS DE SONIDO", "sfx_vol"], ["PANTALLA COMPLETA", ""], ["IDIOMA", "lang"], ["VOLVER", ""]]
	for i in rows.size():
		var y := 72.0 + i * 22.0 + (8.0 if i == 4 else 0.0)
		var sel: bool = i == game.opt_sel
		var col := Color("ffcd75") if sel else Color("94b0c2")
		if sel and int(t * 4.0) % 2 == 0:
			col = Color("f4f4f4")
		if i == 4:
			_txt(Vector2(0, y), "> VOLVER <" if sel else "VOLVER", 8, col, HORIZONTAL_ALIGNMENT_CENTER, SW)
			continue
		if i == 3:
			_txt(Vector2(40, y), ("> " if sel else "  ") + "IDIOMA", 8, col)
			_txt(Vector2(176, y), "< ENGLISH >" if Lang.is_en() else "< ESPAÑOL >", 8, col)
			continue
		_txt(Vector2(40, y), ("> " if sel else "  ") + str(rows[i][0]), 8, col)
		if rows[i][1] != "":
			var v: int = int(game.save_d.get(rows[i][1], 8))
			for k in 10:
				var r := Rect2(176 + k * 10, y - 8, 8, 8)
				draw_rect(r.grow(1), OUTLINE)
				draw_rect(r, Color("73eff7") if k < v else Color("29366f"))
			_txt(Vector2(282, y), str(v), 8, col)
		else:
			var on := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
			_txt(Vector2(176, y), "SÍ" if on else "NO", 8, col)
	_txt(Vector2(0, 222), "ARRIBA/ABAJO ELEGIR    IZQ/DER AJUSTAR", 8, Color("566c86"), HORIZONTAL_ALIGNMENT_CENTER, SW)
	_txt(Vector2(0, 234), "X (O BOTÓN B) VOLVER", 8, Color("566c86"), HORIZONTAL_ALIGNMENT_CENTER, SW)


func _draw_about() -> void:
	draw_rect(Rect2(0, 0, SW, 240), Color(0.06, 0.07, 0.12, 0.94))
	var items: Array = game.ABOUT_PAGES[game.about_page]
	match game.about_page:
		"main":
			_txt(Vector2(0, 24), "ACERCA DE PULSO ESTELAR", 16, Color("ffcd75"), HORIZONTAL_ALIGNMENT_CENTER, SW)
			_txt(Vector2(0, 38), "Versión " + game.GAME_VERSION, 8, Color("566c86"), HORIZONTAL_ALIGNMENT_CENTER, SW)
			var y := 54.0
			for para in [
				"Matamarcianos libre y gratuito, homenaje a Life Force, Alpha Mission y Terra Force y a las series de ciencia ficción. Naves, niveles, sonidos y música se generan por código.",
				"Idea, diseño y criterio: Sebastián Valenzuela. Código escrito con asistencia de IA (Claude, de Anthropic). Hecho con Godot. Software libre bajo licencia GPL-3.0 o posterior.",
			]:
				for line in _wrap(para, 296.0, 8):
					_txt(Vector2(12, y), line, 8, Color("c2c3c7"))
					y += 10.0
				y += 5.0
			_menu(items, game.about_sel, 162.0, 13.0)
		"beer":
			_txt(Vector2(0, 22), "¡CÓMPRAME UNA CERVEZA!", 16, Color("ffcd75"), HORIZONTAL_ALIGNMENT_CENTER, SW)
			_txt(Vector2(0, 36), "Si el juego te gustó, podés invitarme una con el celular:", 8, Color("c2c3c7"), HORIZONTAL_ALIGNMENT_CENTER, SW)
			var mp_sz := QR_MP.get_size() * 2.0
			var pp_sz := QR_PAYPAL.get_size() * 2.0
			var top := 46.0
			var x_mp := SW * 0.27 - mp_sz.x / 2.0
			var x_pp := SW * 0.73 - pp_sz.x / 2.0
			draw_texture_rect(QR_MP, Rect2(Vector2(x_mp, top + (pp_sz.y - mp_sz.y) / 2.0), mp_sz), false)
			draw_texture_rect(QR_PAYPAL, Rect2(Vector2(x_pp, top), pp_sz), false)
			_txt(Vector2(SW * 0.27 - 60, top + pp_sz.y + 12), "MERCADO PAGO", 8, Color("73eff7"), HORIZONTAL_ALIGNMENT_CENTER, 120)
			_txt(Vector2(SW * 0.27 - 60, top + pp_sz.y + 22), "(Uruguay)", 8, Color("566c86"), HORIZONTAL_ALIGNMENT_CENTER, 120)
			_txt(Vector2(SW * 0.73 - 60, top + pp_sz.y + 12), "PAYPAL", 8, Color("73eff7"), HORIZONTAL_ALIGNMENT_CENTER, 120)
			_txt(Vector2(SW * 0.73 - 60, top + pp_sz.y + 22), "(cualquier país)", 8, Color("566c86"), HORIZONTAL_ALIGNMENT_CENTER, 120)
			_menu(items, game.about_sel, 186.0, 13.0)
		"mail":
			_txt(Vector2(0, 28), "BUZÓN DE SUGERENCIAS", 16, Color("ffcd75"), HORIZONTAL_ALIGNMENT_CENTER, SW)
			var y := 52.0
			for para in [
				"¿Una idea para una nave, un nivel o una facción? ¿Encontraste un error? Contámelo.",
				"Por GitHub queda a la vista de todos y podés seguir la respuesta (necesitás una cuenta). Por correo me llega directo.",
			]:
				for line in _wrap(para, 296.0, 8):
					_txt(Vector2(12, y), line, 8, Color("c2c3c7"))
					y += 10.0
				y += 6.0
			_txt(Vector2(0, y + 6), "sebadarva@gmail.com", 8, Color("73eff7"), HORIZONTAL_ALIGNMENT_CENTER, SW)
			_menu(items, game.about_sel, 162.0, 13.0)
	_txt(Vector2(0, 234), "DISPARO ABRIR    X (O BOTÓN B) VOLVER", 8, Color("566c86"), HORIZONTAL_ALIGNMENT_CENTER, SW)
