extends Node2D
## PULSO ESTELAR — controlador principal.
## Niveles (horizontales y verticales), oleadas, colisiones, puntaje, cadena de
## combos, power-ups y la "receta de satisfacción" al matar enemigos:
##   destello blanco → hitstop → explosión en capas → temblor → sonido con tono
##   que sube con la cadena → chisporroteo ASMR → puntaje que hace "pop"

const W := 320.0
const H := 240.0
const PLAY_BOTTOM := 222.0   # debajo va la barra de power-ups
## OPTION ya no está en la barra: se rescata destruyendo transportes.
const POWER_SLOTS := ["SPEED", "MISSILE", "RIPPLE", "LASER", "FORCE"]
## Vidas extra a puntajes crecientes (cada vez más difíciles) y con tope.
const EXTRA_LIFE_AT := [80000, 250000, 500000]
const EXTRA_LIFE_EVERY := 500000      # después del último umbral
const MAX_LIVES := 5

const Player := preload("res://scripts/player.gd")
const Enemy := preload("res://scripts/enemy.gd")
const Bullet := preload("res://scripts/bullet.gd")
const Explosion := preload("res://scripts/explosion.gd")
const Pickup := preload("res://scripts/pickup.gd")
const ScorePopup := preload("res://scripts/score_popup.gd")
const Background := preload("res://scripts/background.gd")
const Hud := preload("res://scripts/hud.gd")
const LevelGen := preload("res://scripts/level_gen.gd")
const SaveData := preload("res://scripts/save_data.gd")
const Lunar := preload("res://scripts/lunar.gd")
const TouchControls := preload("res://scripts/touch_controls.gd")
const SpriteGen := preload("res://scripts/sprite_gen.gd")

## 0 = semilla aleatoria en cada partida. Poné un número para repetir siempre el mismo juego.
const FIXED_SEED := 0

# capas de dibujo (de atrás hacia adelante)
var bg: Node2D
var world: Node2D
var layer_enemies: Node2D
var layer_pickups: Node2D
var layer_pbullets: Node2D
var layer_fx: Node2D
var layer_player: Node2D
var layer_ebullets: Node2D
var camera: Camera2D
var hud: Node2D

var player
var boss = null
var enemies: Array = []
var pbullets: Array = []
var ebullets: Array = []
var pickups: Array = []

var level: Dictionary = {}
var run_seed := 1
var enemy_textures := {}
var models: Array = []       # las 3 naves elegibles
var select_idx := 1
var select_t := 0.0
var select_phase := "faction"      # faction | ship
var faction_keys: Array = []
var faction_idx := 0
var faction_icons := {}
var level_idx := 0
var loop := 0                # vueltas completas al juego (sube la dificultad)
var level_token := 0         # invalida corrutinas de un nivel anterior
var level_time := 0.0
var event_i := 0
var fwd := Vector2.UP        # dirección de disparo del jugador
var side := Vector2.RIGHT
var scroll_speed := 40.0
var state := "play"          # play | boss_warning | boss | boss_dead | clear | gameover

var score := 0
var shown_score := 0.0
var next_extra_life: int = EXTRA_LIFE_AT[0]
var extra_lives_given := 0
var player2                 # segundo jugador (cooperativo)
var coop := false
var select_player := 1      # quién está eligiendo facción/nave
var team_lives := 0         # cooperativo: vidas compartidas por el equipo
const MAX_TEAM_LIVES := 6
var chain := 0
var chain_timer := 0.0
var gem_pitch := 1.0
var gem_timer := 0.0
var can_restart := false

# ranking y desbloqueos
var save_d: Dictionary = {}
var entry_letters: Array = [0, 0, 0]
var entry_pos := 0
var new_rank := -1
var new_unlocks: Array = []
var show_ranking := false
var magnet_radius := 56.0
var lunar: Node2D
var touch: CanvasLayer
var title_sel := 0          # ver TITLE_ITEMS
const TITLE_ITEMS := ["1 JUGADOR", "2 JUGADORES", "RANKING", "OPCIONES", "ACERCA DE..."]
const GAME_VERSION := "1.0 · 12/2026"
const URL_SOURCE := "https://github.com/morkx/pulso-estelar"
const URL_ISSUE := "https://github.com/morkx/pulso-estelar/issues/new?labels=sugerencia&title=Sugerencia%3A%20&body=Contanos%20tu%20idea%2C%20un%20error%20que%20encontraste%20o%20lo%20que%20quieras.%0A%0A"
const URL_MAIL := "mailto:sebadarva@gmail.com?subject=Pulso%20Estelar%20-%20sugerencia"
const URL_MP := "https://link.mercadopago.com.uy/svalenztech"
const URL_PAYPAL := "https://www.paypal.com/donate/?business=S3NTS4TC4Z8MQ&no_recurring=0&currency_code=USD"
const ABOUT_PAGES := {
	"main": ["CÓMPRAME UNA CERVEZA", "BUZÓN DE SUGERENCIAS", "CÓDIGO FUENTE", "VOLVER"],
	"beer": ["ABRIR MERCADO PAGO", "ABRIR PAYPAL", "VOLVER"],
	"mail": ["ESCRIBIR EN GITHUB", "ENVIAR UN CORREO", "VOLVER"],
}
var opt_sel := 0
var about_page := "main"
var about_sel := 0
var title_t := 0.0
var title_ships: Array = [] # naves decorativas de la presentación [textura, pos, vel]
var smoke := false          # prueba automática (CI): godot --headless -- --smoke
var chain_bonus := 0

var squads := {}
var _squad_counter := 0


# ============================================================================ setup
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	randomize()
	save_d = SaveData.load_data()
	smoke = OS.get_cmdline_user_args().has("--smoke")
	_apply_volumes()
	Lang.init_from(str(save_d.get("lang", "")))

	bg = Background.new()
	bg.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(bg)

	lunar = Lunar.new()
	lunar.game = self
	lunar.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(lunar)

	world = Node2D.new()
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)
	layer_enemies = _layer()
	layer_pickups = _layer()
	layer_pbullets = _layer()
	layer_fx = _layer()
	layer_player = _layer()
	layer_ebullets = _layer()   # arriba de todo: las balas enemigas SIEMPRE se tienen que ver

	camera = Camera2D.new()
	camera.position = Vector2(W, H) * 0.5
	add_child(camera)
	camera.make_current()
	Juice.camera = camera

	var hud_layer := CanvasLayer.new()
	hud_layer.layer = 5
	add_child(hud_layer)
	hud = Hud.new()
	hud.game = self
	hud_layer.add_child(hud)

	var flash_layer := CanvasLayer.new()
	flash_layer.layer = 10
	add_child(flash_layer)
	var rect := ColorRect.new()
	rect.color = Color(1, 1, 1, 0)
	rect.size = Vector2(W, H)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash_layer.add_child(rect)
	Juice.flash_rect = rect

	touch = TouchControls.new()
	touch.game = self
	add_child(touch)

	player = Player.new()
	player.game = self
	layer_player.add_child(player)
	player2 = Player.new()
	player2.game = self
	player2.pid = 2
	player2.prefix = "p2_"
	layer_player.add_child(player2)

	new_game()


func _layer() -> Node2D:
	var n := Node2D.new()
	world.add_child(n)
	return n


func new_game() -> void:
	Juice.reset()
	score = 0
	shown_score = 0.0
	next_extra_life = EXTRA_LIFE_AT[0]
	extra_lives_given = 0
	for p in [player, player2]:
		p.lives = 3
		p.power_cursor = -1
		p.out = false
		p.alive = false
		p.visible = false
	chain = 0
	loop = 0
	can_restart = false
	run_seed = FIXED_SEED if FIXED_SEED != 0 else randi_range(1, 99999)
	_open_title()
	if smoke:
		_smoke_run()


