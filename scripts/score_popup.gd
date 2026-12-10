extends Node2D
## Puntaje flotante: aparece grande, se achica de golpe ("pop") y sube desvaneciéndose.

var t := 0.0
var life := 0.8
var label: Label


func setup(pos: Vector2, text: String, color: Color, font_size := 8) -> void:
	position = pos
	label = Label.new()
	label.text = Lang.t(text)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color("1a1c2c"))
	label.add_theme_constant_override("outline_size", 3)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size = Vector2(120, 20)
	label.position = Vector2(-60, -10)
	label.pivot_offset = Vector2(60, 10)
	add_child(label)
	life = 0.8 if font_size <= 8 else 1.2


func _process(delta: float) -> void:
	t += delta
	position.y -= 16.0 * delta
	var s := 1.0 + maxf(0.0, 0.12 - t) * 6.0
	label.scale = Vector2(s, s)
	label.modulate.a = clampf((life - t) / 0.25, 0.0, 1.0)
	if t > life:
		queue_free()
