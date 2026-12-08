shader_type canvas_item;

// Destello blanco al recibir daño: el truco más barato y efectivo del "game feel".
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);

void fragment() {
	// En Godot 4, COLOR ya llega multiplicado por la textura.
	vec4 c = COLOR;
	COLOR = vec4(mix(c.rgb, flash_color.rgb, flash), c.a);
}