# ===================================================================== prueba automática
## Recorre presentación, selección y los 5 sectores (con su jefe) con la nave invulnerable y
## disparando sola. La usa el workflow de GitHub para detectar errores antes de publicar.
func _smoke_run() -> void:
	print("SMOKE: presentación")
	await get_tree().create_timer(1.5).timeout
	_open_options()
	await get_tree().create_timer(0.3).timeout
	_open_about()
	for pg in ["main", "beer", "mail"]:
		about_page = pg
		await get_tree().create_timer(0.3).timeout
	print("SMOKE: opciones y acerca de")
	_back_to_title()
	coop = true
	_open_select()
	select_phase = "ship"
	models = SpriteGen.player_models(run_seed, chosen_faction())
	print("SMOKE: selección")
	await get_tree().create_timer(1.0).timeout
	var fks: Array = SpriteGen.FACTIONS.keys()
	for k in LevelGen.count():
		var ms: Array = SpriteGen.player_models(run_seed + k, fks[k % fks.size()])
		var ms2: Array = SpriteGen.player_models(run_seed + k + 50, fks[(k + 3) % fks.size()])
		player.set_model(ms[k % ms.size()])
		player2.set_model(ms2[(k + 1) % ms2.size()])
		start_level(k)
		team_lives = 99
		for p in players():
			p.lives = 99
			p.out = false
			p.respawn(p.position)
			p.invuln = 9999.0
			p.autofire = true
		print("SMOKE: sector %d  %s  (%s)" % [k + 1, level["name"], level.get("faction", "")])
		await get_tree().create_timer(6.0).timeout
		if boss == null:
			_start_boss()
		await get_tree().create_timer(9.0).timeout
		if boss != null and is_instance_valid(boss):
			print("SMOKE:   jefe con %d%% de vida tras 9 s de fuego automático" % int(100.0 * boss.hp / boss.max_hp))
		else:
			print("SMOKE:   jefe destruido")
	# un ataque especial de cada facción
	start_level(0)
	team_lives = 99
	await get_tree().create_timer(1.0).timeout
	_start_boss()
	await get_tree().create_timer(3.0).timeout
	for fk in SpriteGen.FACTIONS.keys():
		if boss == null or not is_instance_valid(boss):
			break
		boss.faction = fk
		boss.hp = boss.max_hp
		boss._start_special()
		print("SMOKE: especial %s" % fk)
		await get_tree().create_timer(3.0).timeout
	# música del jefe: forzar daño para que entren todas las capas
	if boss != null and is_instance_valid(boss):
		boss.hp = boss.max_hp * 0.5
		await get_tree().create_timer(2.5).timeout
		print("SMOKE: música %s  intensidad=%.2f" % [Music.current, Music.shown])
	# SUPERNOVA: tres power-ups al máximo
	for sl in ["SPEED", "MISSILE", "FORCE"]:
		if not player.slot_banned(sl):
			player.levels[sl] = player.slot_cap(sl)
	var wslot := "LASER" if not player.slot_banned("LASER") else "RIPPLE"
	player.weapon = wslot.to_lower()
	player.levels[wslot] = player.slot_cap(wslot) - 1
	player.apply_power(wslot)
	var before_lv: Dictionary = player.levels.duplicate()
	print("SMOKE: supernova activa=%s (%d al máximo)" % [player.nova > 0.0, player.maxed_count()])
	await get_tree().create_timer(10.6).timeout
	print("SMOKE: supernova terminada=%s, niveles %s -> %s" % [player.nova <= 0.0, before_lv, player.levels])
	# salto al hiperespacio
	print("SMOKE: hiperespacio")
	await _hyperspace_jump()
	print("SMOKE OK")
	get_tree().quit()


# ===================================================================== presentación
func _open_title() -> void:
	level_token += 1
	state = "title"
	Music.play_title()
	title_sel = 0
	title_t = 0.0
	show_ranking = false
	_clear_entities()
	lunar.stop()
	for p in [player, player2]:
		p.alive = false
		p.visible = false
		p.set_buggy(false)
	var menu_bg: Dictionary = LevelGen.THEMES[3].duplicate()
	menu_bg["seed"] = run_seed
	fwd = Vector2.RIGHT
	side = Vector2.DOWN
	bg.setup(menu_bg, fwd)
	bg.speed = 90.0
	RenderingServer.set_default_clear_color(Color("0e0f1a"))
	hud.banner("", 0.0)
	hud.title_intro()
	# naves de todas las facciones cruzando la pantalla
	title_ships.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = run_seed
	var keys: Array = SpriteGen.FACTIONS.keys()
	for k in 7:
		var fk: String = keys[rng.randi() % keys.size()]
		var tex: Texture2D = SpriteGen.faction_side(rng, fk, "light" if rng.randf() < 0.6 else "heavy", 18, 12)
		title_ships.append([tex, Vector2(rng.randf_range(-40.0, 360.0), rng.randf_range(150.0, 215.0)),
			rng.randf_range(40.0, 110.0)])


func _update_title(delta: float) -> void:
	title_t += delta
	for s in title_ships:
		var p: Vector2 = s[1]
		var v: float = s[2]
		p.x += v * delta
		p.y += sin(title_t * 2.0 + p.x * 0.02) * 6.0 * delta
		if p.x > 360.0:
			p.x = -40.0
		elif p.x < -40.0:
			p.x = 360.0
		s[1] = p
	# de vez en cuando, una explosión lejana (pura decoración)
	if randf() < delta * 0.5:
		spawn_explosion(Vector2(randf_range(20.0, 300.0), randf_range(140.0, 215.0)), randf_range(0.6, 1.4))
	if title_t < 0.8:
		return
	# modo demostración: alterna presentación y ranking si nadie toca nada
	if int(title_t) % 16 >= 10 and title_t > 10.0:
		show_ranking = true
	elif title_t > 10.0:
		show_ranking = false
	if Input.is_action_just_pressed("move_up") or Input.is_action_just_pressed("move_down"):
		var n_items := TITLE_ITEMS.size()
		title_sel = (title_sel + (n_items - 1 if Input.is_action_just_pressed("move_up") else 1)) % n_items
		title_t = 1.0
		show_ranking = false
		Sfx.play("select", -6.0, 1.0, 0.0)
	elif Input.is_action_just_pressed("fire") or Input.is_action_just_pressed("pause"):
		if show_ranking:
			show_ranking = false
			title_t = 1.0
			return
		if title_sel <= 1:
			coop = title_sel == 1
			Sfx.play("explode_big", -4.0, 1.0, 0.0)
			Juice.flash(Color(1, 1, 1, 0.7), 0.3)
			Juice.shake(0.5)
			_open_select()
		elif title_sel == 3:
			_open_options()
		elif title_sel == 4:
			_open_about()
		else:
			show_ranking = true
			title_t = 1.0
			Sfx.play("select", -6.0, 1.2, 0.0)


# ===================================================================== opciones
func _apply_volumes() -> void:
	for pair in [["Music", "music_vol"], ["SFX", "sfx_vol"]]:
		var idx := AudioServer.get_bus_index(pair[0])
		if idx == -1:
			continue
		var v: float = clampf(float(save_d.get(pair[1], 8)), 0.0, 10.0)
		AudioServer.set_bus_mute(idx, v <= 0.0)
		AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(v, 0.01) / 10.0))


func _open_options() -> void:
	state = "options"
	opt_sel = 0
	Sfx.play("select", -6.0, 1.2, 0.0)


func _back_to_title() -> void:
	state = "title"
	title_t = 1.0
	show_ranking = false
	Sfx.play("select", -6.0, 0.8, 0.0)


func _update_options() -> void:
	var rows := 5
	if Input.is_action_just_pressed("move_up") or Input.is_action_just_pressed("move_down"):
		opt_sel = (opt_sel + (rows - 1 if Input.is_action_just_pressed("move_up") else 1)) % rows
		Sfx.play("select", -6.0, 1.0, 0.0)
	var dir := 0
	if Input.is_action_just_pressed("move_left"):
		dir = -1
	elif Input.is_action_just_pressed("move_right"):
		dir = 1
	var key := "music_vol" if opt_sel == 0 else ("sfx_vol" if opt_sel == 1 else "")
	if key != "" and dir != 0:
		save_d[key] = clampi(int(save_d.get(key, 8)) + dir, 0, 10)
		_apply_volumes()
		Sfx.play("capsule" if key == "sfx_vol" else "select", -4.0, 1.0, 0.0)
	var confirm := Input.is_action_just_pressed("fire") or Input.is_action_just_pressed("pause")
	if opt_sel == 2 and (confirm or dir != 0):
		if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		else:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	if opt_sel == 3 and (confirm or dir != 0):
		Lang.set_lang("es" if Lang.is_en() else "en")
		save_d["lang"] = Lang.lang
		Sfx.play("select", -4.0, 1.2, 0.0)
	if (opt_sel == 4 and confirm) or Input.is_action_just_pressed("power"):
		SaveData.save(save_d)
		_back_to_title()


func _open_about() -> void:
	state = "about"
	about_page = "main"
	about_sel = 0
	Sfx.play("select", -6.0, 1.2, 0.0)


func _update_about() -> void:
	var items: Array = ABOUT_PAGES[about_page]
	if Input.is_action_just_pressed("move_up") or Input.is_action_just_pressed("move_down"):
		about_sel = (about_sel + (items.size() - 1 if Input.is_action_just_pressed("move_up") else 1)) % items.size()
		Sfx.play("select", -6.0, 1.0, 0.0)
	var back := Input.is_action_just_pressed("power")
	if Input.is_action_just_pressed("fire") or Input.is_action_just_pressed("pause"):
		var item: String = items[about_sel]
		match item:
			"CÓMPRAME UNA CERVEZA":
				about_page = "beer"
				about_sel = 0
				Sfx.play("powerup", -6.0, 1.0, 0.0)
			"BUZÓN DE SUGERENCIAS":
				about_page = "mail"
				about_sel = 0
				Sfx.play("select", -6.0, 1.2, 0.0)
			"CÓDIGO FUENTE":
				OS.shell_open(URL_SOURCE)
			"ABRIR MERCADO PAGO":
				OS.shell_open(URL_MP)
			"ABRIR PAYPAL":
				OS.shell_open(URL_PAYPAL)
			"ESCRIBIR EN GITHUB":
				OS.shell_open(URL_ISSUE)
			"ENVIAR UN CORREO":
				OS.shell_open(URL_MAIL)
			"VOLVER":
				back = true
	if back:
		if about_page == "main":
			_back_to_title()
		else:
			about_sel = ABOUT_PAGES["main"].find("CÓMPRAME UNA CERVEZA" if about_page == "beer" else "BUZÓN DE SUGERENCIAS")
			about_page = "main"
			Sfx.play("select", -6.0, 0.8, 0.0)


