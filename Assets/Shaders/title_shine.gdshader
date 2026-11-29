shader_type canvas_item;
// A soft diagonal glint sweeps across the title logo every few seconds.

uniform float period = 5.0;       // seconds between sweeps
uniform float sweep_time = 1.1;   // seconds a sweep takes
uniform float band_width = 0.10;
uniform float strength = 0.7;

void fragment() {
	vec4 base = texture(TEXTURE, UV);
	float t = mod(TIME, period) / sweep_time;               // 0..1 while sweeping, >1 resting
	float pos = mix(-0.3, 1.5, clamp(t, 0.0, 1.0));
	float d = abs((UV.x + UV.y * 0.4) - pos);
	float glint = smoothstep(band_width, 0.0, d) * step(t, 1.0);
	COLOR = vec4(base.rgb + vec3(glint * strength) * base.a, base.a);
}
