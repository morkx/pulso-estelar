extends SceneTree
## Exporta la partitura de cada facción a assets/music/midi/<facción>.mid (una sección tras otra,
## con marcadores). Después se pueden editar en cualquier editor MIDI; el juego toca lo que haya ahí.
##   godot --headless --path . --script res://tools/export_midi.gd [facción ...]
## Ojo: sobrescribe los .mid existentes de esas facciones.

const Score = preload("res://scripts/music_score.gd")
const Midi = preload("res://scripts/midi.gd")


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/music/midi"))
	var only := OS.get_cmdline_user_args()
	for fk in Score.FACTIONS.keys():
		if not only.is_empty() and not only.has(fk):
			continue
		var f := Score.prepare(fk)
		var beat_len := 60.0 / float(f["bpm"])
		var sections: Array = []
		for l in Midi.DEFAULT_LAYOUT:
			var bars: Array = []
			for i in int(l[1]):
				bars.append(Score.bar(f, l[0], i, beat_len))
			sections.append([l[0], bars])
		var path := "res://assets/music/midi/%s.mid" % fk
		var err := Midi.write(path, "Pulso Estelar - " + str(fk), float(f["bpm"]), sections)
		print("MIDI %s -> %s (%s)" % [fk, path, error_string(err)])
	quit()