# ===================================================================== ranking
func _finish_run() -> void:
	new_rank = -1
	new_unlocks = []
	select_t = 0.0
	if SaveData.qualifies(save_d, score):
		state = "name_entry"
		var last: String = save_d.get("last_name", "AAA")
		for i in 3:
			var ch := last.substr(i, 1) if i < last.length() else "A"
			entry_letters[i] = maxi(0, SaveData.NAME_CHARS.find(ch))
		entry_pos = 0
		Sfx.play("stage_clear", -3.0, 1.0, 0.0)
	else:
		state = "ranking"


func entry_name() -> String:
	var s := ""
	for i in 3:
		s += SaveData.NAME_CHARS[int(entry_letters[i])]
	return s


func _update_name_entry(delta: float) -> void:
	select_t += delta
	if select_t < 0.4:
		return
	var n := SaveData.NAME_CHARS.length()
	if Input.is_action_just_pressed("move_up"):
		entry_letters[entry_pos] = (int(entry_letters[entry_pos]) + 1) % n
		Sfx.play("select", -8.0, 1.2, 0.0)
	elif Input.is_action_just_pressed("move_down"):
		entry_letters[entry_pos] = (int(entry_letters[entry_pos]) + n - 1) % n
		Sfx.play("select", -8.0, 1.0, 0.0)
	elif Input.is_action_just_pressed("move_left"):
		entry_pos = maxi(0, entry_pos - 1)
	elif Input.is_action_just_pressed("move_right"):
		entry_pos = mini(2, entry_pos + 1)
	elif Input.is_action_just_pressed("fire"):
		if entry_pos < 2:
			entry_pos += 1
			Sfx.play("capsule", -8.0, 1.0, 0.0)
			return
		var fk: String = player.model.get("faction_key", "dominio")
		var entry := {
			"name": entry_name(), "score": score,
			"faction": "COOPERATIVO" if coop else SpriteGen.FACTIONS[fk]["short"], "sector": level_idx + 1,
		}
		var res: Array = SaveData.add_entry(save_d, entry)
		new_rank = res[0]
		new_unlocks = res[1]
		state = "ranking"
		select_t = 0.0
		Sfx.play("powerup", -2.0, 1.0, 0.0)
		Juice.flash(Color(1, 1, 1, 0.4), 0.2)


# ===================================================================== selección: facción → nave
func _open_select() -> void:
	level_token += 1
	state = "select"
	select_phase = "faction"
	_clear_entities()
	for p in [player, player2]:
		p.alive = false
		p.visible = false
	select_player = 1
	player.prefix = "p1_" if coop else ""
	faction_keys = SpriteGen.FACTIONS.keys()
	faction_icons.clear()
	for fk in faction_keys:
		faction_icons[fk] = SpriteGen.faction_icon(run_seed, fk)
	faction_idx = clampi(faction_idx, 0, faction_keys.size() - 1)
	show_ranking = false
	select_t = 0.0
	var menu_bg: Dictionary = LevelGen.THEMES[3].duplicate()   # espacio
	menu_bg["seed"] = run_seed
	fwd = Vector2.UP
	side = Vector2.RIGHT
	bg.setup(menu_bg, fwd)
	RenderingServer.set_default_clear_color(Color("0e0f1a"))
	hud.banner("", 0.0)


func chosen_faction() -> String:
	return faction_keys[faction_idx]


func _update_select(delta: float) -> void:
	select_t += delta
	if select_t < 0.3:
		return   # evita que el disparo de "reintentar" confirme sin querer
	if select_phase == "faction":
		if show_ranking and not (Input.is_action_just_pressed("power") or Input.is_action_just_pressed("fire")):
			return
		var n := faction_keys.size()
		var moved := false
		if Input.is_action_just_pressed("move_left"):
			faction_idx = (faction_idx + n - 1) % n
			moved = true
		elif Input.is_action_just_pressed("move_right"):
			faction_idx = (faction_idx + 1) % n
			moved = true
		elif Input.is_action_just_pressed("move_up") or Input.is_action_just_pressed("move_down"):
			faction_idx = (faction_idx + 4) % n
			moved = true
		elif Input.is_action_just_pressed("power"):
			show_ranking = not show_ranking
			Sfx.play("select", -6.0, 1.2, 0.0)
			return
		elif Input.is_action_just_pressed("fire"):
			if show_ranking:
				show_ranking = false
				return
			select_phase = "ship"
			select_idx = 1
			models = SpriteGen.player_models(run_seed, chosen_faction())
			Sfx.play("capsule", -3.0, 1.0, 0.0)
			Juice.flash(Color(1, 1, 1, 0.3), 0.15)
			select_t = 0.15
		if moved:
			Sfx.play("select", -6.0, 1.0, 0.0)
			hud.pop_meter()
		return

	# fase "ship"
	if Input.is_action_just_pressed("move_left"):
		select_idx = (select_idx + 2) % 3
		Sfx.play("select", -6.0, 1.0, 0.0)
		hud.pop_meter()
	elif Input.is_action_just_pressed("move_right"):
		select_idx = (select_idx + 1) % 3
		Sfx.play("select", -6.0, 1.0, 0.0)
		hud.pop_meter()
	elif Input.is_action_just_pressed("pause"):
		select_phase = "faction"   # volver a elegir facción
		Sfx.play("select", -6.0, 0.7, 0.0)
	elif Input.is_action_just_pressed("power"):
		run_seed = randi_range(1, 99999)   # otras 3 naves de la misma facción
		models = SpriteGen.player_models(run_seed, chosen_faction())
		Sfx.play("capsule", -4.0, 0.8, 0.0)
		Juice.flash(Color(0.45, 0.94, 0.97, 0.25), 0.15)
	elif Input.is_action_just_pressed("fire"):
		var m: Dictionary = models[select_idx].duplicate(true)
		var who = current_selector()
		if SaveData.is_unlocked(save_d, "LEYENDA"):
			_add_bonus_perk(m)
		who.set_model(m)
		who.lives = maxi(1, 3 + int(who.fmods.get("lives", 0)))
		_apply_unlocks(who)
		Sfx.play("powerup", -2.0, 1.0, 0.0)
		Juice.flash(Color(1, 1, 1, 0.5), 0.25)
		Juice.shake(0.3)
		if coop and select_player == 1:
			# ahora elige el jugador 2
			select_player = 2
			select_phase = "faction"
			select_t = 0.0
			return
		_begin_run()


func _begin_run() -> void:
	if coop:
		# vidas del equipo: promedio de las iniciales de cada nave + 2 (máx. 6)
		team_lives = clampi(int(round((player.lives + player2.lives) / 2.0)) + 2, 3, MAX_TEAM_LIVES)
	start_level(0)
	for p in players():
		p.out = false
		p.respawn(p.position)


## Vidas a mostrar: las del equipo en cooperativo, las del jugador en solitario.
func shown_lives() -> int:
	return team_lives if coop else int(player.lives)


## Cooperativo: si el equipo tiene vidas, los jugadores que estaban fuera vuelven.
func _revive_out_players() -> void:
	for p in players():
		if p.out and team_lives > 0 and state in ["play", "boss", "boss_warning", "escape"]:
			team_lives -= 1
			p.out = false
			p.respawn(_spawn_point(p))
			hud.banner("¡J%d VUELVE AL COMBATE!" % p.pid, 1.4)


## Beneficios desbloqueados por récords anteriores (se aplican al iniciar la partida).
func _apply_unlocks(p) -> void:
	if SaveData.is_unlocked(save_d, "VETERANO"):
		p.lives += 1
	p.lives = mini(p.lives, 4)   # nunca empezar con más de 4
	if SaveData.is_unlocked(save_d, "AS"):
		p.fmods["shield_bonus"] = float(p.fmods.get("shield_bonus", 0.0)) + 1.0
	magnet_radius = 110.0 if SaveData.is_unlocked(save_d, "IMÁN") else 56.0
	chain_bonus = 1 if SaveData.is_unlocked(save_d, "ÉLITE") else 0


