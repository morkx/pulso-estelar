extends Node
## Partida simulada para escuchar la música interactiva. Grabarla con:
##   godot --path . --write-movie demo.avi --fixed-fps 20 res://tools/music_demo.tscn
## Guion: sector → muerte (se calla el ritmo) → jefe (el daño sube) → destrucción → sector siguiente.

var t := 0.0
var step := 0


func _ready() -> void:
	Music.play_level("resistencia")
	print("DEMO: sector")


func _process(delta: float) -> void:
	t += delta
	match step:
		0:
			if t > 60.0:
				Music.set_calm(true)
				print("DEMO %.1f: muerte" % t)
				step = 1
		1:
			if t > 64.0:
				Music.set_calm(false)
				step = 2
		2:
			if t > 72.0:
				Music.boss_start("resistencia")
				print("DEMO %.1f: jefe" % t)
				step = 3
		3:
			Music.set_intensity((t - 76.0) / 62.0)
			if t > 140.0:
				Music.boss_end()
				print("DEMO %.1f: jefe destruido" % t)
				step = 4
		4:
			if t > 152.0:
				Music.play_level("resistencia")
				print("DEMO %.1f: sector siguiente" % t)
				step = 5
		5:
			if t > 166.0:
				get_tree().quit()
