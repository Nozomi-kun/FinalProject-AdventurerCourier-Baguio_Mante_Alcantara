shader_type canvas_item;
// Recolors only the green tunic pixels of Rowan's sprite sheets to bronze (skin, hair, outline
// and the sword are not green, so they stay as drawn). Used while Bronze Armor is equipped.

varying vec4 vertex_tint;  // modulate / self_modulate, so hit flashes still work

void vertex() {
	vertex_tint = COLOR;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	// "Green" = clearly the dominant channel; skin tones and the purple outline fail this test.
	float is_green = step(max(tex.r, tex.b) * 1.15 + 0.02, tex.g);
	// Keep the tunic's original light/dark shading and map it onto a bronze ramp.
	float shade = clamp(tex.g / 0.55, 0.0, 1.0);
	vec3 bronze = mix(vec3(0.24, 0.14, 0.06), vec3(0.86, 0.55, 0.22), shade);
	tex.rgb = mix(tex.rgb, bronze, is_green);
	COLOR = tex * vertex_tint;
}