func _add_bonus_perk(m: Dictionary) -> void:
	var fk: String = m["faction_key"]
	var banned: Array = SpriteGen.FACTIONS[fk]["player"]["mods"].get("banned", [])
	var perks: Array = m["perks"]
	var have := []
	for p in perks:
		have.append(p[0])
	var pool := []
	for sl in SpriteGen.SLOTS:
		if banned.has(sl) or have.has(sl):
			continue
		if (sl == "RIPPLE" and have.has("LASER")) or (sl == "LASER" and have.has("RIPPLE")):
			continue
		pool.append(sl)
	if not pool.is_empty():
		perks.append([pool[randi() % pool.size()], 1])
	m["perks"] = perks


func start_level(i: int) -> void:
	level_token += 1
	level_idx = i
	var n_levels := LevelGen.count()
	loop = i / n_levels
	var rf: Array = SpriteGen.run_factions(run_seed + loop * 1000)
	var mine: Array = []
	for p in players():
		mine.append(p.model.get("faction_key", ""))
	rf = rf.filter(func(k): return not mine.has(k))   # tu facción nunca es enemiga
	level = LevelGen.generate(i % n_levels, run_seed * 10 + i, loop, rf)
	enemy_textures = SpriteGen.make_set(level)
	if level["dir"] == "h":
		fwd = Vector2.RIGHT
		side = Vector2.DOWN
	else:
		fwd = Vector2.UP
		side = Vector2.RIGHT
	scroll_speed = level["scroll"]
	_clear_entities()
	Music.play_level(str(level.get("faction", "")))
	bg.forks = true
	bg.fork_k = 1.0
	bg.exit_wu = INF
	bg.setup(level, fwd)
	RenderingServer.set_default_clear_color(Color(level.get("bg_color", "1a1c2c")))
	if is_lunar():
		lunar.setup(level, run_seed * 10 + i)
	else:
		lunar.stop()
	_place_players()
	level_time = -3.0
	event_i = 0
	state = "play"
	boss = null
	squads.clear()
	var title: String = level["name"]
	if loop > 0:
		title += "  (VUELTA %d)" % (loop + 1)
	var fk: String = level.get("faction", "dominio")
	var fname: String = "TODAS LAS FLOTAS" if fk == "mixta" else "FLOTA " + str(SpriteGen.FACTIONS[fk]["name"])
	if is_lunar():
		var hint := "J1 MANEJA · J2 VUELA" if coop else "SALTÁ CON ARRIBA o C"
		hud.banner(title, 3.2, false, "PATRULLA LUNAR  ·  %s  ·  %s" % [hint, fname])
	else:
		hud.banner(title, 2.8, false, "%s  ·  SEMILLA %d" % [fname, run_seed])


func _clear_entities() -> void:
	for arr in [enemies, pbullets, ebullets, pickups]:
		for n in arr:
			if is_instance_valid(n):
				n.queue_free()
		arr.clear()
	for fx in layer_fx.get_children():
		fx.queue_free()


# ===================================================================== geometría
## Largo del eje de avance y del eje lateral del área de juego.
func along_len() -> float:
	return W if fwd.x != 0.0 else PLAY_BOTTOM


func lat_len() -> float:
	return PLAY_BOTTOM if fwd.x != 0.0 else W


func play_center() -> Vector2:
	return Vector2(W * 0.5, PLAY_BOTTOM * 0.5)


## Punto en el carril `lat` (0..1) a `depth` píxeles del borde por donde entran
## los enemigos (depth negativo = fuera de pantalla).
func lane_point(lat: float, depth: float) -> Vector2:
	return play_center() + fwd * (along_len() * 0.5 - depth) + side * (lat - 0.5) * lat_len()


func depth_of(p: Vector2) -> float:
	return along_len() * 0.5 - (p - play_center()).dot(fwd)


# ===================================================================== jugadores
func players() -> Array:
	return [player, player2] if coop else [player]


## El jugador vivo más cercano a pos (para que los enemigos apunten y los objetos vuelen).
func target_player(pos: Vector2):
	var best = player
	var best_d := INF
	for p in players():
		if p.alive and not p.out:
			var d: float = pos.distance_squared_to(p.position)
			if d < best_d:
				best_d = d
				best = p
	return best


func all_out() -> bool:
	for p in players():
		if not p.out:
			return false
	return true


func current_selector():
	return player2 if select_player == 2 else player


## Ubica a los jugadores al empezar un sector. Etapa lunar en cooperativo:
## el jugador 1 maneja el vehículo y el jugador 2 vuela (al estilo de los clásicos con jeep y helicóptero).
func _place_players() -> void:
	var ps := players()
	for i in ps.size():
		var p = ps[i]
		p.set_forward(fwd)
		var lat := 0.5 if ps.size() == 1 else (0.38 if i == 0 else 0.62)
		p.position = lane_point(lat, along_len() - 40.0)
		if is_lunar() and i == 0:
			p.position = Vector2(92, 150)
			p.set_buggy(true)
		elif is_lunar():
			p.position = Vector2(70, 90)
			p.set_buggy(false)
		else:
			p.set_buggy(false)


func _spawn_point(p) -> Vector2:
	if is_lunar():
		return Vector2(92, 150) if p.buggy else Vector2(70, 90)
	var lat := 0.5
	if coop:
		lat = 0.38 if p.pid == 1 else 0.62
	return lane_point(lat, along_len() - 40.0)


## Etapa lunar (vehículo terrestre).
func is_lunar() -> bool:
	return level.get("mode", "") == "buggy"


func on_checkpoint(letter: String) -> void:
	var bonus: int = 1000 * (int(lunar.checkpoint) + 1)
	add_score(bonus)
	hud.banner("PUNTO DE CONTROL  +%d" % bonus, 1.4)
	Sfx.play("capsule", -3.0, 0.9, 0.0)


func lunar_finished() -> void:
	_start_boss()


func spawn_lunar_squad(lat: float) -> void:
	_spawn_squad({"kind": "drone", "pattern": "sine", "count": 5, "lat": lat, "gap": 0.2,
		"capsule": true, "params": {"amp": 18.0, "freq": 2.0}})


## true en sectores horizontales: las naves se dibujan de perfil.
func side_view() -> bool:
	return fwd.x != 0.0


## Coordenada lateral (y en sectores horizontales, x en verticales), la misma que usan las paredes.
func lat_of(p: Vector2) -> float:
	return p.dot(side)


func with_lat(p: Vector2, lat: float) -> Vector2:
	return p - side * p.dot(side) + side * lat


func on_screen(p: Vector2, margin: float) -> bool:
	return p.x > -margin and p.y > -margin and p.x < W + margin and p.y < H + margin


func slot_name(i: int) -> String:
	return POWER_SLOTS[i]


func multiplier() -> int:
	return 1 + chain / 5 + chain_bonus


func nearest_enemy(p: Vector2):
	var best = null
	var best_d := INF
	for e in enemies:
		if not is_instance_valid(e) or e.dead or not e.active:
			continue
		var d: float = p.distance_squared_to(e.position)
		if d < best_d:
			best_d = d
			best = e
	return best


# ===================================================================== bucle
func _process(delta: float) -> void:
	if state == "title":
		_update_title(delta)
		return
	if state == "select":
		_update_select(delta)
		return
	if state == "options":
		_update_options()
		return
	if state == "about":
		_update_about()
		return
	if Input.is_action_just_pressed("pause") and not (state in ["gameover", "name_entry", "ranking", "title"]):
		get_tree().paused = not get_tree().paused
		Sfx.play("select", -6.0, 0.8)
	if get_tree().paused:
		return
	# la música del jefe se intensifica con el daño que le causás
	if boss != null and is_instance_valid(boss) and state == "boss":
		Music.set_intensity(1.0 - boss.hp / boss.max_hp)
	# si no queda nadie vivo (muerte en solitario o ambos caídos) se calla el ritmo hasta reaparecer
	var anyone := false
	for p in players():
		if p.alive:
			anyone = true
	Music.set_calm(not anyone)

	if state == "name_entry":
		_update_name_entry(delta)
		return
	if state == "ranking":
		select_t += delta
		if select_t > 0.8 and Input.is_action_just_pressed("fire"):
			new_game()   # vuelve a la presentación
		return

	_update_level(delta)

	for p in players():
		if p.alive and Input.is_action_just_pressed(p.act("power")):
			_activate_power(p)

	_cleanup()      # primero: sacar de las listas lo que ya fue liberado
	_collisions()

	if chain_timer > 0.0:
		chain_timer -= delta
		if chain_timer <= 0.0:
			chain = 0
	if gem_timer > 0.0:
		gem_timer -= delta
		if gem_timer <= 0.0:
			gem_pitch = 1.0

	# contador de puntaje "rodante"
	shown_score = minf(float(score), shown_score + maxf(30.0, (score - shown_score) * 8.0) * delta)


func _update_level(delta: float) -> void:
	if state != "play" and state != "boss":
		return
	if is_lunar():
		bg.speed = scroll_speed * 0.35
		return
	level_time += delta
	var events: Array = level["events"]
	while event_i < events.size() and float(events[event_i][0]) <= level_time:
		_run_event(events[event_i])
		event_i += 1


