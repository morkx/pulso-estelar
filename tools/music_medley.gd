extends Node
## Muestrario: cada facción toca la parte fuerte de su sector y después su jefe al máximo.
##   godot --path . --write-movie medley.avi --fixed-fps 15 res://tools/music_medley.tscn

const ORDER := ["alianza", "dominio", "resistencia", "clanes", "colectivo", "legion", "corsarios", "enjambre"]
var t := 0.0
var idx := -1
var phase := 0


func _process(delta: float) -> void:
	t += delta
	if phase == 0:
		idx += 1
		if idx >= ORDER.size():
			Music.stop(1.0)
			phase = 9
			t = 0.0
			return
		Music._start(ORDER[idx], "level", "c")
		Music.set_intensity(1.0)
		print("MEDLEY %s" % ORDER[idx])
		phase = 1
		t = 0.0
	elif phase == 1 and t > 12.0:
		Music.boss_start(ORDER[idx])
		Music.set_intensity(1.0)
		phase = 2
	elif phase == 2:
		Music.set_intensity(1.0)
		if t > 30.0:
			phase = 0
	elif phase == 9 and t > 1.5:
		get_tree().quit()