func _run_event(ev: Array) -> void:
	var type: String = ev[1]
	var d: Dictionary = ev[2] if ev.size() > 2 else {}
	match type:
		"squad":
			_spawn_squad(d)
		"line":
			var count: int = d.get("count", 5)
			var sid := _new_squad(count, d.get("capsule", false))
			var a: float = d.get("from", 0.15)
			var b: float = d.get("to", 0.85)
			for i in count:
				_spawn_def(d, lerpf(a, b, float(i) / maxf(1.0, count - 1.0)), sid, false)
		"single":
			_spawn_def(d, float(d.get("lat", 0.5)), -1, d.get("capsule", false))
		"wallunit":
			_spawn_wall_unit(d)
		"blockwall":
			_spawn_block_wall(d)
		"boss":
			_start_boss()
		"text":
			hud.banner(d.get("text", ""), d.get("time", 2.0), d.get("alert", false))


## Torreta o tanque que aparece pegado a la pared (arriba/izquierda = edge 0, abajo/derecha = 1).
func _spawn_wall_unit(d: Dictionary) -> void:
	if not bg.has_walls:
		return
	var e: int = d.get("edge", 1)
	var pos := lane_point(0.5, -14.0)
	var lim: Vector2 = bg.lateral_limits(pos)
	pos = with_lat(pos, lim.x if e == 0 else lim.y)
	var params := {"edge": e, "drive": float(d.get("drive", 0.0)), "hp_mul": 1.0 + loop * 0.5}
	spawn_enemy(d["kind"], "wall", pos, params, -1, false)


## Estación final: una columna de bloques que cierra el túnel (hay que abrirse paso a tiros).
func _spawn_block_wall(d: Dictionary) -> void:
	if not bg.has_walls:
		return
	var layers: int = d.get("layers", 1)
	for col in layers:
		var pos := lane_point(0.5, -10.0 - col * 12.0)
		var lim: Vector2 = bg.lateral_limits(pos)
		var lat := lim.x + 6.0
		var gap_at := -1.0
		if d.get("gap", false):
			gap_at = randf_range(lim.x + 20.0, lim.y - 20.0)
		while lat < lim.y - 4.0:
			if gap_at < 0.0 or absf(lat - gap_at) > 12.0:
				spawn_enemy("block", "ground", with_lat(pos, lat), {"hp_mul": 1.0 + loop * 0.5}, -1, false)
			lat += 12.0


func _new_squad(count: int, capsule: bool) -> int:
	_squad_counter += 1
	squads[_squad_counter] = {"left": count, "escaped": false, "capsule": capsule}
	return _squad_counter


func _spawn_squad(d: Dictionary) -> void:
	var tok := level_token
	var count: int = d.get("count", 5)
	var sid := _new_squad(count, d.get("capsule", false))
	var gap: float = d.get("gap", 0.25)
	for i in count:
		if tok != level_token or state == "gameover":
			return
		_spawn_def(d, float(d.get("lat", 0.5)), sid, false)
		await get_tree().create_timer(gap, false).timeout


func _spawn_def(d: Dictionary, lat: float, sid: int, capsule: bool) -> void:
	var params: Dictionary = d.get("params", {}).duplicate()
	var pattern: String = d.get("pattern", "straight")
	if pattern == "swoop" and not params.has("turn"):
		params["turn"] = -1.0 if lat < 0.5 else 1.0
	params["hp_mul"] = 1.0 + loop * 0.5
	var kind: String = d["kind"]
	var margin := 30.0 if kind == "carrier" or kind == "transport" else 12.0
	var pos := lane_point(lat, -margin)
	if kind == "groundtank":
		# los tanques sólo aparecen sobre piso firme (nunca sobre un hueco al vacío)
		var found := false
		for k in 9:
			var off := (k + 1) / 2 * 0.06 * (1.0 if k % 2 == 0 else -1.0)
			var cand := lane_point(clampf(lat + off, 0.05, 0.95), -margin)
			if bg.is_solid(cand) and bg.is_solid(cand + side * 6.0) and bg.is_solid(cand - side * 6.0):
				pos = cand
				found = true
				break
		if not found:
			return
	if bg.has_walls:
		# nunca aparecer dentro de una pared
		var lim: Vector2 = bg.lateral_limits(pos)
		var r := 16.0 if kind == "carrier" or kind == "transport" else 10.0
		pos = with_lat(pos, clampf(lat_of(pos), lim.x + r, lim.y - r))
	spawn_enemy(kind, pattern, pos, params, sid, capsule)


func spawn_enemy(kind: String, pattern: String, pos: Vector2, params: Dictionary, sid: int, capsule: bool):
	var e = Enemy.new()
	e.setup(self, kind, pattern, pos, fwd, params)
	e.squad_id = sid
	e.drops_capsule = capsule
	layer_enemies.add_child(e)
	enemies.append(e)
	return e


func spawn_player_bullet(kind: String, pos: Vector2, vel: Vector2, mods := {}) -> void:
	var b = Bullet.new()
	b.setup(self, kind, pos, vel, mods)
	layer_pbullets.add_child(b)
	pbullets.append(b)


func spawn_enemy_bullet(pos: Vector2, vel: Vector2, mods := {}) -> void:
	if ebullets.size() > 400 or state == "boss_dead":
		return
	var b = Bullet.new()
	b.setup(self, "enemy", pos, vel, mods)
	layer_ebullets.add_child(b)
	ebullets.append(b)


func spawn_explosion(pos: Vector2, power: float, mode := "full") -> void:
	if layer_fx.get_child_count() > 260 and mode != "full":
		return   # tope de seguridad para el rendimiento
	var x = Explosion.new()
	x.setup(pos, power, -fwd * scroll_speed * 0.5, mode)
	layer_fx.add_child(x)


func spawn_popup(pos: Vector2, text: String, color: Color, font_size := 8) -> void:
	var p = ScorePopup.new()
	p.setup(pos, text, color, font_size)
	layer_fx.add_child(p)


func spawn_pickup(kind: String, pos: Vector2, vel := Vector2.ZERO) -> void:
	var p = Pickup.new()
	p.setup(self, kind, pos, vel)
	layer_pickups.add_child(p)
	pickups.append(p)


# ===================================================================== colisiones
func _collisions() -> void:
	if is_lunar() and lunar.active:
		for b in ebullets:
			if not is_instance_valid(b) or b.dead:
				continue
			var bp2: Vector2 = b.position
			var gy: float = lunar.ground_y(bp2.x)
			if gy < 1.0e8 and bp2.y >= gy - 1.0:
				if b.bomb:
					spawn_explosion(Vector2(bp2.x, gy), 0.9)
					Sfx.play("explode_small", -10.0, 0.8, 0.1)
					Juice.shake(0.06)
					# el cráter sólo se abre adelante del vehículo (si no, sería injusto)
					if bp2.x > float(player.position.x) + 30.0:
						lunar.make_crater(bp2.x)
				else:
					spawn_explosion(bp2, 0.2, "sparks")
				b.kill()
	# los disparos chocan contra las paredes procedurales (con chispas)
	if bg.has_walls:
		for b in pbullets:
			if not is_instance_valid(b) or b.dead:
				continue
			var bp: Vector2 = b.position
			var lim: Vector2 = bg.lateral_limits(bp)
			var latv := bp.y if fwd.x != 0.0 else bp.x
			if latv < lim.x or latv > lim.y:
				spawn_explosion(bp, 0.25, "sparks")
				b.kill()
		for b in ebullets:
			if not is_instance_valid(b) or b.dead:
				continue
			var ebp: Vector2 = b.position
			var elim: Vector2 = bg.lateral_limits(ebp)
			var elat := lat_of(ebp)
			if elat < elim.x - 2.0 or elat > elim.y + 2.0:
				spawn_explosion(ebp, 0.15, "sparks")
				b.kill()
	for b in pbullets:
		if not is_instance_valid(b) or b.dead:
			continue
		for e in enemies:
			if not is_instance_valid(e) or e.dead or not e.active:
				continue
			var rr: float = b.radius + e.radius
			var epos: Vector2 = e.position
			var hit := false
			if b.length > 0.0:
				var seg: Array = b.segment()
				var cp := Geometry2D.get_closest_point_to_segment(epos, seg[0], seg[1])
				hit = cp.distance_squared_to(epos) < rr * rr
			else:
				var bpos: Vector2 = b.position
				hit = bpos.distance_squared_to(epos) < rr * rr
			if not hit:
				continue
			if b.pierce:
				var id: int = e.get_instance_id()
				if b.hit_ids.has(id):
					continue
				b.hit_ids[id] = true
			e.take_hit(b.damage, b.position)
			if b.splash > 0.0:
				_splash(b.position, b.splash, b.damage)
			if not b.pierce:
				b.kill()
				break

	for p in players():
		_player_collisions(p)


func _player_collisions(p) -> void:
	if not p.alive:
		return
	var ppos: Vector2 = p.position
	for b in ebullets:
		if not is_instance_valid(b) or b.dead:
			continue
		var r2: float = b.radius + p.radius
		if ppos.distance_squared_to(b.position) < r2 * r2:
			b.kill()
			p.hit()
			if not p.alive:
				return
	for e in enemies:
		if not is_instance_valid(e) or e.dead or not e.active:
			continue
		var r3: float = e.radius * 0.8 + 4.0
		if ppos.distance_squared_to(e.position) < r3 * r3:
			p.hit()
			if e.size_class <= 1:
				e.take_hit(999.0, ppos)
			if not p.alive:
				return
	for pk in pickups:
		if not is_instance_valid(pk) or pk.dead:
			continue
		var r4: float = pk.radius + 8.0
		if ppos.distance_squared_to(pk.position) < r4 * r4:
			_collect(pk, p)


## Daño en área (misiles nivel 4)
func _splash(pos: Vector2, r: float, dmg: float) -> void:
	spawn_explosion(pos, 0.9)
	Sfx.play("explode_small", -10.0, 1.3, 0.1)
	Juice.shake(0.08)
	for e in enemies:
		if not is_instance_valid(e) or e.dead or not e.active:
			continue
		var ep: Vector2 = e.position
		if ep.distance_to(pos) < r + e.radius:
			e.take_hit(dmg * 0.6, ep)


## Onda expansiva del escudo nivel 4: borra balas cercanas (→ gemas) y daña enemigos.
func shockwave(pos: Vector2, r: float) -> void:
	spawn_explosion(pos, 1.6)
	Sfx.play("explode_med", -4.0, 1.4, 0.0)
	Juice.flash(Color(1.0, 0.8, 0.46, 0.3), 0.15)
	Juice.shake(0.4)
	for b in ebullets:
		if not is_instance_valid(b) or b.dead:
			continue
		var bp: Vector2 = b.position
		if bp.distance_to(pos) < r:
			spawn_pickup("gem", bp, (bp - pos).normalized() * 60.0)
			b.kill()
	for e in enemies:
		if not is_instance_valid(e) or e.dead or not e.active:
			continue
		var ep: Vector2 = e.position
		if ep.distance_to(pos) < r:
			e.take_hit(4.0, ep)


func _cleanup() -> void:
	enemies = enemies.filter(func(x): return is_instance_valid(x) and not x.dead)
	pbullets = pbullets.filter(func(x): return is_instance_valid(x) and not x.dead)
	ebullets = ebullets.filter(func(x): return is_instance_valid(x) and not x.dead)
	pickups = pickups.filter(func(x): return is_instance_valid(x) and not x.dead)


# ===================================================================== eventos de juego
func on_enemy_hit(e, at: Vector2) -> void:
	spawn_explosion(at, 0.3, "sparks")
	var pitch: float = 1.25 - 0.35 * (1.0 - e.hp / e.max_hp) if e.size_class == 4 else 1.0
	Sfx.play("hit", -9.0 if e.size_class >= 2 else -14.0, pitch, 0.1)
	if e.size_class == 4:
		hud.boss_hit = 1.0


func on_enemy_killed(e) -> void:
	chain += 1
	chain_timer = 1.3
	if chain >= 2:
		hud.pop_chain()
	var pts: int = e.score_value * multiplier()
	add_score(pts)
	var pos: Vector2 = e.position
	var col := Color("f4f4f4")
	if chain >= 20:
		col = Color("73eff7")
	elif chain >= 10:
		col = Color("ffcd75")
	spawn_popup(pos, str(pts), col, 8 if e.size_class < 3 else 16)

	# el tono de la explosión sube con la cadena (como las notas en Peggle)
	var pitch_up := 1.0 + minf(chain, 25) * 0.014
	if e.kind == "block":
		spawn_explosion(pos, 0.6)
		Sfx.play("explode_small", -12.0, 1.4, 0.15)
		Juice.shake(0.05)
		_squad_kill(e.squad_id, pos)
		return
	match e.size_class:
		1:
			spawn_explosion(pos, 1.0)
			Sfx.play("explode_small", -4.0, pitch_up, 0.12)
			Juice.shake(0.14)
			Juice.hitstop(0.018)
		2:
			spawn_explosion(pos, 1.7)
			Sfx.play("explode_med", -2.0, pitch_up, 0.08)
			Sfx.play_delayed("crackle", 0.12, -10.0)
			Juice.shake(0.3)
			Juice.hitstop(0.045)
			Juice.rumble(0.3, 0.1, 0.12)
		3:
			spawn_explosion(pos, 2.8)
			for i in 3:
				spawn_explosion(pos + Vector2(randf_range(-12, 12), randf_range(-12, 12)), 1.2)
			Sfx.play("explode_big", 0.0, pitch_up, 0.05)
			Sfx.play_delayed("crackle", 0.2, -6.0)
			Sfx.play_delayed("crackle", 0.55, -9.0, 1.1)
			Juice.shake(0.6)
			Juice.hitstop(0.09)
			Juice.flash(Color(1, 1, 1, 0.35), 0.15)
			Juice.rumble(0.6, 0.5, 0.3)

	if e.drops_capsule:
		spawn_pickup("capsule", pos)
	elif e.pattern != "boss" and randf() < POWERDOWN_CHANCE + 0.015 * loop:
		# powerdown al azar: cápsula violeta que quita un nivel de power-up
		spawn_pickup("powerdown", pos, Vector2.from_angle(randf() * TAU) * 30.0)
	if e.kind == "transport":
		# ¡prisionero liberado! (al estilo Terra Force)
		spawn_pickup("option", e.captive_position(), Vector2.from_angle(randf() * TAU) * 50.0)
		hud.banner("¡PRISIONERO LIBERADO!", 1.6)
		Sfx.play_delayed("powerup", 0.15, -2.0, 0.85)
		Juice.flash(Color(0.45, 0.94, 0.97, 0.35), 0.25)
	_squad_kill(e.squad_id, pos)


## Nave enemiga estrellada contra una pared: explota sin dar puntos (pero cuenta para el escuadrón).
var crash_count := 0
const ESCAPE_TIME := 22.0
const EXIT_AT := 4.5               # segundos antes del final en que aparece la boca del túnel
const POWERDOWN_CHANCE := 0.04     # por enemigo destruido (sube un poco en cada vuelta)
var escape_left := 0.0           # choques contra paredes (para pruebas)


func on_enemy_crashed(e) -> void:
	crash_count += 1
	var pos: Vector2 = e.position
	var big: bool = e.size_class >= 2
	spawn_explosion(pos, 1.6 if big else 1.0)
	Sfx.play("explode_med" if big else "explode_small", -6.0, 0.85, 0.1)
	Juice.shake(0.15)
	spawn_popup(pos, "¡CRASH!", Color("94b0c2"))
	if e.kind == "transport":
		spawn_pickup("option", e.captive_position(), Vector2.ZERO)
	_squad_kill(e.squad_id, pos)


func on_enemy_escaped(e) -> void:
	if squads.has(e.squad_id):
		squads[e.squad_id]["escaped"] = true
		squads[e.squad_id]["left"] -= 1


func _squad_kill(sid: int, pos: Vector2) -> void:
	if not squads.has(sid):
		return
	var s: Dictionary = squads[sid]
	s["left"] -= 1
	if s["left"] <= 0:
		if s["capsule"] and not s["escaped"]:
			spawn_pickup("capsule", pos)
			add_score(1000)
			spawn_popup(pos + Vector2(0, -10), "ESCUADRÓN +1000", Color("a7f070"))
			Sfx.play("select", -6.0, 1.5)
		squads.erase(sid)


func on_boss_phase(_b) -> void:
	Sfx.play("explode_med", -2.0, 0.8)
	Juice.shake(0.5)
	Juice.flash(Color(1, 0.3, 0.3, 0.25), 0.2)
	spawn_explosion(_b.position, 2.0)


func on_boss_killed(b) -> void:
	if level.get("bg", "") == "station":
		Music.set_intensity(1.0)   # la huida por los túneles, a todo volumen
		_station_destroyed(b)
		return
	Music.boss_end()
	state = "boss_dead"
	var tok := level_token
	chain += 10
	chain_timer = 3.0
	hud.pop_chain()
	cancel_bullets(true)
	Juice.slowmo(2.0, 0.35)
	var center: Vector2 = b.position
	for i in 12:
		var p := center + Vector2(randf_range(-28, 28), randf_range(-22, 22))
		spawn_explosion(p, randf_range(1.2, 2.2))
		Sfx.play("explode_med", -3.0, randf_range(0.8, 1.1))
		Juice.shake(0.3)
		Juice.rumble(0.4, 0.3, 0.1)
		# ignore_time_scale: la cadena de explosiones no se estira con la cámara lenta
		await get_tree().create_timer(0.15, false, false, true).timeout
		if tok != level_token:
			return
	# el golpe final
	spawn_explosion(center, 5.0)
	for i in 6:
		spawn_explosion(center + Vector2.from_angle(TAU * i / 6.0) * 20.0, 2.0)
	Sfx.play("explode_boss", 0.0, 1.0, 0.0)
	Sfx.play_delayed("crackle", 0.5, -4.0, 0.9)
	Sfx.play_delayed("crackle", 1.1, -7.0, 1.0)
	Sfx.play_delayed("crackle", 1.8, -10.0, 1.15)
	Juice.flash(Color(1, 1, 1, 0.9), 0.6)
	Juice.shake(1.0)
	Juice.hitstop(0.14)
	Juice.rumble(1.0, 1.0, 0.8)
	var pts: int = b.score_value * (loop + 1)
	add_score(pts)
	spawn_popup(center, str(pts), Color("ffcd75"), 16)
	b.queue_free()
	boss = null
	await get_tree().create_timer(2.5, false).timeout
	if tok != level_token:
		return
	state = "clear"
	var bonus := 5000 * (level_idx + 1)
	add_score(bonus)
	hud.banner("SECTOR DESPEJADO  +%d" % bonus, 3.0)
	Sfx.play("stage_clear", -2.0, 1.0, 0.0)
	await get_tree().create_timer(2.6, false).timeout
	if tok != level_token:
		return
	await _hyperspace_jump()
	if tok != level_token:
		return
	start_level(level_idx + 1)


## Final: el reactor colapsa, hay que escapar a toda velocidad por los túneles y la estación explota.
func _station_destroyed(b) -> void:
	state = "boss_dead"
	var tok := level_token
	chain += 10
	chain_timer = 3.0
	cancel_bullets(true)
	Juice.slowmo(1.6, 0.35)
	var center: Vector2 = b.position
	for i in 10:
		spawn_explosion(center + Vector2(randf_range(-26, 26), randf_range(-26, 26)), randf_range(1.2, 2.4))
		Sfx.play("explode_med", -3.0, randf_range(0.7, 1.0))
		Juice.shake(0.35)
		await get_tree().create_timer(0.14, false, false, true).timeout
		if tok != level_token:
			return
	spawn_explosion(center, 5.5)
	Sfx.play("explode_boss", 0.0, 0.85, 0.0)
	Juice.flash(Color(1, 1, 1, 0.9), 0.6)
	Juice.shake(1.0)
	Juice.rumble(1.0, 1.0, 0.8)
	var pts: int = b.score_value * (loop + 1)
	add_score(pts)
	spawn_popup(center, str(pts), Color("ffcd75"), 16)
	b.queue_free()
	boss = null
	await get_tree().create_timer(1.2, false).timeout
	if tok != level_token:
		return
	# ¡a escapar! El túnel se derrumba, todo acelera y llueven escombros. Hay que sobrevivir hasta el final.
	bg.chamber = false
	bg.forks = false        # la huida va por un solo túnel
	state = "escape"
	escape_left = ESCAPE_TIME
	hud.banner("¡EL REACTOR COLAPSA!  ¡ESCAPÁ!", 3.0, true)
	Sfx.play("alarm", -2.0, 1.0, 0.0)
	var base_speed := scroll_speed
	var hazard_cd := 1.0
	var turret_cd := 2.5
	var fx_cd := 0.0
	var quake_cd := 0.6
	while escape_left > 0.0:
		await get_tree().process_frame
		if tok != level_token or state != "escape":
			return            # game over (u otra cosa) durante la huida
		if get_tree().paused:
			continue
		var dt := get_process_delta_time()
		escape_left -= dt
		var k := 1.0 - escape_left / ESCAPE_TIME          # 0 -> 1 a lo largo de la huida
		scroll_speed = base_speed * lerpf(1.6, 2.7, k)
		bg.speed = scroll_speed
		bg.collapse = k
		# explosiones en las paredes (ambiente)
		fx_cd -= dt
		if fx_cd <= 0.0:
			fx_cd = 0.1
			var p := Vector2(randf_range(0.0, W), randf_range(0.0, PLAY_BOTTOM))
			var lim: Vector2 = bg.lateral_limits(p)
			var wall_lat := lim.x - randf_range(0.0, 12.0) if randf() < 0.5 else lim.y + randf_range(0.0, 12.0)
			spawn_explosion(with_lat(p, wall_lat), randf_range(0.8, 2.0))
			if randf() < 0.3:
				Sfx.play("explode_small", -10.0, randf_range(0.6, 1.0))
		# temblores espaciados (antes era uno cada 0,1 s y la pantalla nunca se quedaba quieta)
		quake_cd -= dt
		if quake_cd <= 0.0:
			quake_cd = randf_range(1.2, 2.2) * lerpf(1.0, 0.7, k)
			Juice.shake(0.12 + 0.12 * k)
			Sfx.play("explode_med", -8.0, randf_range(0.5, 0.7), 0.0)
		# a pocos segundos del final aparece adelante la boca del túnel
		if escape_left <= EXIT_AT and bg.exit_wu == INF:
			bg.exit_wu = bg._wu(W + 30.0)
			hud.banner("¡LA SALIDA!", 1.6)
			Sfx.play("powerup", -6.0, 0.8, 0.0)
		if bg.exit_wu < INF:
			continue                 # cerca de la salida ya no aparecen peligros nuevos
		# peligros: cada vez más seguidos
		hazard_cd -= dt
		if hazard_cd <= 0.0:
			hazard_cd = lerpf(1.1, 0.4, k)
			_escape_hazard(k)
		turret_cd -= dt
		if turret_cd <= 0.0:
			turret_cd = lerpf(3.0, 1.6, k)
			_spawn_wall_unit({"kind": "wallgun", "edge": randi() % 2})
	# esperar a que la nave salga del túnel (la boca queda detrás)
	var wait := 0.0
	while wait < 4.0 and bg.exit_u() > _rear_player_x() - 28.0:
		await get_tree().process_frame
		if tok != level_token or state != "escape":
			return
		if get_tree().paused:
			continue
		wait += get_process_delta_time()
	cancel_bullets(true)
	# ¡la estación estalla detrás de la nave!
	await _station_blast(Vector2(clampf(bg.exit_u() - 40.0, 0.0, W), PLAY_BOTTOM * 0.5))
	if tok != level_token:
		return
	bg.collapse = 0.0
	var bonus := 50000 * (loop + 1)
	add_score(bonus)
	state = "clear"
	Music.boss_end()
	var station_name: String = str(level.get("name", ""))
	if station_name.contains("·"):
		station_name = station_name.split("·")[1].strip_edges()
	hud.banner("¡FELICITACIONES!", 4.0, false, "¡Destruiste %s!  ·  +%d" % [station_name, bonus])
	Sfx.play_delayed("stage_clear", 1.0, -2.0, 1.0)
	await get_tree().create_timer(4.2, false).timeout
	if tok != level_token:
		return
	hud.banner("AHORA TODO ES MÁS COMPLICADO", 3.5, true, "NIVEL DE DIFICULTAD %d" % (loop + 2))
	Sfx.play("alarm", -6.0, 0.8, 0.0)
	await get_tree().create_timer(3.2, false).timeout
	if tok != level_token:
		return
	await _hyperspace_jump()
	if tok != level_token:
		return
	start_level(level_idx + 1)   # nueva vuelta, más difícil


## La nave del jugador que va más atrás (para saber si ya salieron todos del túnel).
func _rear_player_x() -> float:
	var x := INF
	for p in players():
		if p.alive:
			x = minf(x, p.position.x if fwd.x != 0.0 else -p.position.y)
	return x if x < INF else W * 0.3


## Gran explosión final de la estación, en la boca del túnel que la nave acaba de dejar atrás:
## anillos de explosiones que crecen, destellos, onda expansiva y un temblor fuerte.
func _station_blast(center: Vector2) -> void:
	Juice.hitstop(0.12)
	Juice.flash(Color(1, 1, 1, 1.0), 0.9)
	Juice.shake(1.0)
	Juice.rumble(1.0, 1.0, 1.4)
	Sfx.play("explode_boss", 0.0, 0.6, 0.0)
	Sfx.play_delayed("explode_boss", 0.35, -1.0, 0.45)
	Sfx.play_delayed("explode_big", 0.7, -2.0, 0.6)
	shockwave(center, 220.0)
	for e in enemies:
		if is_instance_valid(e) and not e.dead and e.active:
			e.take_hit(99999.0, e.position)
	for wave in 7:
		var r := 14.0 + wave * 34.0
		var n := 7 + wave * 2
		for i in n:
			var a := TAU * i / n + randf_range(-0.2, 0.2)
			var p := center + Vector2(cos(a) * r, sin(a) * r * 0.85)
			spawn_explosion(p, randf_range(2.6, 4.2) - wave * 0.2)
		Juice.shake(0.6)
		Juice.flash(Color(1.0, 0.62, 0.3, 0.55 - wave * 0.06), 0.18)
		if wave % 2 == 0:
			Sfx.play("explode_big", -6.0, randf_range(0.7, 0.9), 0.05)
		await get_tree().create_timer(0.13, false).timeout
	await get_tree().create_timer(0.9, false).timeout


## Peligro de la huida: escombros de frente o chorros de fuego desde una pared.
func _escape_hazard(k: float) -> void:
	var u := W * randf_range(0.65, 1.0) if fwd.x != 0.0 else 0.0
	var probe := lane_point(0.5, 0.0)
	probe.x = u
	var lim: Vector2 = bg.lateral_limits(probe)
	if randf() < 0.55:
		# escombros: trozos grandes y lentos que vienen desde adelante, en abanico
		var n := 2 + int(k * 3.0)
		for i in n:
			var lat := randf_range(lim.x + 10.0, lim.y - 10.0)
			var pos := with_lat(lane_point(0.5, -8.0), lat)
			var v := -fwd * randf_range(90.0, 150.0) * (1.0 + k) + side * randf_range(-25.0, 25.0)
			spawn_enemy_bullet(pos, v, {"bscale": randf_range(1.6, 2.4), "tint": Color("8b9bb4")})
	else:
		# chorro de fuego desde una pared hacia el centro del túnel
		var edge := randi() % 2
		var base := with_lat(probe, lim.x if edge == 0 else lim.y)
		var dir := side if edge == 0 else -side
		for i in 6 + int(k * 4.0):
			var v := dir * randf_range(70.0, 120.0) - fwd * scroll_speed * 0.5 + fwd * randf_range(-15.0, 15.0)
			spawn_enemy_bullet(base + dir * 4.0, v, {"tint": Color("ef7d57"), "bscale": 1.2})
		spawn_explosion(base, 1.2, "sparks")
		Sfx.play("explode_small", -8.0, 1.3, 0.1)


## Salto a la velocidad de la luz al terminar el sector: carga, estiramiento, estela y destello.
func _hyperspace_jump() -> void:
	state = "warp"
	cancel_bullets(true)
	for e in enemies:
		if is_instance_valid(e) and not e.dead:
			if e.active:
				e.take_hit(9999.0, e.position)
			else:
				e.queue_free()
	for p in players():
		if p.alive:
			if p.buggy:
				p.set_buggy(false)   # el vehículo lunar se convierte en nave para saltar
			p.start_warp()
	bg.warp = true
	Sfx.play("warp", -1.0, 1.0, 0.0)
	await get_tree().create_timer(0.75, false).timeout
	Juice.shake(0.45)
	Juice.rumble(0.6, 0.8, 0.6)
	await get_tree().create_timer(0.55, false).timeout
	Juice.flash(Color(0.9, 0.97, 1.0, 1.0), 0.6)
	Juice.shake(0.3)
	await get_tree().create_timer(0.7, false).timeout
	bg.warp = false
	for p in players():
		p.end_warp()


func _start_boss() -> void:
	state = "boss_warning"
	Music.boss_start(str(level.get("faction", "")))
	hud.banner("¡ ADVERTENCIA !", 2.6, true)
	Sfx.play("alarm", -3.0, 1.0, 0.0)
	var tok := level_token
	await get_tree().create_timer(2.6, false).timeout
	if tok != level_token or state == "gameover":
		return
	var bp := {
		"hp_mul": float(level.get("boss_hp", 700.0)) / 700.0 * (1.0 + loop * 0.5),
		"attacks": level.get("boss_attacks", [["fan"], ["fan", "spiral"], ["spiral", "ring", "fan"]]),
	}
	boss = spawn_enemy("boss", "boss", lane_point(0.5, -40.0), bp, -1, false)
	state = "boss"
	if level.get("bg", "") == "station":
		bg.chamber = true      # el túnel se abre: la cámara del reactor


func on_player_killed(p) -> void:
	var pos: Vector2 = p.position
	spawn_explosion(pos, 3.0)
	Sfx.play("player_die", 0.0, 1.0, 0.0)
	Juice.shake(0.9)
	Juice.flash(Color(1, 0.45, 0.35, 0.6), 0.4)
	Juice.slowmo(0.9, 0.3)
	Juice.rumble(1.0, 1.0, 0.6)
	chain = 0
	p.power_cursor = -1
	# suelta cápsulas para recuperar algo del poder perdido
	for i in 2:
		spawn_pickup("capsule", pos, Vector2.from_angle(randf() * TAU) * 40.0)
	var dead_for_good := false
	if coop:
		# vidas compartidas: se descuenta del contador del equipo
		if team_lives > 0:
			team_lives -= 1
		else:
			dead_for_good = true
	else:
		p.lives -= 1
		dead_for_good = p.lives < 0
	var tok := level_token
	await get_tree().create_timer(1.6, false).timeout
	if tok != level_token:
		return
	if dead_for_good:
		p.out = true
		if not all_out():
			hud.banner("SIN VIDAS EN EL EQUIPO: J%d FUERA" % p.pid, 1.8)
			return
		state = "gameover"
		Music.game_over()
		hud.banner("GAME OVER", 2.2)
		await get_tree().create_timer(2.2, false).timeout
		if tok != level_token:
			return
		_finish_run()
	else:
		cancel_bullets(true)
		if is_lunar() and p.buggy:
			lunar.clear_zone(0.0, 220.0)
		p.respawn(_spawn_point(p))


## Convierte todas las balas enemigas en gemas de puntos que vuelan hacia la nave.
func cancel_bullets(to_gems: bool) -> void:
	for b in ebullets:
		if not is_instance_valid(b) or b.dead:
			continue
		if to_gems:
			spawn_pickup("gem", b.position, Vector2.from_angle(randf() * TAU) * 60.0)
		b.kill()


func _collect(pk, p) -> void:
	if pk.kind == "option":
		if p.add_option():
			spawn_popup(pk.position, "OPTION +1", Color("73eff7"), 16)
			Sfx.play("powerup", -1.0, 1.2, 0.0)
		else:
			add_score(5000)
			spawn_popup(pk.position, "5000", Color("73eff7"), 16)
			Sfx.play("capsule", -2.0, 1.2, 0.0)
		spawn_explosion(pk.position, 1.0, "sparks")
		Juice.shake(0.2)
		pk.kill()
		return
	if pk.kind == "powerdown":
		if p.nova > 0.0:
			spawn_popup(pk.position, "INMUNE", Color("ffcd75"))      # la supernova la anula
		elif p.lose_random_level() == "":
			spawn_popup(pk.position, "SIN EFECTO", Color("94b0c2"))
		Sfx.play("player_die", -10.0, 1.8, 0.05)
		Juice.shake(0.25)
		Juice.flash(Color(0.6, 0.25, 0.85, 0.35), 0.15)
		spawn_explosion(pk.position, 0.8, "sparks")
		pk.kill()
		return
	if pk.kind == "capsule":
		p.power_cursor = (p.power_cursor + 1) % POWER_SLOTS.size()
		Sfx.play("capsule", -3.0, 1.0, 0.03)
		spawn_popup(pk.position, POWER_SLOTS[p.power_cursor], Color("ffcd75"))
		spawn_explosion(pk.position, 0.6, "sparks")
		hud.pop_meter()
		add_score(500 * int(p.fmods.get("loot", 1)))
	else:
		gem_pitch = minf(gem_pitch + 0.03, 2.2)
		gem_timer = 0.45
		Sfx.play("gem", -9.0, gem_pitch, 0.0)
		add_score(50 * int(p.fmods.get("loot", 1)))
	pk.kill()


func _activate_power(p) -> void:
	if p.power_cursor < 0:
		return
	var slot: String = POWER_SLOTS[p.power_cursor]
	if not p.apply_power(slot):
		Sfx.play("select", -6.0, 0.6, 0.0)   # "no se puede"
		return
	p.power_cursor = -1
	Sfx.play("powerup", -2.0, 1.0, 0.0)
	Juice.flash(Color(0.45, 0.94, 0.97, 0.3), 0.18)
	Juice.shake(0.15)
	spawn_explosion(p.position, 1.2, "sparks")
	var who: String = ("J%d  " % p.pid) if coop else ""
	hud.banner("%s%s  Lv%d!" % [who, slot, p.slot_level(slot)], 0.8)


func add_score(n: int) -> void:
	score += n
	if score >= next_extra_life:
		extra_lives_given += 1
		if extra_lives_given < EXTRA_LIFE_AT.size():
			next_extra_life = EXTRA_LIFE_AT[extra_lives_given]
		else:
			next_extra_life += EXTRA_LIFE_EVERY
		if coop and team_lives < MAX_TEAM_LIVES:
			team_lives += 1
			Sfx.play("powerup", -2.0, 1.3, 0.0)
			hud.banner("¡VIDA EXTRA PARA EL EQUIPO!", 1.2)
			_revive_out_players()
		elif not coop and player.lives < MAX_LIVES:
			player.lives += 1
			Sfx.play("powerup", -2.0, 1.3, 0.0)
			hud.banner("¡VIDA EXTRA!", 1.2)
		else:
			score += 10000      # con el máximo de vidas, se convierte en puntos
			hud.banner("VIDAS AL MÁXIMO  +10000", 1.2)
